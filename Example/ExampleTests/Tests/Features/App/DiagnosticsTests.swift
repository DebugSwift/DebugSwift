import UIKit
import XCTest
@testable import DebugSwift

final class DiagnosticsTests: XCTestCase {
    func testLogBudgetIncludesSeparatorsAndOmissionNotice() {
        let limit = 128 * 1024
        let text = DiagnosticsReport.log(["older", String(repeating: "0", count: limit - 10), "latest"])
        XCTAssertLessThanOrEqual(text.utf8.count, limit)
        XCTAssertTrue(text.hasSuffix("latest"))
    }

    @MainActor
    func testAppShareRespectsDisabledCaptureAndHiddenTabs() async throws {
        let hidden = FeatureHandling.hiddenFeatures
        let disabled = DebugSwift.App.shared.disableMethods
        defer {
            FeatureHandling.hiddenFeatures = hidden
            DebugSwift.App.shared.disableMethods = disabled
        }
        FeatureHandling.hiddenFeatures = [.network, .performance]
        DebugSwift.App.shared.disableMethods = [.console, .crashManager]

        let app = AppViewController()
        let navigation = UINavigationController(rootViewController: app)
        navigation.loadViewIfNeeded()
        app.loadViewIfNeeded()
        let share = try XCTUnwrap(app.navigationItem.rightBarButtonItem)
        let action = try XCTUnwrap(share.action)
        XCTAssertTrue(UIApplication.shared.sendAction(action, to: share.target, from: share, for: nil))
        let options = try XCTUnwrap(navigation.topViewController as? DiagnosticsViewController)
        options.loadViewIfNeeded()
        let table = try XCTUnwrap(options.tableView)
        let rows = (0..<options.tableView(table, numberOfRowsInSection: 0)).compactMap { row in
            options.tableView(table, cellForRowAt: IndexPath(row: row, section: 0)).textLabel?.text
        }
        if #available(iOS 15, *) {
            XCTAssertEqual(rows, ["App and device", "OSLog", "Events"])
        } else {
            XCTAssertEqual(rows, ["App and device", "Events"])
        }
        let report = try await DiagnosticsReport.snapshot(
            including: [.environment, .console, .stderr, .network, .history, .performance, .crashes], screenshot: nil
        )
        XCTAssertEqual(Set(report.sections.keys), [.environment])
    }

    @MainActor
    func testStandardErrorRequiresCrashCaptureEvenWithConsoleEnabled() async throws {
        let previous = DebugSwift.App.shared.disableMethods
        defer { DebugSwift.App.shared.disableMethods = previous }
        DebugSwift.App.shared.disableMethods = [.crashManager]

        XCTAssertTrue(DiagnosticsReport.Section.console.isAvailable)
        XCTAssertFalse(DiagnosticsReport.Section.stderr.isAvailable)
        let report = try await DiagnosticsReport.snapshot(including: [.console, .stderr], screenshot: nil)
        XCTAssertEqual(Set(report.sections.keys), [.console])
    }

    func testExcludedEventsDoNotConsumeTheReportBudget() {
        let now = Date()
        let app = DebugEvent(timestamp: now, domain: .app, summary: "Flow resumed")
        let network = DebugEvent(timestamp: now, domain: .network, summary: "Private route")
        let hidden = DebugEvent(timestamp: now, domain: .performance, summary: "Hidden sample")
        let events = [app] + Array(repeating: network, count: DiagnosticsReport.entryLimit) + [hidden]
        let lines = DiagnosticsReport.recentEvents(events, hiding: [.performance])
        XCTAssertEqual(lines, ["\(now) [app] Flow resumed"])
    }

    @MainActor
    func testScreenshotUsesHostViewInTheInspectorsScene() throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let host = try XCTUnwrap(scene.windows.first { $0.isKeyWindow && !($0 is CustomWindow) })
        let view = try XCTUnwrap(host.rootViewController?.viewIfLoaded)
        let overlay = CustomWindow(windowScene: scene)
        overlay.rootViewController = UIViewController()
        overlay.windowLevel = .alert + 1
        defer {
            overlay.isHidden = true
            host.makeKey()
        }
        XCTAssertTrue(DiagnosticsViewController.screenshotSource(in: host) === view)
        XCTAssertTrue(DiagnosticsViewController.screenshotSource(in: overlay) === view)

        overlay.makeKeyAndVisible()
        XCTAssertTrue(overlay.isKeyWindow)
        XCTAssertTrue(DiagnosticsViewController.screenshotSource(in: overlay) === view)

        let other = UIWindow(windowScene: scene)
        other.rootViewController = UIViewController()
        other.isHidden = false
        XCTAssertNil(DiagnosticsViewController.screenshotSource(in: overlay))
        other.isHidden = true
        XCTAssertTrue(DiagnosticsViewController.screenshotSource(in: overlay) === view)
    }

    @MainActor
    func testSavedRequestsKeepTheNewestAcrossSessions() async throws {
        typealias History = NetworkSessionPersistenceManager
        let now = Date()
        let newest = History.SessionRecord(id: UUID(), startedAt: now, endedAt: nil, requestCount: 1)
        let older = History.SessionRecord(
            id: UUID(), startedAt: now.addingTimeInterval(-60), endedAt: now, requestCount: DiagnosticsReport.entryLimit
        )
        func request(_ host: String) -> History.RequestSummary {
            History.RequestSummary(
                id: UUID(), url: "https://\(host)/private", requestId: nil, method: "GET", statusCode: "200",
                mimeType: nil, startTime: nil, endTime: nil, totalDuration: nil, isImage: false, isEncrypted: false,
                errorDescriptionText: nil, errorLocalizedDescriptionText: nil, size: nil, modelIndex: 0
            )
        }
        let lines = try await DiagnosticsReport.savedRequests(in: [newest, older]) { sessionID in
            if sessionID == newest.id { return [request("newest.example")] }
            return [request("oldest.example")] + Array(repeating: request("kept.example"), count: older.requestCount - 1)
        }
        XCTAssertEqual(lines.count, DiagnosticsReport.entryLimit)
        XCTAssertTrue(try XCTUnwrap(lines.first).contains("kept.example"))
        XCTAssertTrue(try XCTUnwrap(lines.last).contains("newest.example"))
        XCTAssertFalse(lines.contains { $0.contains("oldest.example") || $0.contains("/private") })
    }

    func testRedactionAndRequestProjection() throws {
        let url = try XCTUnwrap(URL(string: "https://listener:password@example.org/private?token=secret#song"))
        let summary = DiagnosticsReport.request(method: "GET", url: url, status: "503", duration: "1.2 s")
        XCTAssertEqual(summary, "GET example.org · 503 · 1.2 s")
        let cancelled = DiagnosticsReport.request(method: "GET", url: url, status: "0", duration: nil)
        XCTAssertTrue(cancelled.contains("no HTTP response"))
        let log = DiagnosticsReport.log(["retry", "Authorization: Bearer abc", url.absoluteString,
                                         "user@example.org", "cookie=loggedIn", "api_key:xyz", "Finished"])
        for secret in ["abc", "secret", "private", "user@", "loggedIn", "xyz"] {
            XCTAssertFalse(log.contains(secret))
        }
        XCTAssertTrue(log.hasPrefix("retry"))
        XCTAssertTrue(log.hasSuffix("Finished"))
        let tail = DiagnosticsReport.log([String(repeating: "A", count: 150_000), "newest"])
        XCTAssertTrue(tail.hasSuffix("newest"))
        XCTAssertFalse(tail.contains("AAA"))
    }

    @MainActor
    func testSelectionsUseOnlyRequestedSections() async throws {
        let optional = Set(DiagnosticsReport.Section.allCases.filter { !$0.includedByDefault })
        XCTAssertEqual(optional, [.history, .store, .screenshot])
        let report = try await DiagnosticsReport.snapshot(including: [.environment], screenshot: Data([1]))
        XCTAssertEqual(Set(report.sections.keys), [.environment])
        XCTAssertNil(report.screenshot)
        let image = try await DiagnosticsReport.snapshot(including: [.screenshot], screenshot: Data([1]))
        XCTAssertEqual(image.screenshot, Data([1]))
        XCTAssertTrue(image.sections.isEmpty)
    }

    func testArchiveIsPrivateToEachShareAndRemovedAfterwards() throws {
        let source = DiagnosticsReport(sections: [.console: "Reviewed text"])
        let first = try source.archive()
        defer { try? first.remove() }
        var modified = source
        modified.screenshot = Data([1])
        let second = try modified.archive()
        defer { try? second.remove() }
        XCTAssertNotEqual(first.url, second.url)
        let bytes = try Data(contentsOf: first.url)
        XCTAssertEqual(Array(bytes.prefix(4)), [0x50, 0x4b, 3, 4])
        XCTAssertNotNil(bytes.range(of: Data("Report.txt".utf8)))
        XCTAssertNil(bytes.range(of: Data("Screenshot.png".utf8)))
        XCTAssertNotNil(try Data(contentsOf: second.url).range(of: Data("Screenshot.png".utf8)))
        try first.remove()
        XCTAssertFalse(FileManager.default.fileExists(atPath: first.url.deletingLastPathComponent().path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: second.url.path))
    }
}
