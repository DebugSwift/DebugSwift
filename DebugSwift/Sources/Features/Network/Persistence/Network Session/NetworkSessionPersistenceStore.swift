//
//  NetworkSessionPersistenceStore.swift
//  DebugSwift
//
//  Created by Adjie Satryo Pamungkas on 21/05/26.
//

import Foundation

actor NetworkSessionPersistenceStore {
    private struct ActiveSession {
        let id: UUID
        let startedAt: Date
        var pendingWrites: [NetworkSessionSQLiteDatabase.RequestWrite] = []
    }

    private let databaseURL: URL?
    private var database: NetworkSessionSQLiteDatabase?
    private var activeSession: ActiveSession?
    private var isEnabled = false
    private var saveBatchSize = 2
    private var compressionMethod: NetworkPayloadCompressionMethod = .lzfse

    init(url: URL? = NetworkSessionSQLiteDatabase.defaultURL) {
        self.databaseURL = url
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
            try beginSessionIfNeeded(startedAt: capture.capturedAt)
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
            try requireDatabase().deleteSessions(startedBefore: cutoff)
            if let activeSession, activeSession.startedAt < cutoff {
                self.activeSession = nil
            }
        } catch {
            Debug.print("DebugSwift network session persistence failed to purge expired sessions: \(error)")
        }
    }

    func fetchSessions() throws -> [NetworkSessionPersistenceManager.SessionRecord] {
        flush()
        return try requireDatabase().fetchSessions()
    }

    func activeSessionID() -> UUID? {
        activeSession?.id
    }

    func fetchRequestSummaries(
        for sessionID: UUID
    ) throws -> [NetworkSessionPersistenceManager.RequestSummary] {
        if sessionID == activeSession?.id { flush() }
        return try requireDatabase().fetchRequestSummaries(for: sessionID)
    }

    func fetchRequestDetail(id: UUID) throws -> NetworkSessionPersistenceManager.RequestRecord? {
        try requireDatabase().fetchRequestDetail(id: id)
    }

    func fetchRequests(for sessionID: UUID) throws -> [NetworkSessionPersistenceManager.RequestRecord] {
        if sessionID == activeSession?.id { flush() }
        return try requireDatabase().fetchRequests(for: sessionID)
    }

    func fetchRequests(ids: [UUID]) throws -> [NetworkSessionPersistenceManager.RequestRecord] {
        guard !ids.isEmpty else { return [] }
        return try requireDatabase().fetchRequests(ids: ids)
    }

    func deleteSession(id: UUID) throws {
        try requireDatabase().deleteSession(id: id)
        if activeSession?.id == id { activeSession = nil }
    }

    func deleteAllSessions() throws {
        try requireDatabase().deleteAllSessions()
        activeSession = nil
    }

    private func requireDatabase() throws -> NetworkSessionSQLiteDatabase {
        if let database { return database }
        let opened = try NetworkSessionSQLiteDatabase.open(url: databaseURL)
        self.database = opened
        return opened
    }

    private func beginSessionIfNeeded(startedAt: Date) throws {
        guard activeSession == nil else { return }
        let id = UUID()
        try requireDatabase().insertSession(id: id, startedAt: startedAt)
        activeSession = ActiveSession(id: id, startedAt: startedAt)
    }

    private func flushPendingWrites() throws {
        guard let session = activeSession,
              !session.pendingWrites.isEmpty,
              let database else { return }

        let writes = session.pendingWrites
        activeSession?.pendingWrites.removeAll(keepingCapacity: true)
        try database.flushRequests(writes, sessionID: session.id)
    }
}
