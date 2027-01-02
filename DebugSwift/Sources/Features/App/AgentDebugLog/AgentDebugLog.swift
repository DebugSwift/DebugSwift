//
//  AgentDebugLog.swift
//  DebugSwift
//
//  Aggregates debug data (network, crashes, console, events) into a single
//  NDJSON file an AI agent can pull from the simulator or device.
//  Protocol: https://github.com/DebugSwift/skills/blob/main/skills/swift-agent-debug-log/SKILL.md
//

import Foundation

// MARK: - AgentDebugLog

/// Streams debug data as NDJSON lines to a file an AI agent can read.
/// Disabled by default; activated through the `agentDebugLog` beta feature.
/// Path resolution: `AGENT_DEBUG_LOG_PATH` env var when set, otherwise
/// `Documents/agent-debug.ndjson`.
final class AgentDebugLog: @unchecked Sendable {
    static let shared = AgentDebugLog(append: appendLine)

    // MARK: - Configuration

    static let defaultFileName = "agent-debug.ndjson"

    enum Field {
        static let sessionId = "sessionId"
        static let location = "location"
        static let message = "message"
        static let data = "data"
        static let hypothesisId = "hypothesisId"
        static let runId = "runId"
        static let timestamp = "timestamp"
        static let kind = "kind"
    }

    /// Source kind for an aggregated entry.
    enum Kind: String {
        case network
        case crash
        case console
        case stderr
        case event
        case lifecycle
    }

    // MARK: - State

    private let queue = DispatchQueue(label: "com.debugswift.agentdebuglog", qos: .utility)
    private let append: @Sendable (String, URL) -> Void
    @MainActor private var eventListenerToken: UUID?
    @MainActor private var mirrorTimer: DispatchSourceTimer?

    // Lifecycle changes on main, while the mirror checks the ID on the log queue.
    private let lock = NSLock()
    private var captureID: UUID?

    // Only accessed on the serial log queue.
    private var lastSeenConsoleCount = 0
    private var lastSeenStderrCount = 0

    init(append: @escaping @Sendable (String, URL) -> Void) {
        self.append = append
    }

    // MARK: - Lifecycle

    /// Enables aggregation. Idempotent. Records a lifecycle entry so the
    /// agent can see when capture started.
    @MainActor
    func enable() {
        guard !enabled else { return }
        let id = UUID()
        lock.withLock { captureID = id }

        record(
            kind: .lifecycle,
            location: "AgentDebugLog.enable",
            message: "agent debug log capture started",
            data: ["path": currentLogPath().path]
        )

        let token = EventBusSubscriber.shared.subscribe { [weak self] event in
            // EventBus delivers on main, possibly after the listener was removed.
            guard let self, self.isCurrentCapture(id) else { return }
            self.record(
                kind: .event,
                location: "EventBus",
                message: event.summary,
                data: [
                    "domain": event.domain.rawValue,
                    "eventId": event.id.uuidString
                ]
            )
        }
        eventListenerToken = token

        startConsoleMirror(id: id)
    }

    /// Disables aggregation. Idempotent. Records a lifecycle entry so the
    /// agent can see when capture stopped.
    @MainActor
    func disable() {
        guard enabled else { return }
        lock.withLock { captureID = nil }

        if let token = eventListenerToken {
            EventBusSubscriber.shared.unsubscribe(token)
        }
        eventListenerToken = nil

        stopConsoleMirror()

        record(
            kind: .lifecycle,
            location: "AgentDebugLog.disable",
            message: "agent debug log capture stopped"
        )
    }

    var enabled: Bool {
        lock.withLock { captureID != nil }
    }

    private func isCurrentCapture(_ id: UUID) -> Bool {
        lock.withLock { captureID == id }
    }

    // MARK: - Path resolution

    /// Resolves the active log path: `AGENT_DEBUG_LOG_PATH` env var when
    /// set and non-empty, otherwise `Documents/agent-debug.ndjson`.
    func currentLogPath() -> URL {
        let env = ProcessInfo.processInfo.environment
        if let path = env["AGENT_DEBUG_LOG_PATH"], !path.isEmpty {
            return URL(fileURLWithPath: path)
        }
        return documentsURL().appendingPathComponent(Self.defaultFileName)
    }

    /// Sandbox-safe Documents directory URL, falling back to NSTemporaryDirectory.
    func documentsURL() -> URL {
        if let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            return url
        }
        return URL(fileURLWithPath: NSTemporaryDirectory())
    }

    /// Human-readable description shown in the UI and copyable to an AI agent.
    var agentDescription: String {
        let path = currentLogPath().path
        let sessionId = ProcessInfo.processInfo.environment["AGENT_DEBUG_SESSION_ID"] ?? "(none)"
        let bundleId = Bundle.main.bundleIdentifier ?? "(unknown)"
        return """
        DebugSwift Agent Debug Log

        Capture is \(enabled ? "ON" : "OFF").

        Log file:
          \(path)

        Bundle id:
          \(bundleId)

        Agent session id:
          \(sessionId)

        Each line is an NDJSON object with fields:
          sessionId, location, message, data, kind,
          hypothesisId, runId, timestamp (ms since epoch).

        Simulator pull (from the host):
          xcrun simctl get_app_container <device> <bundle-id> data
          # then copy Documents/agent-debug.ndjson
        Or, with XcodeBazelMCP:
          bazel_ios_agent_debug_log_pull { "bundleId": "\(bundleId)" }

        Cursor DEBUG MODE override:
          Set AGENT_DEBUG_LOG_PATH (host path) and
          AGENT_DEBUG_SESSION_ID via launchEnv / SIMCTL_CHILD_*.

        Skill:
          https://github.com/DebugSwift/skills/blob/main/skills/swift-agent-debug-log/SKILL.md
        """
    }

    // MARK: - Recording

    /// Snapshot the payload and destination before enqueueing an NDJSON line.
    func record(
        kind: Kind,
        location: String,
        message: String,
        data: [String: Any] = [:],
        hypothesisId: String = "",
        runId: String = "debugswift"
    ) {
        guard let line = makeLine(
            kind: kind, location: location, message: message, data: data,
            hypothesisId: hypothesisId, runId: runId
        ) else { return }
        let url = currentLogPath()
        queue.async { [append] in append(line, url) }
    }

    private func makeLine(
        kind: Kind,
        location: String,
        message: String,
        data: [String: Any],
        hypothesisId: String = "",
        runId: String = "debugswift"
    ) -> String? {
        let env = ProcessInfo.processInfo.environment
        let sessionId = env["AGENT_DEBUG_SESSION_ID"] ?? ""
        var payload: [String: Any] = [
            Field.sessionId: sessionId,
            Field.location: location,
            Field.message: message,
            Field.kind: kind.rawValue,
            Field.hypothesisId: hypothesisId,
            Field.runId: runId,
            Field.timestamp: Int(Date().timeIntervalSince1970 * 1000)
        ]
        if !data.isEmpty {
            payload[Field.data] = data
        }

        guard JSONSerialization.isValidJSONObject(payload),
              let lineData = try? JSONSerialization.data(withJSONObject: payload),
              let line = String(data: lineData, encoding: .utf8) else {
            return nil
        }
        return line + "\n"
    }

    /// Called only on the serial log queue.
    private static func appendLine(_ line: String, to url: URL) {
        let fileManager = FileManager.default
        if !fileManager.fileExists(atPath: url.path) {
            guard let data = line.data(using: .utf8) else { return }
            fileManager.createFile(atPath: url.path, contents: data)
            return
        }

        guard let handle = try? FileHandle(forWritingTo: url) else {
            let fallback = URL(fileURLWithPath: NSTemporaryDirectory())
                .appendingPathComponent(Self.defaultFileName)
            if !fileManager.fileExists(atPath: fallback.path) {
                guard let data = line.data(using: .utf8) else { return }
                fileManager.createFile(atPath: fallback.path, contents: data)
                return
            }
            try? line.write(to: fallback, atomically: true, encoding: .utf8)
            if let fallbackHandle = try? FileHandle(forWritingTo: fallback) {
                fallbackHandle.seekToEndOfFile()
                fallbackHandle.write(Data(line.utf8))
                try? fallbackHandle.close()
            }
            return
        }

        handle.seekToEndOfFile()
        handle.write(Data(line.utf8))
        try? handle.close()
    }

    /// Clear the file and skip console output buffered before the request.
    @MainActor
    func clear() async throws {
        let url = currentLogPath()
        let consoleCount = ConsoleOutput.shared.getPrintAndNSLogOutput().count
        let stderrCount = ConsoleOutput.shared.getErrorOutput().count
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            queue.async { [self] in
                do {
                    try FileManager.default.removeItem(at: url)
                } catch CocoaError.fileNoSuchFile {
                    // Clearing an absent file still advances the mirror cursors.
                } catch {
                    continuation.resume(throwing: error)
                    return
                }
                lastSeenConsoleCount = consoleCount
                lastSeenStderrCount = stderrCount
                continuation.resume()
            }
        }
    }

    /// Check the file after all earlier appends and clears have completed.
    func logFileURLForSharing() async -> URL? {
        let url = currentLogPath()
        return await onLogQueue {
            FileManager.default.fileExists(atPath: url.path) ? url : nil
        }
    }

    func flush() async {
        await onLogQueue {}
    }

    func contents() async -> String {
        let url = currentLogPath()
        return await onLogQueue { (try? String(contentsOf: url, encoding: .utf8)) ?? "" }
    }

    private func onLogQueue<T: Sendable>(_ work: @escaping @Sendable () -> T) async -> T {
        await withCheckedContinuation { continuation in
            queue.async { continuation.resume(returning: work()) }
        }
    }

    // MARK: - Console mirror

    @MainActor
    private func startConsoleMirror(id: UUID) {
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + 2, repeating: 2)
        timer.setEventHandler { @Sendable [weak self] in
            self?.mirrorConsoleOnce(id: id)
        }
        timer.resume()
        mirrorTimer = timer
    }

    @MainActor
    private func stopConsoleMirror() {
        mirrorTimer?.cancel()
        mirrorTimer = nil
    }

    private func mirrorConsoleOnce(id: UUID) {
        let console = ConsoleOutput.shared.getPrintAndNSLogOutput()
        let stderr = ConsoleOutput.shared.getErrorOutput()

        // Append inline on the log queue. Re-enqueueing a sample could put it
        // behind a clear that arrived while the mirror was running.
        for message in console.dropFirst(lastSeenConsoleCount) {
            guard isCurrentCapture(id) else { return }
            if let line = makeLine(
                kind: .console, location: "ConsoleOutput", message: message, data: ["source": "stdout"]
            ) {
                append(line, currentLogPath())
            }
            lastSeenConsoleCount += 1
        }
        for message in stderr.dropFirst(lastSeenStderrCount) {
            guard isCurrentCapture(id) else { return }
            if let line = makeLine(
                kind: .stderr, location: "StderrCapture", message: message, data: ["source": "stderr"]
            ) {
                append(line, currentLogPath())
            }
            lastSeenStderrCount += 1
        }
    }
}
