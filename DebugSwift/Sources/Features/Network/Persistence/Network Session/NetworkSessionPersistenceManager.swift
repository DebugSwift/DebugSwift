//
//  NetworkSessionPersistenceManager.swift
//  DebugSwift
//
//  Created by Adjie Satryo on 16/05/26.
//

import Foundation
import UIKit

@MainActor
final class NetworkSessionPersistenceManager {
    private enum Preference {
        static let enabledKey = "DebugSwift.Network.SessionPersistence.Enabled"
        static let retentionDaysKey = "DebugSwift.Network.SessionPersistence.RetentionDays"
        static let batchSizeKey = "DebugSwift.Network.SessionPersistence.BatchSize"
        static let compressionMethodKey = "DebugSwift.Network.SessionPersistence.CompressionMethod"
        static let defaultRetentionDays = 7
        static let defaultBatchSize = 2
        static let defaultCompressionMethod: NetworkPayloadCompressionMethod = .lzfse
    }

    enum HistoryError: Error {
        case unavailable
    }

    private struct Settings: Equatable {
        var retentionDays: Int
        var batchSize: Int
        var compression: NetworkPayloadCompressionMethod
    }

    static let shared: NetworkSessionPersistenceManager = {
        let manager = NetworkSessionPersistenceManager()
        manager.observeBackgrounding()
        return manager
    }()

    private let defaults: UserDefaults
    private let store: NetworkSessionPersistenceStore
    private var backgroundTaskID: UIBackgroundTaskIdentifier = .invalid

    private(set) var isEnabled = false
    private var settings: Settings

    init(
        defaults: UserDefaults = .standard,
        store: NetworkSessionPersistenceStore = NetworkSessionPersistenceStore()
    ) {
        self.defaults = defaults
        self.store = store
        settings = Self.settings(from: defaults)
    }

    nonisolated static var isPersistenceEnabledPreference: Bool {
        UserDefaults.standard.bool(forKey: Preference.enabledKey)
    }

    nonisolated static var retentionDaysPreference: Int {
        settings(from: .standard).retentionDays
    }

    nonisolated static var batchSizePreference: Int {
        settings(from: .standard).batchSize
    }

    nonisolated static var compressionMethodPreference: NetworkPayloadCompressionMethod {
        settings(from: .standard).compression
    }

    nonisolated private static func settings(from defaults: UserDefaults) -> Settings {
        let retentionDays = defaults.integer(forKey: Preference.retentionDaysKey)
        let batchSize = defaults.object(forKey: Preference.batchSizeKey) as? Int ?? Preference.defaultBatchSize
        let compression = defaults.string(forKey: Preference.compressionMethodKey)
            .flatMap(NetworkPayloadCompressionMethod.init(rawValue:))
        return Settings(
            retentionDays: retentionDays > 0 ? retentionDays : Preference.defaultRetentionDays,
            batchSize: max(1, batchSize),
            compression: compression ?? Preference.defaultCompressionMethod
        )
    }

    nonisolated static func setCompressionMethod(_ method: NetworkPayloadCompressionMethod) {
        UserDefaults.standard.set(method.rawValue, forKey: Preference.compressionMethodKey)
        Task { @MainActor in
            let manager = NetworkSessionPersistenceManager.shared
            let latest = Self.compressionMethodPreference
            manager.settings.compression = latest
            await manager.store.updateCompressionMethod(latest)
        }
    }

    func activateFromPreferences() {
        if defaults.bool(forKey: Preference.enabledKey) {
            guard !isEnabled else { return }
            enable()
        } else if isEnabled {
            disable()
        }
    }

    func enable() {
        defaults.set(true, forKey: Preference.enabledKey)
        isEnabled = true
        let saved = Self.settings(from: defaults)
        settings = saved
        Task {
            await store.enable(
                retentionDays: saved.retentionDays,
                batchSize: saved.batchSize,
                compressionMethod: saved.compression
            )
        }
    }

    func enable(
        retentionDays: Int,
        batchSize: Int,
        compressionMethod: NetworkPayloadCompressionMethod = NetworkSessionPersistenceManager.compressionMethodPreference
    ) async {
        saveSettings(retentionDays: retentionDays, batchSize: batchSize, compressionMethod: compressionMethod)
        defaults.set(true, forKey: Preference.enabledKey)
        isEnabled = true
        await store.enable(
            retentionDays: settings.retentionDays,
            batchSize: settings.batchSize,
            compressionMethod: settings.compression
        )
    }

    func configure(
        retentionDays: Int,
        batchSize: Int,
        compressionMethod: NetworkPayloadCompressionMethod = Preference.defaultCompressionMethod
    ) async {
        if isEnabled {
            await enable(
                retentionDays: retentionDays,
                batchSize: batchSize,
                compressionMethod: compressionMethod
            )
            return
        }

        saveSettings(retentionDays: retentionDays, batchSize: batchSize, compressionMethod: compressionMethod)
    }

    private func saveSettings(
        retentionDays: Int, batchSize: Int, compressionMethod: NetworkPayloadCompressionMethod
    ) {
        settings = Settings(
            retentionDays: max(1, retentionDays), batchSize: max(1, batchSize), compression: compressionMethod
        )
        defaults.set(settings.retentionDays, forKey: Preference.retentionDaysKey)
        defaults.set(settings.batchSize, forKey: Preference.batchSizeKey)
        defaults.set(settings.compression.rawValue, forKey: Preference.compressionMethodKey)
    }

    func disable() {
        defaults.set(false, forKey: Preference.enabledKey)
        isEnabled = false
        Task {
            await store.disable()
        }
    }

    func flushPendingWrites() async {
        guard isEnabled else { return }
        await store.flush()
    }

    func persist(_ capture: PendingCapture) async {
        guard isEnabled else { return }
        await store.persist(capture)
    }

    func purgeExpiredSessions(retentionDays: Int = 7) async {
        guard isEnabled else { return }
        await store.purgeExpiredSessions(retentionDays: retentionDays)
    }

    func fetchSessions() async throws -> [SessionRecord] {
        guard isEnabled else { throw HistoryError.unavailable }
        return try await store.fetchSessions()
    }

    func activeSessionID() async -> UUID? {
        guard isEnabled else { return nil }
        return await store.activeSessionID()
    }

    func fetchRequestSummaries(for sessionID: UUID) async throws -> [RequestSummary] {
        guard isEnabled else { throw HistoryError.unavailable }
        return try await store.fetchRequestSummaries(for: sessionID)
    }

    func fetchRequestDetail(id: UUID) async throws -> RequestRecord? {
        guard isEnabled else { throw HistoryError.unavailable }
        return try await store.fetchRequestDetail(id: id)
    }

    func fetchRequests(for sessionID: UUID) async throws -> [RequestRecord] {
        guard isEnabled else { throw HistoryError.unavailable }
        return try await store.fetchRequests(for: sessionID)
    }

    func fetchRequests(ids: [UUID]) async throws -> [RequestRecord] {
        guard isEnabled else { throw HistoryError.unavailable }
        return try await store.fetchRequests(ids: ids)
    }

    func deleteSession(id: UUID) async throws {
        guard isEnabled else { throw HistoryError.unavailable }
        try await store.deleteSession(id: id)
    }

    func deleteAllSessions() async throws {
        guard isEnabled else { throw HistoryError.unavailable }
        try await store.deleteAllSessions()
    }

    nonisolated static func enqueuePersist(from model: HttpModel) {
        guard isPersistenceEnabledPreference,
              let capture = makeCapture(from: model) else { return }
        Task { @MainActor in
            await NetworkSessionPersistenceManager.shared.persist(capture)
        }
    }

    private func observeBackgrounding() {
        _ = NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: .main
        ) { _ in
            Task { @MainActor in
                await NetworkSessionPersistenceManager.shared.flushInBackground()
            }
        }
    }

    private func flushInBackground() async {
        guard isEnabled, backgroundTaskID == .invalid else { return }

        let taskID = UIApplication.shared.beginBackgroundTask(
            withName: "DebugSwift.NetworkSessionFlush"
        ) {
            MainActor.assumeIsolated {
                NetworkSessionPersistenceManager.shared.endBackgroundTask()
            }
        }
        guard taskID != .invalid else {
            await flushPendingWrites()
            return
        }

        backgroundTaskID = taskID
        await flushPendingWrites()
        if backgroundTaskID == taskID { endBackgroundTask() }
    }

    private func endBackgroundTask() {
        guard backgroundTaskID != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTaskID)
        backgroundTaskID = .invalid
    }
}
