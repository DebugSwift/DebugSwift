//
//  NetworkSessionPersistenceTests.swift
//  ExampleTests
//

import Foundation
import SQLite3
import XCTest
@testable import DebugSwift

final class NetworkSessionPersistenceTests: XCTestCase {
    private func makeCapture(
        url: String = "https://api.example.com/v1/orders",
        method: String = "POST",
        statusCode: String = "200",
        requestBody: Data? = Data("{\"amount\":1000,\"currency\":\"IDR\",\"note\":\"sample order payload\"}".utf8),
        responseBody: Data? = Data("{\"status\":\"ok\",\"items\":[{\"id\":1,\"name\":\"Item A\"},{\"id\":2,\"name\":\"Item B\"}]}".utf8),
        decryptedBody: Data? = nil,
        isEncrypted: Bool = false,
        index: Int = 0,
        capturedAt: Date = Date()
    ) -> NetworkSessionPersistenceManager.PendingCapture {
        NetworkSessionPersistenceManager.PendingCapture(
            urlString: url,
            requestData: requestBody,
            responseData: responseBody,
            decryptedResponseData: decryptedBody,
            requestId: UUID().uuidString,
            method: method,
            statusCode: statusCode,
            mimeType: "application/json",
            startTime: "10:00:00 - 08/12/2026",
            endTime: "10:00:01 - 08/12/2026",
            totalDuration: "0.25 (s)",
            isImage: false,
            isEncrypted: isEncrypted,
            requestHeaders: ["Content-Type": "application/json"],
            responseHeaders: ["Content-Type": "application/json"],
            errorDescriptionText: nil,
            errorLocalizedDescriptionText: nil,
            size: "128B",
            modelIndex: index,
            capturedAt: capturedAt
        )
    }

    func testInMemoryStore_persistsSummariesAndLoadsDetailOnDemand() async throws {
        let store = NetworkSessionPersistenceStore(url: nil)
        await store.enable(retentionDays: 7, batchSize: 2, compressionMethod: .lzfse)

        let encryptedCipher = Data([0x01, 0xAA, 0xBB, 0xCC, 0xDD])
        let decryptedPlaintext = Data("{\"decrypted\":true,\"secret\":\"ok\"}".utf8)

        await store.persist(makeCapture(url: "https://api.example.com/v1/users", method: "GET", statusCode: "200", index: 0))
        await store.persist(
            makeCapture(
                url: "https://api.example.com/v1/payments",
                method: "POST",
                statusCode: "201",
                responseBody: encryptedCipher,
                decryptedBody: decryptedPlaintext,
                isEncrypted: true,
                index: 1
            )
        )

        let sessions = try await store.fetchSessions()
        XCTAssertEqual(sessions.count, 1)
        XCTAssertEqual(sessions[0].requestCount, 2)

        let sessionID = sessions[0].id
        let summaries = try await store.fetchRequestSummaries(for: sessionID)
        XCTAssertEqual(summaries.count, 2)
        XCTAssertEqual(summaries[0].method, "GET")
        XCTAssertEqual(summaries[1].statusCode, "201")

        // Pending write below batchSize stays buffered until flushed.
        await store.persist(makeCapture(index: 2))

        let maybeDetail = try await store.fetchRequestDetail(id: summaries[1].id)
        let detail = try XCTUnwrap(maybeDetail)
        let model = detail.makeHttpModel()
        XCTAssertEqual(model.responseData, encryptedCipher)
        XCTAssertEqual(model.decryptedResponseData, decryptedPlaintext)

        let selected = try await store.fetchRequests(ids: [summaries[1].id, summaries[0].id])
        XCTAssertEqual(selected.map(\.id), summaries.map(\.id))
        let persistedCount = try await store.persistedRequestCount()
        XCTAssertEqual(persistedCount, 2)
    }

    func testFileBackedStore_persistsAndExcludesDatabaseFromBackup() async throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("DebugSwiftSQLiteFileTest-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let dbURL = tempDir.appendingPathComponent("sessions.sqlite")
        let store = NetworkSessionPersistenceStore(url: dbURL)
        await store.enable(retentionDays: 7, batchSize: 1)
        await store.persist(makeCapture(url: "https://api.example.com/file-backed"))

        let sessions = try await store.fetchSessions()
        XCTAssertEqual(sessions.count, 1)
        XCTAssertEqual(sessions[0].requestCount, 1)

        let resourceValues = try dbURL.resourceValues(forKeys: [.isExcludedFromBackupKey])
        XCTAssertEqual(resourceValues.isExcludedFromBackup, true)
    }

    func testDeleteSessionAndDeleteAll_clearsRecords() async throws {
        let store = NetworkSessionPersistenceStore(url: nil)
        await store.enable(retentionDays: 7, batchSize: 1)

        await store.persist(makeCapture(url: "https://api.example.com/1"))
        let sessionsBefore = try await store.fetchSessions()
        XCTAssertEqual(sessionsBefore.count, 1)

        try await store.deleteSession(id: sessionsBefore[0].id)
        let sessionsAfterSingleDelete = try await store.fetchSessions()
        XCTAssertTrue(sessionsAfterSingleDelete.isEmpty)

        await store.persist(makeCapture(url: "https://api.example.com/2"))
        try await store.deleteAllSessions()
        let sessionsAfterDeleteAll = try await store.fetchSessions()
        XCTAssertTrue(sessionsAfterDeleteAll.isEmpty)
    }

    func testPurgeActiveSession_doesNotBlockLaterBatches() async throws {
        let store = NetworkSessionPersistenceStore(url: nil)
        await store.enable(retentionDays: 7, batchSize: 2)
        await store.persist(makeCapture(capturedAt: Date(timeIntervalSinceNow: -2 * 86_400)))
        let oldID = await store.activeSessionID()
        XCTAssertNotNil(oldID)

        await store.enable(retentionDays: 1, batchSize: 2)
        let purgedID = await store.activeSessionID()
        XCTAssertNil(purgedID)
        await store.persist(makeCapture())
        await store.persist(makeCapture())

        let sessions = try await store.fetchSessions()
        XCTAssertEqual(sessions.count, 1)
        XCTAssertNotEqual(sessions.first?.id, oldID)
        XCTAssertEqual(sessions.first?.requestCount, 2)
    }

    @MainActor
    func testCaptureRetriesOpeningAndActivatesRecoveredStore() async throws {
        let suiteName = "DebugSwiftSessionTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let gate = FailingOpenGate()
        let store = NetworkSessionPersistenceStore(url: nil) {
            try gate.checkOpen()
        }
        let manager = NetworkSessionPersistenceManager(defaults: defaults, store: store)

        await manager.enable(retentionDays: 7, batchSize: 1, compressionMethod: .uncompressed)
        await manager.persist(makeCapture())

        let sessions = try await manager.fetchSessions()
        XCTAssertEqual(sessions.first?.requestCount, 1)
        XCTAssertEqual(gate.attempts, 2)
        manager.disable()
    }

    private final class FailingOpenGate: @unchecked Sendable {
        private let lock = NSLock()
        private var count = 0

        var attempts: Int {
            lock.lock()
            defer { lock.unlock() }
            return count
        }

        func checkOpen() throws {
            lock.lock()
            count += 1
            let current = count
            lock.unlock()
            if current == 1 {
                throw NetworkSessionSQLiteDatabase.DatabaseError.openFailed(code: SQLITE_CANTOPEN, message: "Locked")
            }
        }
    }

    func testSchemaMismatchAndCorruption_autoResetsEphemeralDatabase() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("sessions.sqlite")

        do {
            let setup = try NetworkSessionSQLiteDatabase.open(url: url)
            try setup.withStatement("PRAGMA user_version;") { statement in
                XCTAssertTrue(try setup.step(statement))
                XCTAssertEqual(sqlite3_column_int(statement, 0), 1)
            }
            try setup.insertSession(id: UUID(), startedAt: Date())
            try setup.executeRaw("PRAGMA user_version = 99;")
        }

        do {
            let recreated = try NetworkSessionSQLiteDatabase.open(url: url)
            try recreated.withStatement("PRAGMA user_version;") { statement in
                XCTAssertTrue(try recreated.step(statement))
                XCTAssertEqual(sqlite3_column_int(statement, 0), 1)
            }
            try recreated.withStatement("SELECT COUNT(*) FROM network_sessions;") { statement in
                XCTAssertTrue(try recreated.step(statement))
                XCTAssertEqual(sqlite3_column_int(statement, 0), 0)
            }
        }

        // Corrupt the database file on disk and verify auto-recovery.
        try Data("not a sqlite file".utf8).write(to: url, options: .atomic)
        let recovered = try NetworkSessionSQLiteDatabase.open(url: url)
        try recovered.insertSession(id: UUID(), startedAt: Date())
        try recovered.withStatement("SELECT COUNT(*) FROM network_sessions;") { statement in
            XCTAssertTrue(try recovered.step(statement))
            XCTAssertEqual(sqlite3_column_int(statement, 0), 1)
        }
    }

    func testFetchRequestsByIDs_chunksLargeSelectionsInChronologicalOrder() async throws {
        let store = NetworkSessionPersistenceStore(url: nil)
        await store.enable(retentionDays: 7, batchSize: 100, compressionMethod: .uncompressed)

        let baseDate = Date(timeIntervalSince1970: 1_700_000_000)
        for index in 0..<550 {
            await store.persist(
                makeCapture(
                    url: "https://api.example.com/items/\(index)",
                    requestBody: nil,
                    responseBody: nil,
                    index: index,
                    capturedAt: baseDate.addingTimeInterval(Double(index))
                )
            )
        }

        let sessions = try await store.fetchSessions()
        let sessionID = try XCTUnwrap(sessions.first?.id)
        let summaries = try await store.fetchRequestSummaries(for: sessionID)
        XCTAssertEqual(summaries.count, 550)

        let reversedIDs = Array(summaries.map(\.id).reversed())
        let fetched = try await store.fetchRequests(ids: reversedIDs)
        XCTAssertEqual(fetched.count, 550)
        XCTAssertEqual(fetched.map(\.id), summaries.map(\.id))
    }

    func testBindFailureThrowsAndValidEmptyBlobStillRoundTrips() throws {
        let database = try NetworkSessionSQLiteDatabase.open(url: nil)
        try database.withStatement("SELECT ?;") { statement in
            let handle = try XCTUnwrap(sqlite3_db_handle(statement))
            let limit = sqlite3_limit(handle, SQLITE_LIMIT_LENGTH, 64)
            defer { sqlite3_limit(handle, SQLITE_LIMIT_LENGTH, limit) }

            XCTAssertThrowsError(try database.bindBlob(Data(repeating: 0, count: 128), to: statement, index: 1)) {
                guard case NetworkSessionSQLiteDatabase.DatabaseError.executeFailed(let code, _) = $0 else {
                    return XCTFail("Unexpected error: \($0)")
                }
                XCTAssertEqual(code, SQLITE_TOOBIG)
            }
            try database.bindBlob(Data(), to: statement, index: 1)
            XCTAssertTrue(try database.step(statement))
            XCTAssertEqual(database.readBlob(statement, column: 0), Data())
        }
    }

    func testFetchRequests_surfacesFailedQuery() async throws {
        let store = NetworkSessionPersistenceStore(url: nil)
        try await store.executeRawForTesting("DROP TABLE network_requests;")
        do {
            _ = try await store.fetchRequests(for: UUID())
            XCTFail("A database error should fail the entire fetch")
        } catch let error as NetworkSessionSQLiteDatabase.DatabaseError {
            guard case .executeFailed = error else { return XCTFail("Unexpected error: \(error)") }
        }
    }
}
