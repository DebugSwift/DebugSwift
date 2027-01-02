//
//  AgentDebugLogTests.swift
//  DebugSwift
//
//  Tests for the NDJSON aggregation manager described in
//  https://github.com/DebugSwift/skills/blob/main/skills/swift-agent-debug-log/SKILL.md
//

import XCTest
@testable import DebugSwift

@MainActor
final class AgentDebugLogTests: XCTestCase {

    // MARK: - Helpers

    /// Sets `AGENT_DEBUG_LOG_PATH` to a temp file, returning the URL.
    private func withHostLogPath() -> URL {
        let url = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("agent-debug-\(UUID().uuidString).ndjson")
        setenv("AGENT_DEBUG_LOG_PATH", url.path, 1)
        addTeardownBlock {
            await AgentDebugLog.shared.disable()
            await AgentDebugLog.shared.flush()
            try? FileManager.default.removeItem(at: url)
        }
        return url
    }

    private nonisolated func clearEnv() {
        unsetenv("AGENT_DEBUG_LOG_PATH")
        unsetenv("AGENT_DEBUG_SESSION_ID")
    }

    override func tearDown() {
        clearEnv()
        super.tearDown()
    }

    // MARK: - Path resolution

    func testCurrentLogPath_usesEnvOverride_whenSet() {
        // Given
        let url = withHostLogPath()

        // Then
        XCTAssertEqual(AgentDebugLog.shared.currentLogPath(), url)
    }

    func testCurrentLogPath_fallsBackToDocuments_whenEnvAbsent() {
        // Given
        clearEnv()

        // When
        let url = AgentDebugLog.shared.currentLogPath()

        // Then
        XCTAssertEqual(url.lastPathComponent, AgentDebugLog.defaultFileName)
        XCTAssertTrue(url.path.contains("/Documents/"))
    }

    // MARK: - NDJSON recording

    func testRecord_writesNDJSONLine_withExpectedSchema() async throws {
        // Given
        let url = withHostLogPath()
        setenv("AGENT_DEBUG_SESSION_ID", "sess-123", 1)

        // When
        AgentDebugLog.shared.record(
            kind: .network,
            location: "HTTP.Datasource.swift:42",
            message: "GET /v1/items",
            data: ["status": "200"],
            hypothesisId: "A",
            runId: "pre-fix"
        )

        // Then
        await AgentDebugLog.shared.flush()
        let raw = try String(contentsOf: url, encoding: .utf8)
        let lines = raw.split(separator: "\n", omittingEmptySubsequences: true)
        XCTAssertEqual(lines.count, 1, "expected exactly one NDJSON line")

        let json = try XCTUnwrap(JSONSerialization.jsonObject(
            with: Data(lines[0].utf8)
        ) as? [String: Any])

        XCTAssertEqual(json[AgentDebugLog.Field.sessionId] as? String, "sess-123")
        XCTAssertEqual(json[AgentDebugLog.Field.location] as? String, "HTTP.Datasource.swift:42")
        XCTAssertEqual(json[AgentDebugLog.Field.message] as? String, "GET /v1/items")
        XCTAssertEqual(json[AgentDebugLog.Field.kind] as? String, "network")
        XCTAssertEqual(json[AgentDebugLog.Field.hypothesisId] as? String, "A")
        XCTAssertEqual(json[AgentDebugLog.Field.runId] as? String, "pre-fix")
        XCTAssertNotNil(json[AgentDebugLog.Field.timestamp] as? Int)
        let data = try XCTUnwrap(json[AgentDebugLog.Field.data] as? [String: Any])
        XCTAssertEqual(data["status"] as? String, "200")
    }

    func testRecord_appendsMultipleLines() async throws {
        // Given
        let url = withHostLogPath()

        // When
        for i in 0..<5 {
            AgentDebugLog.shared.record(
                kind: .console,
                location: "ConsoleOutput",
                message: "line \(i)"
            )
        }

        // Then
        await AgentDebugLog.shared.flush()
        let raw = try String(contentsOf: url, encoding: .utf8)
        let lines = raw.split(separator: "\n", omittingEmptySubsequences: true)
        XCTAssertEqual(lines.count, 5)
        // Every line must be valid JSON.
        for line in lines {
            XCTAssertNoThrow(try JSONSerialization.jsonObject(with: Data(line.utf8)))
        }
    }

    func testRecord_omitsDataField_whenEmpty() async throws {
        // Given
        let url = withHostLogPath()

        // When
        AgentDebugLog.shared.record(
            kind: .lifecycle,
            location: "test",
            message: "no data"
        )

        // Then
        await AgentDebugLog.shared.flush()
        let raw = try String(contentsOf: url, encoding: .utf8)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(
            with: Data(raw.utf8)
        ) as? [String: Any])
        XCTAssertNil(json[AgentDebugLog.Field.data])
    }

    // MARK: - Enable / Disable lifecycle

    func testEnable_startsCapture_andEmitsLifecycleEntry() async throws {
        // Given
        let url = withHostLogPath()
        AgentDebugLog.shared.disable()

        // When
        AgentDebugLog.shared.enable()

        // Then
        XCTAssertTrue(AgentDebugLog.shared.enabled)
        await AgentDebugLog.shared.flush()
        let raw = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(raw.contains("agent debug log capture started"))
    }

    func testEnable_isIdempotent_onlyOneLifecycleStartEntry() async throws {
        // Given
        let url = withHostLogPath()
        AgentDebugLog.shared.disable()

        // When — enable twice
        AgentDebugLog.shared.enable()
        AgentDebugLog.shared.enable()

        // Then — only one "capture started" entry is written
        await AgentDebugLog.shared.flush()
        let raw = try String(contentsOf: url, encoding: .utf8)
        let startCount = raw.components(separatedBy: "capture started").count - 1
        XCTAssertEqual(startCount, 1)
        XCTAssertTrue(AgentDebugLog.shared.enabled)
    }


    // MARK: - EventBus integration

    func testPublishAndDisable_doNotWaitForBlockedAppend() async {
        let release = DispatchSemaphore(value: 0)
        let entered = expectation(description: "first event reached the writer")
        let second = expectation(description: "second event appended")
        let stopped = expectation(description: "capture stopped")
        let log = AgentDebugLog { line, _ in
            XCTAssertFalse(Thread.isMainThread)
            if line.contains("first-event") {
                entered.fulfill()
                XCTAssertEqual(release.wait(timeout: .now() + 5), .success)
            } else if line.contains("second-event") {
                second.fulfill()
            } else if line.contains("capture stopped") {
                stopped.fulfill()
            }
        }
        log.enable()
        EventBusSubscriber.shared.publish(DebugEvent(timestamp: Date(), domain: .network, summary: "first-event"))
        await fulfillment(of: [entered], timeout: 2)

        // The first append cannot finish until both main-actor calls return.
        EventBusSubscriber.shared.publish(DebugEvent(timestamp: Date(), domain: .network, summary: "second-event"))
        log.disable()
        release.signal()
        await log.flush()
        await fulfillment(of: [second, stopped], timeout: 2, enforceOrder: true)
    }

    func testEnable_subscribesToEventBus() async throws {
        // Given
        let url = withHostLogPath()

        // Sanity: direct record works at this path
        AgentDebugLog.shared.record(kind: .event, location: "sanity", message: "SANITY-OK")
        await AgentDebugLog.shared.flush()
        let sanityRaw = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(sanityRaw.contains("SANITY-OK"), "direct record must write to env path. sanity=\n\(sanityRaw)")

        // Force a clean enable so we always subscribe a fresh listener.
        AgentDebugLog.shared.disable()
        AgentDebugLog.shared.enable()

        // When — publish a network event
        EventBusSubscriber.shared.publish(DebugEvent(
            timestamp: Date(),
            domain: .network,
            summary: "POST /v2/login"
        ))

        // Then — the event shows up in the NDJSON file
        await AgentDebugLog.shared.flush()
        let data = try Data(contentsOf: url)
        // JSONSerialization escapes forward slashes as \/, so search for
        // a substring without slashes.
        let needle = Data("login".utf8)
        let containsEvent = data.range(of: needle) != nil
        let raw = String(data: data, encoding: .utf8) ?? "<invalid utf8>"
        XCTAssertTrue(containsEvent, "event bus event must be logged. bytes=\(data.count) raw=\n\(raw)")
    }

    func testDisable_unsubscribesFromEventBus() async throws {
        // Given
        let url = withHostLogPath()
        AgentDebugLog.shared.enable()
        AgentDebugLog.shared.disable()

        // When — publish after disable
        EventBusSubscriber.shared.publish(DebugEvent(
            timestamp: Date(),
            domain: .network,
            summary: "should-not-appear"
        ))

        // Then — the event is NOT in the NDJSON file
        await AgentDebugLog.shared.flush()
        let raw = try String(contentsOf: url, encoding: .utf8)
        XCTAssertFalse(raw.contains("should-not-appear"))
    }

    // MARK: - clear / contents

    func testClear_removesLogFile() async throws {
        // Given
        let url = withHostLogPath()
        AgentDebugLog.shared.record(kind: .event, location: "x", message: "y")
        await AgentDebugLog.shared.flush()
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))

        // When
        AgentDebugLog.shared.clear()

        // Then
        await AgentDebugLog.shared.flush()
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }

    func testClear_ordersPendingAppendsAndRead() async {
        _ = withHostLogPath()
        let log = AgentDebugLog.shared
        log.record(kind: .event, location: "test", message: "before-clear")
        log.clear()
        log.record(kind: .event, location: "test", message: "after-clear")

        let contents = await log.contents()
        XCTAssertFalse(contents.contains("before-clear"))
        XCTAssertTrue(contents.contains("after-clear"))
    }

    func testContents_returnsFileText() async {
        // Given
        let url = withHostLogPath()
        AgentDebugLog.shared.record(kind: .event, location: "loc", message: "hello")

        // Then
        let contents = await AgentDebugLog.shared.contents()
        XCTAssertTrue(contents.contains("hello"))
        _ = url
    }

    func testAgentDescription_containsPathAndBundle() {
        // Given
        let url = withHostLogPath()
        let bundleId = Bundle.main.bundleIdentifier ?? "(unknown)"

        // When
        let description = AgentDebugLog.shared.agentDescription

        // Then
        XCTAssertTrue(description.contains(url.path))
        XCTAssertTrue(description.contains(bundleId))
        XCTAssertTrue(description.contains("Capture is ON") || description.contains("Capture is OFF"))
    }
}
