//
//  NetworkSessionRequestListViewModel.swift
//  DebugSwift
//
//  Created by Adjie Satryo on 01/10/26.
//

import Foundation
import UIKit

@MainActor
final class NetworkSessionRequestListViewModel {
    let sessionID: UUID

    private var allRequests: [NetworkSessionPersistenceManager.RequestSummary] = []
    private(set) var filteredRequests: [NetworkSessionPersistenceManager.RequestSummary] = []

    init(sessionID: UUID) {
        self.sessionID = sessionID
    }

    var totalRequestsCount: Int {
        allRequests.count
    }

    var numberOfRequests: Int {
        filteredRequests.count
    }

    var isEmpty: Bool {
        filteredRequests.isEmpty
    }

    private func requestSummary(at index: Int) -> NetworkSessionPersistenceManager.RequestSummary? {
        guard index >= 0, index < filteredRequests.count else { return nil }
        return filteredRequests[index]
    }

    func cellModel(at index: Int) -> HttpModel? {
        guard let summary = requestSummary(at: index) else { return nil }
        let model = HttpModel()
        model.url = summary.url.flatMap(URL.init(string:))
        model.method = summary.method
        model.statusCode = summary.statusCode
        model.startTime = summary.startTime
        model.totalDuration = summary.totalDuration
        model.mineType = summary.mimeType
        model.size = summary.size
        model.errorDescription = summary.errorDescriptionText
        model.index = summary.modelIndex
        return model
    }

    func loadRequests(searchQuery: String = "") async throws {
        let summaries = try await NetworkSessionPersistenceManager.shared.fetchRequestSummaries(for: sessionID)
        guard !Task.isCancelled else { return }

        allRequests = summaries
        applyFilter(query: searchQuery)
    }

    func applyFilter(query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            filteredRequests = allRequests
            return
        }

        let lowercaseQuery = trimmed.lowercased()
        filteredRequests = allRequests.filter { request in
            let url = request.url?.lowercased() ?? ""
            let method = request.method?.lowercased() ?? ""
            let statusCode = request.statusCode?.lowercased() ?? ""
            return url.contains(lowercaseQuery)
                || method.contains(lowercaseQuery)
                || statusCode.contains(lowercaseQuery)
        }
    }

    func loadHttpModel(at index: Int) async throws -> HttpModel? {
        guard let summary = requestSummary(at: index),
              let record = try await NetworkSessionPersistenceManager.shared.fetchRequestDetail(id: summary.id) else {
            return nil
        }
        return record.makeHttpModel()
    }

    func exportHAR(from indexPaths: [IndexPath]) async throws {
        guard !indexPaths.isEmpty else { return }
        let sortedIndexPaths = indexPaths.sorted { $0.row < $1.row }
        let selectedIDs = sortedIndexPaths.compactMap { indexPath -> UUID? in
            guard indexPath.row >= 0, indexPath.row < filteredRequests.count else { return nil }
            return filteredRequests[indexPath.row].id
        }
        guard !selectedIDs.isEmpty else { return }

        let records = try await NetworkSessionPersistenceManager.shared.fetchRequests(ids: selectedIDs)
        let selectedModels = records.map { $0.makeHttpModel() }
        guard !selectedModels.isEmpty else { return }
        HARExportAdapter.exportHAR(selectedModels)
    }

    func importSessionRules() async throws -> Int {
        let records = try await NetworkSessionPersistenceManager.shared.fetchRequests(for: sessionID)
        let rules = NetworkSessionRewriteRuleBuilder.makeRules(
            from: records.map { $0.makeHttpModel() }
        )
        guard !rules.isEmpty else { return 0 }
        NetworkInjectionManager.shared.replaceRewriteRulesFromSessionHistory(rules)
        return rules.count
    }
}
