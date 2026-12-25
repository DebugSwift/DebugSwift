import UIKit

extension DiagnosticsReport.Section {
    @MainActor var isAvailable: Bool {
        let hidden = FeatureHandling.hiddenFeatures
        let disabled = DebugSwift.App.shared.disableMethods
        switch self {
        case .console:
            return !disabled.contains(.console)
        case .stderr:
            return !disabled.contains(.console) && !disabled.contains(.crashManager)
        case .oslog:
            if #available(iOS 15, *) { return true }
            return false
        case .network:
            return !hidden.contains(.network) && !disabled.contains(.network)
        case .performance:
            return !hidden.contains(.performance)
        case .crashes:
            return !disabled.contains(.crashManager)
        case .history:
            return Self.network.isAvailable && NetworkSessionPersistenceManager.shared.isEnabled
        case .store:
            #if canImport(SwiftData)
            if #available(iOS 17, *) {
                return !hidden.contains(.resources) && !SwiftDataManager.shared.getAvailableContexts().isEmpty
            }
            #endif
            return false
        case .environment, .events, .screenshot:
            return true
        }
    }
}

extension DiagnosticsReport {
    @MainActor
    static func snapshot(including selected: Set<Section>, screenshot: Data?) async throws -> Self {
        let available = selected.filter { section in section.isAvailable }
        var lines: [Section: [String]] = [:]
        for section in available {
            switch section {
            case .environment:
                lines[section] = [
                    "Captured \(ISO8601DateFormatter().string(from: Date()))",
                    Bundle.main.bundleIdentifier ?? "Unknown app",
                    "Version \(UserInfo.getAppVersionInfo()?.detail ?? "?") (\(UserInfo.getAppBuildInfo()?.detail ?? "?"))",
                    "\(UserInfo.getDeviceModelInfo().detail), iOS \(UIDevice.current.systemVersion)",
                    "Locale \(Locale.current.identifier)"
                ]
            case .console:
                lines[section] = Array(ConsoleOutput.shared.getPrintAndNSLogOutput().suffix(entryLimit))
            case .stderr:
                lines[section] = Array(ConsoleOutput.shared.getErrorOutput().suffix(entryLimit))
            case .oslog:
                if #available(iOS 15, *) {
                    lines[section] = OSLogMonitor.shared.entries.suffix(entryLimit).map(\.formattedLine)
                }
            case .events:
                lines[section] = recentEvents(EventBusSubscriber.shared.events, hiding: FeatureHandling.hiddenFeatures)
            case .network:
                lines[section] = HttpDatasource.shared.httpModels.suffix(entryLimit).map {
                    request(method: $0.method, url: $0.url, status: $0.statusCode, duration: $0.totalDuration)
                }
            case .performance:
                var memory = PerformanceMemoryMonitor()
                memory.update(limit: 1)
                let usage = memory.current.map { String(format: "%.1f MiB", Double($0)) } ?? "Unavailable"
                lines[section] = [
                    "\(memory.metric.title) \(usage)",
                    "Thermal state \(UserInfo.getThermalStateInfo().detail)",
                    "System uptime \(Int(ProcessInfo.processInfo.systemUptime)) seconds"
                ]
            case .history:
                let history = NetworkSessionPersistenceManager.shared
                let sessions = try await history.fetchSessions()
                lines[section] = try await savedRequests(in: sessions, fetch: history.fetchRequestSummaries(for:))
            case .store:
                lines[section] = recordCounts()
            case .crashes, .screenshot:
                break
            }
        }
        let captured = lines
        return await Task.detached(priority: .userInitiated) {
            var report = Self(screenshot: available.contains(.screenshot) ? screenshot : nil)
            report.sections = captured.mapValues(log)
            if available.contains(.crashes) {
                report.sections[.crashes] = recentCrashes()
            }
            return report
        }.value
    }

    static func recentEvents(_ events: [DebugEvent], hiding features: [DebugSwiftFeature]) -> [String] {
        let hidden = Set(features.map(\.rawValue))
        let visible = events.lazy.filter { $0.domain != .network && !hidden.contains($0.domain.rawValue) }
        return visible.suffix(entryLimit).map { "\($0.timestamp) [\($0.domain.rawValue)] \($0.summary)" }
    }

    // Sessions arrive newest first, requests oldest first. The log formatter retains the tail.
    @MainActor
    static func savedRequests(
        in sessions: [NetworkSessionPersistenceManager.SessionRecord],
        fetch: @MainActor (UUID) async throws -> [NetworkSessionPersistenceManager.RequestSummary]
    ) async throws -> [String] {
        var newestFirst: [String] = []
        for session in sessions where session.requestCount > 0 {
            guard newestFirst.count < entryLimit else { break }
            try Task.checkCancellation()
            let records = try await fetch(session.id)
            for record in records.suffix(entryLimit - newestFirst.count).reversed() {
                let summary = request(
                    method: record.method,
                    url: record.url.flatMap(URL.init(string:)),
                    status: record.statusCode,
                    duration: record.totalDuration
                )
                newestFirst.append("Session \(session.startedAt) · \(summary)")
            }
        }
        return Array(newestFirst.reversed())
    }

    @MainActor
    private static func recordCounts() -> [String] {
        #if canImport(SwiftData)
        if #available(iOS 17, *) {
            let manager = SwiftDataManager.shared
            return manager.getAvailableContexts().flatMap { context in
                manager.getEntities(for: context).filter(\.isBrowsable).map {
                    "\($0.displayName) · \($0.objectCount) records"
                }
            }
        }
        #endif
        return []
    }

    private static func recentCrashes() -> String {
        let crashes = [CrashType.nsexception, .signal].flatMap { CrashManager.shared.recover(ofType: $0) }
        let traces = crashes.sorted { $0.details.date > $1.details.date }.prefix(5).flatMap {
            ["\($0.details.date) \($0.type.rawValue) \($0.details.name)"] + $0.traces.prefix(32).map(\.title)
        }
        return log(traces)
    }
}
