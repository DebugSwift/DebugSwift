//
//  NetworkSessionSQLiteDatabase.swift
//  DebugSwift
//
//  Created by Adjie Satryo Pamungkas on 8/12/26.
//

import Foundation
import SQLite3

final class NetworkSessionSQLiteDatabase {
    enum DatabaseError: Error {
        case openFailed(code: Int32, message: String)
        case executeFailed(code: Int32, message: String)
    }

    private enum Configuration {
        static let name = "DebugSwiftNetworkSessions"
        static let schemaVersion: Int32 = 1

        static var directoryURL: URL {
            let fileManager = FileManager.default
            let baseURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? fileManager.temporaryDirectory
            return baseURL.appendingPathComponent("DebugSwift", isDirectory: true)
        }

        static var url: URL {
            directoryURL.appendingPathComponent("\(name).sqlite", isDirectory: false)
        }
    }

    static var defaultURL: URL { Configuration.url }

    private static let sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    private let handle: OpaquePointer
    private let fileURL: URL?
    private var statementCache: [String: OpaquePointer] = [:]

    private init(handle: OpaquePointer, fileURL: URL?) {
        self.handle = handle
        self.fileURL = fileURL
    }

    deinit {
        statementCache.values.forEach { sqlite3_finalize($0) }
        statementCache.removeAll()
        sqlite3_close_v2(handle)
    }

    static func open(url: URL? = defaultURL) throws -> NetworkSessionSQLiteDatabase {
        var flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_NOMUTEX

        if let url {
            let directoryURL = url.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
            excludeFromBackup(url: directoryURL)
            flags |= SQLITE_OPEN_FILEPROTECTION_COMPLETEUNTILFIRSTUSERAUTHENTICATION
        }

        do {
            let (database, version) = try openAndInspect(url: url, flags: flags)
            if version == 0 || version == Configuration.schemaVersion {
                try finishOpen(database, url: url, version: version)
                return database
            }
        } catch let error as DatabaseError where url != nil && error.isRecoverableCorruption {
            // Fall through to recreate the ephemeral debug database cleanly.
        }

        guard let url else {
            throw DatabaseError.openFailed(code: SQLITE_ERROR, message: "Unexpected in-memory schema version")
        }

        removeDatabaseFiles(at: url)
        let (recreated, version) = try openAndInspect(url: url, flags: flags)
        try finishOpen(recreated, url: url, version: version)
        return recreated
    }

    private static func openAndInspect(
        url: URL?,
        flags: Int32
    ) throws -> (NetworkSessionSQLiteDatabase, Int32) {
        let path = url?.path ?? ":memory:"
        var pointer: OpaquePointer?
        let openResult = sqlite3_open_v2(path, &pointer, flags, nil)
        guard openResult == SQLITE_OK, let handle = pointer else {
            let message = pointer.flatMap { sqlite3_errmsg($0) }.map { String(cString: $0) } ?? "Unknown error"
            if let pointer { sqlite3_close_v2(pointer) }
            throw DatabaseError.openFailed(code: openResult, message: message)
        }

        let database = NetworkSessionSQLiteDatabase(handle: handle, fileURL: url)
        try database.executeRaw("PRAGMA foreign_keys = ON; PRAGMA busy_timeout = 3000;")
        let version = try database.schemaVersion()
        return (database, version)
    }

    private static func finishOpen(
        _ database: NetworkSessionSQLiteDatabase,
        url: URL?,
        version: Int32
    ) throws {
        if let url {
            try database.configureFilePragmas()
            excludeFromBackup(url: url)
        }
        if version == 0 {
            try database.initializeSchema()
        }
    }

    private static func removeDatabaseFiles(at url: URL) {
        let fileManager = FileManager.default
        let paths = [url.path, "\(url.path)-wal", "\(url.path)-shm"]
        for path in paths where fileManager.fileExists(atPath: path) {
            try? fileManager.removeItem(atPath: path)
        }
    }

    func executeRaw(_ sql: String) throws {
        var errorPointer: UnsafeMutablePointer<CChar>?
        let result = sqlite3_exec(handle, sql, nil, nil, &errorPointer)
        if result != SQLITE_OK {
            let message = errorPointer.map { String(cString: $0) } ?? lastErrorMessage()
            sqlite3_free(errorPointer)
            throw DatabaseError.executeFailed(code: result, message: message)
        }
    }

    func transaction<T>(_ body: () throws -> T) throws -> T {
        try executeRaw("BEGIN IMMEDIATE;")
        do {
            let value = try body()
            try executeRaw("COMMIT;")
            return value
        } catch {
            if sqlite3_get_autocommit(handle) == 0 {
                try? executeRaw("ROLLBACK;")
            }
            throw error
        }
    }

    func withStatement<T>(
        _ sql: String,
        cached: Bool = true,
        _ body: (OpaquePointer) throws -> T
    ) throws -> T {
        if !cached {
            let statement = try prepare(sql)
            defer { sqlite3_finalize(statement) }
            return try body(statement)
        }

        let statement = try cachedStatement(for: sql)
        defer {
            sqlite3_reset(statement)
            sqlite3_clear_bindings(statement)
        }
        return try body(statement)
    }

    func step(_ statement: OpaquePointer) throws -> Bool {
        let result = sqlite3_step(statement)
        switch result {
        case SQLITE_ROW: return true
        case SQLITE_DONE: return false
        default: throw DatabaseError.executeFailed(code: result, message: lastErrorMessage())
        }
    }

    private func prepare(_ sql: String) throws -> OpaquePointer {
        var statement: OpaquePointer?
        try check(sqlite3_prepare_v2(handle, sql, -1, &statement, nil))
        guard let statement else {
            throw DatabaseError.executeFailed(code: SQLITE_MISUSE, message: "Expected a SQL statement")
        }
        return statement
    }

    private func cachedStatement(for sql: String) throws -> OpaquePointer {
        if let cached = statementCache[sql] { return cached }
        let prepared = try prepare(sql)
        statementCache[sql] = prepared
        return prepared
    }

    private func check(_ result: Int32) throws {
        guard result == SQLITE_OK else {
            throw DatabaseError.executeFailed(code: result, message: lastErrorMessage())
        }
    }

    private func lastErrorMessage() -> String {
        sqlite3_errmsg(handle).map { String(cString: $0) } ?? "Unknown SQLite error"
    }

    func reclaimUnusedSpace() {
        guard fileURL != nil else { return }
        try? executeRaw("PRAGMA incremental_vacuum;")
    }

    func bindText(_ value: String?, to statement: OpaquePointer, index: Int32) throws {
        guard let value else {
            try check(sqlite3_bind_null(statement, index))
            return
        }
        try value.utf8CString.withUnsafeBufferPointer { buffer in
            try check(sqlite3_bind_text64(
                statement, index, buffer.baseAddress, sqlite3_uint64(buffer.count - 1),
                Self.sqliteTransient, UInt8(SQLITE_UTF8)
            ))
        }
    }

    func bindBlob(_ value: Data?, to statement: OpaquePointer, index: Int32) throws {
        guard let value else {
            try check(sqlite3_bind_null(statement, index))
            return
        }
        if value.isEmpty {
            try check(sqlite3_bind_zeroblob64(statement, index, 0))
            return
        }
        try value.withUnsafeBytes { rawBuffer in
            try check(sqlite3_bind_blob64(
                statement,
                index,
                rawBuffer.baseAddress,
                sqlite3_uint64(rawBuffer.count),
                Self.sqliteTransient
            ))
        }
    }

    func bindInt(_ value: Int64, to statement: OpaquePointer, index: Int32) throws {
        try check(sqlite3_bind_int64(statement, index, value))
    }

    func bindDouble(_ value: Double, to statement: OpaquePointer, index: Int32) throws {
        try check(sqlite3_bind_double(statement, index, value))
    }

    func readText(_ statement: OpaquePointer, column: Int32) -> String? {
        guard sqlite3_column_type(statement, column) != SQLITE_NULL,
              let cString = sqlite3_column_text(statement, column) else {
            return nil
        }
        let length = Int(sqlite3_column_bytes(statement, column))
        return String(decoding: UnsafeBufferPointer(start: cString, count: length), as: UTF8.self)
    }

    func readBlob(_ statement: OpaquePointer, column: Int32) -> Data? {
        guard sqlite3_column_type(statement, column) != SQLITE_NULL else { return nil }
        let byteCount = Int(sqlite3_column_bytes(statement, column))
        guard byteCount > 0, let bytes = sqlite3_column_blob(statement, column) else { return Data() }
        return Data(bytes: bytes, count: byteCount)
    }

    private func configureFilePragmas() throws {
        try executeRaw("""
            PRAGMA auto_vacuum = INCREMENTAL;
            PRAGMA journal_mode = WAL;
            PRAGMA synchronous = NORMAL;
            """)
    }

    private func schemaVersion() throws -> Int32 {
        try withStatement("PRAGMA user_version;") { statement in
            guard try step(statement) else {
                throw DatabaseError.executeFailed(code: SQLITE_ERROR, message: "Missing SQLite user_version")
            }
            return sqlite3_column_int(statement, 0)
        }
    }

    private func initializeSchema() throws {
        try transaction {
            // Recheck under the write lock in case another connection initialized first.
            guard try schemaVersion() == 0 else { return }
            try createSchema()
            try executeRaw("PRAGMA user_version = \(Configuration.schemaVersion);")
        }
    }

    private func createSchema() throws {
        try executeRaw("""
            CREATE TABLE IF NOT EXISTS network_sessions (
                id TEXT PRIMARY KEY NOT NULL,
                started_at REAL NOT NULL,
                ended_at REAL,
                request_count INTEGER NOT NULL DEFAULT 0
            );

            CREATE TABLE IF NOT EXISTS network_requests (
                id TEXT PRIMARY KEY NOT NULL,
                session_id TEXT NOT NULL,
                url TEXT,
                request_data BLOB,
                response_data BLOB,
                decrypted_response_data BLOB,
                request_id TEXT,
                method TEXT,
                status_code TEXT,
                mime_type TEXT,
                start_time TEXT,
                end_time TEXT,
                total_duration TEXT,
                is_image INTEGER NOT NULL DEFAULT 0,
                is_encrypted INTEGER NOT NULL DEFAULT 0,
                request_headers_data BLOB,
                response_headers_data BLOB,
                error_description_text TEXT,
                error_localized_description_text TEXT,
                size TEXT,
                model_index INTEGER NOT NULL DEFAULT 0,
                captured_at REAL NOT NULL,
                FOREIGN KEY (session_id) REFERENCES network_sessions(id) ON DELETE CASCADE
            );

            CREATE INDEX IF NOT EXISTS idx_network_sessions_started_at
                ON network_sessions(started_at DESC);

            CREATE INDEX IF NOT EXISTS idx_network_requests_session_captured
                ON network_requests(session_id, captured_at ASC);
            """)
    }

    func insertSession(
        id: UUID,
        startedAt: Date
    ) throws {
        try withStatement("""
            INSERT INTO network_sessions (id, started_at, ended_at, request_count)
            VALUES (?, ?, NULL, 0);
            """) { statement in
            try bindText(id.uuidString, to: statement, index: 1)
            try bindDouble(startedAt.timeIntervalSince1970, to: statement, index: 2)
            _ = try step(statement)
        }
    }

    func insertRequest(
        _ record: NetworkSessionPersistenceManager.RequestRecord,
        sessionID: UUID,
        capturedAt: Date
    ) throws {
        try withStatement("""
            INSERT INTO network_requests (
                id, session_id, url, request_data, response_data, decrypted_response_data,
                request_id, method, status_code, mime_type, start_time, end_time, total_duration,
                is_image, is_encrypted, request_headers_data, response_headers_data,
                error_description_text, error_localized_description_text,
                size, model_index, captured_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
            """) { statement in
            try bindText(record.id.uuidString, to: statement, index: 1)
            try bindText(sessionID.uuidString, to: statement, index: 2)
            try bindText(record.url, to: statement, index: 3)
            try bindBlob(record.requestData, to: statement, index: 4)
            try bindBlob(record.responseData, to: statement, index: 5)
            try bindBlob(record.decryptedResponseData, to: statement, index: 6)
            try bindText(record.requestId, to: statement, index: 7)
            try bindText(record.method, to: statement, index: 8)
            try bindText(record.statusCode, to: statement, index: 9)
            try bindText(record.mimeType, to: statement, index: 10)
            try bindText(record.startTime, to: statement, index: 11)
            try bindText(record.endTime, to: statement, index: 12)
            try bindText(record.totalDuration, to: statement, index: 13)
            try bindInt(record.isImage ? 1 : 0, to: statement, index: 14)
            try bindInt(record.isEncrypted ? 1 : 0, to: statement, index: 15)
            try bindBlob(record.requestHeadersData, to: statement, index: 16)
            try bindBlob(record.responseHeadersData, to: statement, index: 17)
            try bindText(record.errorDescriptionText, to: statement, index: 18)
            try bindText(record.errorLocalizedDescriptionText, to: statement, index: 19)
            try bindText(record.size, to: statement, index: 20)
            try bindInt(Int64(record.modelIndex), to: statement, index: 21)
            try bindDouble(capturedAt.timeIntervalSince1970, to: statement, index: 22)
            _ = try step(statement)
        }
    }

    private static func excludeFromBackup(url: URL) {
        var targetURL = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? targetURL.setResourceValues(values)
    }
}

private extension NetworkSessionSQLiteDatabase.DatabaseError {
    var isRecoverableCorruption: Bool {
        switch self {
        case .openFailed(let code, _), .executeFailed(let code, _):
            return code == SQLITE_CORRUPT || code == SQLITE_NOTADB
        }
    }
}
