//
//  NetworkBreakpointListState.swift
//  DebugSwift
//
//  Created by Adjie Satryo Pamungkas on 18/12/26.
//

import Foundation

@MainActor
final class NetworkBreakpointListState {
    static let shared = NetworkBreakpointListState()

    var isBetaEnabled: Bool {
        FeatureHandling.enabledBetaFeatures.contains(.networkBreakpoints)
    }

    var isGlobalEnabled: Bool {
        get { isBetaEnabled && NetworkBreakpointManager.shared.isGlobalEnabled }
        set {
            guard isBetaEnabled else {
                NetworkBreakpointManager.shared.setBetaEnabled(false)
                return
            }
            NetworkBreakpointManager.shared.setBetaEnabled(true)
            NetworkBreakpointManager.shared.isGlobalEnabled = newValue
        }
    }

    var rules: [NetworkBreakpointRule] {
        get { NetworkBreakpointManager.shared.rules }
        set { NetworkBreakpointManager.shared.setRules(newValue) }
    }

    private init() {}

    func upsertRule(_ rule: NetworkBreakpointRule) {
        NetworkBreakpointManager.shared.upsertRule(rule)
    }

    func deleteRule(id: UUID) {
        NetworkBreakpointManager.shared.deleteRule(id: id)
    }

    func toggleRule(id: UUID) {
        NetworkBreakpointManager.shared.toggleRule(id: id)
    }

    func toggleRule(url: URL?, fallbackPattern: String, method: HTTPMethod?) {
        NetworkBreakpointManager.shared.toggleRule(url: url, fallbackPattern: fallbackPattern, method: method)
    }

    func clearRules() {
        NetworkBreakpointManager.shared.clearRules()
    }

    func ribbonState(url: URL?, fallbackPattern: String, method: HTTPMethod?) -> BreakpointRibbonState {
        let currentRules = rules
        let matchedRule = currentRules.first(where: {
            $0.isEnabled && NetworkBreakpointManager.ruleMatches($0, url: url, fallbackPattern: fallbackPattern, method: method)
        }) ?? currentRules.first(where: {
            NetworkBreakpointManager.ruleMatches($0, url: url, fallbackPattern: fallbackPattern, method: method)
        })

        guard let rule = matchedRule else {
            return .none
        }
        guard isGlobalEnabled else { return .muted }
        return rule.isEnabled ? .active : .disabled
    }
}
