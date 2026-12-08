//
//  NetworkSessionPersistenceStore.swift
//  DebugSwift
//
//  Created by Adjie Satryo Pamungkas on 21/05/26.
//

import Foundation
import SQLite3

actor NetworkSessionPersistenceStore {
    private static let idQueryChunkSize = 500

    private struct PendingRequestWrite {
        let record: NetworkSessionPersistenceManager.RequestRecord
        let capturedAt: Date
    }

    private struct ActiveSession {
        let id: UUID
        let startedAt: Date
        var pendingWrites: [PendingRequestWrite] = []
    }

    private let databaseURL: URL?
    private let beforeOpen: (@Sendable () throws -> Void)?
    private var database: NetworkSessionSQLiteDatabase?
    private var activeSession: ActiveSession?
    private var isEnabled = false
    private var saveBatchSize = 2
    private var compressionMethod: NetworkPayloadCompressionMethod = .lzfse

    init(
        url: URL? = NetworkSessionSQLiteDatabase.defaultURL,
        beforeOpen: (@Sendable () throws -> Void)? = nil
    ) {
        self.databaseURL = url
        self.beforeOpen = beforeOpen
    }

    func enable(
        retentionDays: Int,
        batchSize: Int,
        compressionMethod: NetworkPayloadCompressionMethod = .lzfse
    ) {
        isEnabled = true
        saveBatchSize = max(1, batchSize)
        self.compressionMethod = compressionMethod
        purgeExpiredSessions(retentionDays: retentionDays)
    }

    func updateCompressionMethod(_ method: NetworkPayloadCompressionMethod) {
        compressionMethod = method
    }

    func disable() {
        flush()
        isEnabled = false
        activeSession = nil
        database = nil
    }

    func flush() {
        do {
            try flushPendingWrites()
        } catch {
            Debug.print("DebugSwift network session persistence failed to flush batch: \(error)")
        }
    }

    func persist(_ capture: NetworkSessionPersistenceManager.PendingCapture) {
        guard isEnabled else { return }
        do {
            let db = try requireDatabase()
            try beginSessionIfNeeded(startedAt: capture.capturedAt, in: db)
            let record = NetworkSessionPersistenceManager.RequestRecord(
                id: UUID(),
                url: capture.urlString,
                requestData: capture.requestData?.compressedPayload(using: compressionMethod),
                responseData: capture.responseData?.compressedPayload(using: compressionMethod),
                decryptedResponseData: capture.decryptedResponseData?.compressedPayload(using: compressionMethod),
                requestId: capture.requestId,
                method: capture.method,
                statusCode: capture.statusCode,
                mimeType: capture.mimeType,
                startTime: capture.startTime,
                endTime: capture.endTime,
                totalDuration: capture.totalDuration,
                isImage: capture.isImage,
                isEncrypted: capture.isEncrypted,
                requestHeadersData: NetworkSessionPersistenceManager.encodeHeaders(capture.requestHeaders),
                responseHeadersData: NetworkSessionPersistenceManager.encodeHeaders(capture.responseHeaders),
                errorDescriptionText: capture.errorDescriptionText,
                errorLocalizedDescriptionText: capture.errorLocalizedDescriptionText,
                size: capture.size,
                modelIndex: capture.modelIndex
            )
            activeSession?.pendingWrites.append(.init(record: record, capturedAt: capture.capturedAt))
            if let activeSession, activeSession.pendingWrites.count >= saveBatchSize {
                try flushPendingWrites()
            }
        } catch {
            Debug.print("DebugSwift network session persistence failed to save request: \(error)")
        }
    }

    func purgeExpiredSessions(retentionDays: Int) {
        let safeRetentionDays = max(1, retentionDays)
        guard let cutoff = Calendar.current.date(byAdding: .day, value: -safeRetentionDays, to: Date()) else {
            return
        }

        do {
            let db = try requireDatabase()
            try db.withStatement("DELETE FROM network_sessions WHERE started_at < ?;") { statement in
                try db.bindDouble(cutoff.timeIntervalSince1970, to: statement, index: 1)
                _ = try db.step(statement)
            }
            if let activeSession, activeSession.startedAt < cutoff {
                self.activeSession = nil
            }
        } catch {
            Debug.print("DebugSwift network session persistence failed to purge expired sessions: \(error)")
        }
    }

    func fetchSessions() throws -> [NetworkSessionPersistenceManager.SessionRecord] {
        let db = try requireDatabase()
        try flushPendingWrites()
        return try db.withStatement("""
            SELECT id, started_at, ended_at, request_count
            FROM network_sessions
            ORDER BY started_at DESC;
            """) { statement in
            var records: [NetworkSessionPersistenceManager.SessionRecord] = []
            while try db.step(statement) {
                let id = try readID(from: statement, in: db)
                let startedAt = Date(timeIntervalSince1970: sqlite3_column_double(statement, 1))
                let endedAt = sqlite3_column_type(statement, 2) == SQLITE_NULL
                    ? nil
                    : Date(timeIntervalSince1970: sqlite3_column_double(statement, 2))
                let requestCount = Int(sqlite3_column_int64(statement, 3))
                records.append(.init(id: id, startedAt: startedAt, endedAt: endedAt, requestCount: requestCount))
            }
            return records
        }
    }

    func activeSessionID() -> UUID? {
        activeSession?.id
    }

    func fetchRequestSummaries(
        for sessionID: UUID
    ) throws -> [NetworkSessionPersistenceManager.RequestSummary] {
        let db = try requireDatabase()
        if sessionID == activeSession?.id { try flushPendingWrites() }

        return try db.withStatement("""
            SELECT id, url, request_id, method, status_code, mime_type,
                   start_time, end_time, total_duration, is_image, is_encrypted,
                   error_description_text, error_localized_description_text, size, model_index
            FROM network_requests
            WHERE session_id = ?
            ORDER BY captured_at ASC;
            """) { statement in
            try db.bindText(sessionID.uuidString, to: statement, index: 1)

            var summaries: [NetworkSessionPersistenceManager.RequestSummary] = []
            while try db.step(statement) {
                summaries.append(.init(
                    id: try readID(from: statement, in: db),
                    url: db.readText(statement, column: 1),
                    requestId: db.readText(statement, column: 2),
                    method: db.readText(statement, column: 3),
                    statusCode: db.readText(statement, column: 4),
                    mimeType: db.readText(statement, column: 5),
                    startTime: db.readText(statement, column: 6),
                    endTime: db.readText(statement, column: 7),
                    totalDuration: db.readText(statement, column: 8),
                    isImage: sqlite3_column_int(statement, 9) != 0,
                    isEncrypted: sqlite3_column_int(statement, 10) != 0,
                    errorDescriptionText: db.readText(statement, column: 11),
                    errorLocalizedDescriptionText: db.readText(statement, column: 12),
                    size: db.readText(statement, column: 13),
                    modelIndex: Int(sqlite3_column_int64(statement, 14))
                ))
            }
            return summaries
        }
    }

    func fetchRequestDetail(id: UUID) throws -> NetworkSessionPersistenceManager.RequestRecord? {
        let db = try requireDatabase()
        return try db.withStatement("""
            SELECT id, url, request_data, response_data, decrypted_response_data,
                   request_id, method, status_code, mime_type, start_time, end_time, total_duration,
                   is_image, is_encrypted, request_headers_data, response_headers_data,
                   error_description_text, error_localized_description_text, size, model_index
            FROM network_requests
            WHERE id = ?
            LIMIT 1;
            """) { statement in
            try db.bindText(id.uuidString, to: statement, index: 1)
            guard try db.step(statement) else { return nil }
            return try readRequestRecord(from: statement, in: db)
        }
    }

    func fetchRequests(for sessionID: UUID) throws -> [NetworkSessionPersistenceManager.RequestRecord] {
        let db = try requireDatabase()
        if sessionID == activeSession?.id { try flushPendingWrites() }

        return try db.withStatement("""
            SELECT id, url, request_data, response_data, decrypted_response_data,
                   request_id, method, status_code, mime_type, start_time, end_time, total_duration,
                   is_image, is_encrypted, request_headers_data, response_headers_data,
                   error_description_text, error_localized_description_text, size, model_index
            FROM network_requests
            WHERE session_id = ?
            ORDER BY captured_at ASC;
            """) { statement in
            try db.bindText(sessionID.uuidString, to: statement, index: 1)
            return try readRequestRecords(from: statement, in: db)
        }
    }

    func fetchRequests(ids: [UUID]) throws -> [NetworkSessionPersistenceManager.RequestRecord] {
        guard !ids.isEmpty else { return [] }
        let db = try requireDatabase()

        if ids.count <= Self.idQueryChunkSize {
            return try fetchRequestChunk(ids: ids, in: db)
        }

        var ordered: [(capturedAt: Double, record: NetworkSessionPersistenceManager.RequestRecord)] = []
        ordered.reserveCapacity(ids.count)

        var startIndex = 0
        while startIndex < ids.count {
            let endIndex = min(startIndex + Self.idQueryChunkSize, ids.count)
            let chunk = Array(ids[startIndex..<endIndex])
            let placeholders = Array(repeating: "?", count: chunk.count).joined(separator: ", ")
            try db.withStatement("""
                SELECT id, url, request_data, response_data, decrypted_response_data,
                       request_id, method, status_code, mime_type, start_time, end_time, total_duration,
                       is_image, is_encrypted, request_headers_data, response_headers_data,
                       error_description_text, error_localized_description_text, size, model_index,
                       captured_at
                FROM network_requests
                WHERE id IN (\(placeholders));
                """, cached: false) { statement in
                for (offset, id) in chunk.enumerated() {
                    try db.bindText(id.uuidString, to: statement, index: Int32(offset + 1))
                }
                while try db.step(statement) {
                    let record = try readRequestRecord(from: statement, in: db)
                    let capturedAt = sqlite3_column_double(statement, 20)
                    ordered.append((capturedAt: capturedAt, record: record))
                }
            }
            startIndex = endIndex
        }

        ordered.sort { $0.capturedAt < $1.capturedAt }
        return ordered.map(\.record)
    }

    func deleteSession(id: UUID) throws {
        let db = try requireDatabase()
        try db.withStatement("DELETE FROM network_sessions WHERE id = ?;") { statement in
            try db.bindText(id.uuidString, to: statement, index: 1)
            _ = try db.step(statement)
        }

        if activeSession?.id == id { activeSession = nil }
    }

    func deleteAllSessions() throws {
        let db = try requireDatabase()
        try db.executeRaw("DELETE FROM network_sessions;")
        activeSession = nil
        db.reclaimUnusedSpace()
    }

    func persistedRequestCount() throws -> Int {
        let db = try requireDatabase()
        return try db.withStatement("SELECT COUNT(*) FROM network_requests;") { statement in
            guard try db.step(statement) else { return 0 }
            return Int(sqlite3_column_int64(statement, 0))
        }
    }

    func executeRawForTesting(_ sql: String) throws {
        try requireDatabase().executeRaw(sql)
    }

    private func requireDatabase() throws -> NetworkSessionSQLiteDatabase {
        if let database { return database }
        try beforeOpen?()
        let opened = try NetworkSessionSQLiteDatabase.open(url: databaseURL)
        self.database = opened
        return opened
    }

    private func fetchRequestChunk(
        ids: [UUID],
        in db: NetworkSessionSQLiteDatabase
    ) throws -> [NetworkSessionPersistenceManager.RequestRecord] {
        let placeholders = Array(repeating: "?", count: ids.count).joined(separator: ", ")
        return try db.withStatement("""
            SELECT id, url, request_data, response_data, decrypted_response_data,
                   request_id, method, status_code, mime_type, start_time, end_time, total_duration,
                   is_image, is_encrypted, request_headers_data, response_headers_data,
                   error_description_text, error_localized_description_text, size, model_index
            FROM network_requests
            WHERE id IN (\(placeholders))
            ORDER BY captured_at ASC;
            """, cached: false) { statement in
            for (offset, id) in ids.enumerated() {
                try db.bindText(id.uuidString, to: statement, index: Int32(offset + 1))
            }
            return try readRequestRecords(from: statement, in: db)
        }
    }

    private func beginSessionIfNeeded(
        startedAt: Date,
        in db: NetworkSessionSQLiteDatabase
    ) throws {
        guard activeSession == nil else { return }
        let id = UUID()
        try db.insertSession(id: id, startedAt: startedAt)
        activeSession = ActiveSession(id: id, startedAt: startedAt)
    }

    private func flushPendingWrites() throws {
        guard let session = activeSession,
              let firstWrite = session.pendingWrites.first,
              let db = database else { return }

        try db.transaction {
            var latestEnd = firstWrite.capturedAt.timeIntervalSince1970
            for item in session.pendingWrites {
                try db.insertRequest(
                    item.record, sessionID: session.id, capturedAt: item.capturedAt
                )
                latestEnd = max(latestEnd, item.capturedAt.timeIntervalSince1970)
            }

            try db.withStatement("""
                UPDATE network_sessions
                SET ended_at = MAX(COALESCE(ended_at, 0), ?),
                    request_count = request_count + ?
                WHERE id = ?;
                """) { statement in
                try db.bindDouble(latestEnd, to: statement, index: 1)
                try db.bindInt(Int64(session.pendingWrites.count), to: statement, index: 2)
                try db.bindText(session.id.uuidString, to: statement, index: 3)
                _ = try db.step(statement)
            }
        }
        activeSession?.pendingWrites.removeAll(keepingCapacity: true)
    }

    private func readID(
        from statement: OpaquePointer,
        in db: NetworkSessionSQLiteDatabase
    ) throws -> UUID {
        guard let idString = db.readText(statement, column: 0),
              let id = UUID(uuidString: idString) else {
            throw NetworkSessionSQLiteDatabase.DatabaseError.executeFailed(
                code: SQLITE_MISMATCH, message: "Invalid UUID in network session history"
            )
        }
        return id
    }

    private func readRequestRecords(
        from statement: OpaquePointer,
        in db: NetworkSessionSQLiteDatabase
    ) throws -> [NetworkSessionPersistenceManager.RequestRecord] {
        var records: [NetworkSessionPersistenceManager.RequestRecord] = []
        while try db.step(statement) {
            records.append(try readRequestRecord(from: statement, in: db))
        }
        return records
    }

    private func readRequestRecord(
        from statement: OpaquePointer,
        in db: NetworkSessionSQLiteDatabase
    ) throws -> NetworkSessionPersistenceManager.RequestRecord {
        let id = try readID(from: statement, in: db)

        return NetworkSessionPersistenceManager.RequestRecord(
            id: id,
            url: db.readText(statement, column: 1),
            requestData: db.readBlob(statement, column: 2),
            responseData: db.readBlob(statement, column: 3),
            decryptedResponseData: db.readBlob(statement, column: 4),
            requestId: db.readText(statement, column: 5),
            method: db.readText(statement, column: 6),
            statusCode: db.readText(statement, column: 7),
            mimeType: db.readText(statement, column: 8),
            startTime: db.readText(statement, column: 9),
            endTime: db.readText(statement, column: 10),
            totalDuration: db.readText(statement, column: 11),
            isImage: sqlite3_column_int(statement, 12) != 0,
            isEncrypted: sqlite3_column_int(statement, 13) != 0,
            requestHeadersData: db.readBlob(statement, column: 14),
            responseHeadersData: db.readBlob(statement, column: 15),
            errorDescriptionText: db.readText(statement, column: 16),
            errorLocalizedDescriptionText: db.readText(statement, column: 17),
            size: db.readText(statement, column: 18),
            modelIndex: Int(sqlite3_column_int64(statement, 19))
        )
    }
}
