import Foundation

/// A snapshot. Preview and ZIP use the same bytes, even as the inspector receives new events.
struct DiagnosticsReport: Sendable {
    enum Section: String, CaseIterable, Sendable {
        case environment = "App and device"
        case console = "Prints and NSLog"
        case stderr = "Standard error"
        case oslog = "OSLog"
        case events = "Events"
        case network = "Network"
        case crashes = "Recent crashes"
        case performance = "Performance"
        case history = "Saved network sessions"
        case store = "SwiftData counts"
        case screenshot = "Screenshot"

        var includedByDefault: Bool {
            switch self {
            case .history, .store, .screenshot: false
            default: true
            }
        }
    }

    static let entryLimit = 500

    var sections: [Section: String] = [:]
    var screenshot: Data?

    var text: String {
        Section.allCases.compactMap { section in
            guard let body = sections[section] else { return nil }
            return "## \(section.rawValue)\n\(body.isEmpty ? "No entries" : body)"
        }.joined(separator: "\n\n")
    }

    // Only structural fields from HTTP records. Do not copy URLs from the event timeline.
    static func request(method: String?, url: URL?, status: String?, duration: String?) -> String {
        let verb = method?.uppercased() ?? ""
        let safeMethod = ["GET", "HEAD", "POST", "PUT", "DELETE", "PATCH", "OPTIONS", "CONNECT", "TRACE"].contains(verb)
        let code = status.flatMap(Int.init).flatMap { (100...599).contains($0) ? String($0) : nil }
            ?? "no HTTP response"
        let host = url?.host ?? "unknown host"
        return "\(safeMethod ? verb : "HTTP") \(host) · \(code) · \(duration ?? "unknown duration")"
    }

    // Free text is best-effort. The tester reviews the actual report before sharing.
    static func log(_ entries: [String]) -> String {
        let limit = 128 * 1024
        let notice = "[Earlier or oversized entries omitted]"
        var remaining = limit - notice.utf8.count - 1
        var lines: [String] = []
        for line in entries.reversed() {
            guard line.utf8.count <= limit else {
                lines.append(notice)
                break
            }
            let value = containsSensitiveData(line) ? "[Sensitive entry omitted]" : line
            guard value.utf8.count <= remaining else {
                lines.append(notice)
                break
            }
            lines.append(value)
            remaining -= value.utf8.count + 1
        }
        return lines.reversed().joined(separator: "\n")
    }

    private static func containsSensitiveData(_ line: String) -> Bool {
        if line.contains("@") || line.contains("://") || (line.contains("?") && line.contains("=")) {
            return true
        }
        let pattern = #"(?i)authorization|bearer|password|passwd|secret|token|cookie|api[-_ ]?key|"#
            + #"private[-_ ]?key|credential|sessionid|/users/|/var/mobile/|/containers/"#
        return line.range(of: pattern, options: .regularExpression) != nil
    }

    struct Archive: Sendable {
        let url: URL

        func remove() throws {
            try FileManager.default.removeItem(at: url.deletingLastPathComponent())
        }
    }

    // Swift initializes this once, even when setup races the first export.
    static let stagingDirectory: URL = {
        let files = FileManager.default
        let base = files.temporaryDirectory.appendingPathComponent("DebugSwift-Diagnostics", isDirectory: true)
        if let old = try? files.contentsOfDirectory(at: base, includingPropertiesForKeys: nil) {
            for item in old where UUID(uuidString: item.lastPathComponent) != nil {
                try? files.removeItem(at: item)
            }
        }
        return base
    }()

    func archive() throws -> Archive {
        let files = FileManager.default
        let folder = Self.stagingDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let contents = folder.appendingPathComponent("Diagnostics", isDirectory: true)
        let archive = Archive(url: folder.appendingPathComponent("Diagnostics.zip"))
        do {
            try files.createDirectory(at: contents, withIntermediateDirectories: true)
            try text.write(to: contents.appendingPathComponent("Report.txt"), atomically: true, encoding: .utf8)
            try screenshot?.write(to: contents.appendingPathComponent("Screenshot.png"), options: .atomic)
            var coordinatorError: NSError?
            var copyError: Error?
            NSFileCoordinator().coordinate(readingItemAt: contents, options: .forUploading, error: &coordinatorError) {
                do {
                    try files.copyItem(at: $0, to: archive.url)
                } catch {
                    copyError = error
                }
            }
            if let error = coordinatorError ?? copyError { throw error }
            try files.removeItem(at: contents)
            return archive
        } catch {
            try? files.removeItem(at: folder)
            throw error
        }
    }
}
