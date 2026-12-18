//
//  NetworkBreakpointManager.swift
//  DebugSwift
//
//  Created by Adjie Satryo Pamungkas on 18/12/26.
//

import UIKit

final class NetworkBreakpointManager: @unchecked Sendable {
    static let shared = NetworkBreakpointManager()
    static let timeoutSeconds = 60

    enum RequestDecision: Sendable {
        case execute(headers: [String: String], body: Data?)
        case cancel
        case abort
    }

    enum ResponseDecision: Sendable {
        case execute(statusCode: Int, headers: [String: String], data: Data)
        case cancel
        case abort
    }

    private enum PersistenceKeys {
        static let rules = "DebugSwift.NetworkBreakpoint.Rules"
    }

    private enum SessionOutcome: Sendable {
        case execute(NetworkBreakpointSnapshot)
        case cancel
        case abort
    }

    private struct QueuedSession {
        let id: UUID
        let snapshot: NetworkBreakpointSnapshot
        let continuation: CheckedContinuation<SessionOutcome, Never>
    }

    private struct ActiveSession {
        let id: UUID
        let originalSnapshot: NetworkBreakpointSnapshot
        var latestSnapshot: NetworkBreakpointSnapshot
        let deadlineUptime: TimeInterval
        var remainingSeconds: Int
        let continuation: CheckedContinuation<SessionOutcome, Never>
    }

    private let stateQueue = DispatchQueue(label: "com.debugswift.breakpoint.state", attributes: .concurrent)
    private let persistenceQueue = DispatchQueue(label: "com.debugswift.breakpoint.persistence", qos: .utility)

    private var _isBetaEnabled = false
    private var _isGlobalEnabled = false
    private var _rules: [NetworkBreakpointRule] = []
    private var didLoadPersistedRules = false

    @MainActor private var pendingSessions: [QueuedSession] = []
    @MainActor private var activeSession: ActiveSession?
    @MainActor private var isDismissingUI = false
    @MainActor private weak var activeSheetNav: UINavigationController?
    @MainActor private weak var activeSheetVC: NetworkBreakpointSheetViewController?
    @MainActor private var countdownTimer: Timer?

    private init() {}

    // MARK: - Rule Store & Persistence

    var isBetaEnabled: Bool {
        stateQueue.sync { _isBetaEnabled }
    }

    func setBetaEnabled(_ enabled: Bool) {
        stateQueue.sync(flags: .barrier) {
            _isBetaEnabled = enabled
            if !enabled {
                _isGlobalEnabled = false
            }
        }
    }

    var isGlobalEnabled: Bool {
        get { stateQueue.sync { _isBetaEnabled && _isGlobalEnabled } }
        set {
            stateQueue.sync(flags: .barrier) {
                guard _isBetaEnabled else {
                    _isGlobalEnabled = false
                    return
                }
                if newValue {
                    ensurePersistedRulesLoadedLocked()
                }
                _isGlobalEnabled = newValue
            }
        }
    }

    var rules: [NetworkBreakpointRule] {
        let existing: [NetworkBreakpointRule]? = stateQueue.sync {
            didLoadPersistedRules ? _rules : nil
        }
        if let existing {
            return existing
        }
        return stateQueue.sync(flags: .barrier) {
            ensurePersistedRulesLoadedLocked()
            return _rules
        }
    }

    func setRules(_ newRules: [NetworkBreakpointRule]) {
        stateQueue.sync(flags: .barrier) {
            didLoadPersistedRules = true
            _rules = newRules
            persistenceQueue.async { [weak self] in
                self?.persistRules(newRules)
            }
        }
    }

    func upsertRule(_ rule: NetworkBreakpointRule) {
        updateRulesLocked { rules in
            if let index = rules.firstIndex(where: { $0.id == rule.id }) {
                rules[index] = rule
            } else {
                rules.insert(rule, at: 0)
            }
        }
    }

    func deleteRule(id: UUID) {
        updateRulesLocked { rules in
            rules.removeAll { $0.id == id }
        }
    }

    func toggleRule(id: UUID) {
        updateRulesLocked { rules in
            guard let index = rules.firstIndex(where: { $0.id == id }) else { return }
            rules[index].isEnabled.toggle()
        }
    }

    func toggleRule(url: URL?, fallbackPattern: String, method: HTTPMethod?) {
        let trimmedPattern = fallbackPattern.trimmingCharacters(in: .whitespacesAndNewlines)
        updateRulesLocked { rules in
            if let exactIndex = rules.firstIndex(where: {
                $0.urlPattern == fallbackPattern
                    && $0.httpMethod == method
                    && !$0.urlPattern.contains("*")
                    && !$0.urlPattern.contains("?")
            }) {
                rules.remove(at: exactIndex)
            } else if let activeBroadIndex = rules.firstIndex(where: {
                $0.isEnabled && Self.ruleMatches($0, url: url, fallbackPattern: fallbackPattern, method: method)
            }) {
                rules[activeBroadIndex].isEnabled = false
            } else if let disabledBroadIndex = rules.firstIndex(where: {
                Self.ruleMatches($0, url: url, fallbackPattern: fallbackPattern, method: method)
            }) {
                rules[disabledBroadIndex].isEnabled = true
            } else {
                guard !trimmedPattern.isEmpty else { return }
                rules.insert(NetworkBreakpointRule(urlPattern: trimmedPattern, httpMethod: method), at: 0)
            }
        }
    }

    func clearRules() {
        setRules([])
    }

    private func updateRulesLocked(_ mutation: (inout [NetworkBreakpointRule]) -> Void) {
        stateQueue.sync(flags: .barrier) {
            ensurePersistedRulesLoadedLocked()
            mutation(&_rules)
            let snapshot = _rules
            // Enqueue persistence inside the barrier so disk writes preserve exact mutation order.
            persistenceQueue.async { [weak self] in
                self?.persistRules(snapshot)
            }
        }
    }

    private func ensurePersistedRulesLoadedLocked() {
        guard !didLoadPersistedRules else { return }
        _rules = loadPersistedRules()
        didLoadPersistedRules = true
    }

    static func ruleMatches(
        _ rule: NetworkBreakpointRule,
        url: URL?,
        fallbackPattern: String?,
        method: HTTPMethod?
    ) -> Bool {
        if let ruleMethod = rule.httpMethod, ruleMethod != method {
            return false
        }
        if let fallbackPattern, rule.urlPattern == fallbackPattern {
            return true
        }
        guard let url else { return false }
        let strategy: URLPatternMatchStrategy = rule.urlPattern.contains("://") ? .full : .contains
        let queryStrategy: URLQueryPatternMatchStrategy = rule.urlPattern.contains("?") ? .subset : .ignore
        return url.matches(
            wildcardPattern: rule.urlPattern,
            strategy: strategy,
            queryStrategy: queryStrategy
        )
    }

    // MARK: - Matching

    func matchingRule(for request: URLRequest) -> NetworkBreakpointRule? {
        let snapshotRules: [NetworkBreakpointRule]? = stateQueue.sync {
            guard _isBetaEnabled, _isGlobalEnabled else { return nil }
            return _rules
        }
        guard let snapshotRules, let url = request.url else { return nil }

        let method = request.httpMethod?.uppercased()
        return snapshotRules.first { rule in
            guard rule.isEnabled else { return false }
            if let ruleMethod = rule.httpMethod, ruleMethod.rawValue != method {
                return false
            }
            let strategy: URLPatternMatchStrategy = rule.urlPattern.contains("://") ? .full : .contains
            let queryStrategy: URLQueryPatternMatchStrategy = rule.urlPattern.contains("?") ? .subset : .ignore
            return url.matches(
                wildcardPattern: rule.urlPattern,
                strategy: strategy,
                queryStrategy: queryStrategy
            )
        }
    }

    // MARK: - Async Interception (FIFO + 60s Auto-Cancel)

    func interceptRequest(
        _ request: URLRequest
    ) async -> RequestDecision {
        let headers = (request.allHTTPHeaderFields ?? [:])
            .sorted { $0.key.lowercased() < $1.key.lowercased() }
            .map { NetworkBreakpointHeaderItem(key: $0.key, value: $0.value) }
        let rawBodyData = request.httpBody ?? request.httpBodyStream?.toData()

        let snapshot = makeSnapshot(
            phase: .request,
            request: request,
            statusCode: nil,
            headers: headers,
            rawBodyData: rawBodyData
        )

        let result = await runPausedSession(snapshot: snapshot)
        switch result {
        case .execute(let edited):
            let updatedHeaders = Self.deduplicatedHeaders(from: edited.headers)
            let updatedBody: Data?
            if edited.isBinaryBody || !edited.isBodyModified {
                updatedBody = edited.rawBodyData
            } else {
                updatedBody = edited.body.isEmpty ? nil : edited.body.data(using: .utf8)
            }
            return .execute(headers: updatedHeaders, body: updatedBody)
        case .cancel:
            return .cancel
        case .abort:
            return .abort
        }
    }

    func interceptResponse(
        request: URLRequest,
        response: HTTPURLResponse,
        data: Data
    ) async -> ResponseDecision {
        let headers = response.allHeaderFields
            .compactMap { key, value -> NetworkBreakpointHeaderItem? in
                guard let keyStr = key as? String else { return nil }
                return .init(key: keyStr, value: "\(value)")
            }
            .sorted { $0.key.lowercased() < $1.key.lowercased() }

        let snapshot = makeSnapshot(
            phase: .response,
            request: request,
            statusCode: response.statusCode,
            headers: headers,
            rawBodyData: data
        )

        let result = await runPausedSession(snapshot: snapshot)
        switch result {
        case .execute(let edited):
            let updatedHeaders = Self.deduplicatedHeaders(from: edited.headers)
            let updatedData: Data
            if edited.isBinaryBody || !edited.isBodyModified {
                updatedData = edited.rawBodyData ?? data
            } else {
                updatedData = edited.body.data(using: .utf8) ?? Data()
            }
            return .execute(
                statusCode: edited.statusCode ?? response.statusCode,
                headers: updatedHeaders,
                data: updatedData
            )
        case .cancel:
            return .cancel
        case .abort:
            return .abort
        }
    }

    // MARK: - Internal @MainActor FIFO Coordinator

    private func runPausedSession(
        snapshot: NetworkBreakpointSnapshot
    ) async -> SessionOutcome {
        let sessionID = UUID()
        let cancellationBox = BreakpointSessionCancellationBox()

        return await withTaskCancellationHandler {
            defer { cancellationBox.finish() }
            return await enqueueSession(
                id: sessionID,
                snapshot: snapshot,
                cancellationBox: cancellationBox
            )
        } onCancel: {
            cancellationBox.cancel()
        }
    }

    @MainActor
    private func enqueueSession(
        id: UUID,
        snapshot: NetworkBreakpointSnapshot,
        cancellationBox: BreakpointSessionCancellationBox
    ) async -> SessionOutcome {
        await withCheckedContinuation { continuation in
            let registered = cancellationBox.register { [weak self] in
                Task { @MainActor [weak self] in
                    self?.handleSessionCancellation(id: id)
                }
            }
            guard registered else {
                continuation.resume(returning: .cancel)
                return
            }

            pendingSessions.append(
                QueuedSession(id: id, snapshot: snapshot, continuation: continuation)
            )

            startNextSessionIfIdle()
        }
    }

    @MainActor
    private func handleSessionCancellation(id: UUID) {
        if let queuedIndex = pendingSessions.firstIndex(where: { $0.id == id }) {
            let removed = pendingSessions.remove(at: queuedIndex)
            removed.continuation.resume(returning: .cancel)
            return
        }

        if activeSession?.id == id {
            finishActiveSession(id: id, outcome: .cancel)
        }
    }

    @MainActor
    private func startNextSessionIfIdle() {
        guard activeSession == nil, !isDismissingUI, !pendingSessions.isEmpty else { return }

        let next = pendingSessions.removeFirst()
        let now = ProcessInfo.processInfo.systemUptime
        activeSession = ActiveSession(
            id: next.id,
            originalSnapshot: next.snapshot,
            latestSnapshot: next.snapshot,
            deadlineUptime: now + TimeInterval(Self.timeoutSeconds),
            remainingSeconds: Self.timeoutSeconds,
            continuation: next.continuation
        )

        startCountdownTimer(for: next.id)
        showSheetForActiveSession(id: next.id)
    }

    @MainActor
    private func showSheetForActiveSession(id sessionID: UUID) {
        guard let session = activeSession, session.id == sessionID else { return }
        NetworkBreakpointMiniBarView.hide()

        if let existingNav = activeSheetNav, existingNav.presentingViewController != nil {
            return
        }

        var snapshotToPresent = session.latestSnapshot
        snapshotToPresent.remainingSeconds = session.remainingSeconds

        let nav = NetworkBreakpointSheetViewController.makePresentedNavigationController(
            snapshot: snapshotToPresent,
            originalSnapshot: session.originalSnapshot
        ) { [weak self] vc in
            self?.bindSheet(vc, for: sessionID)
        }

        activeSheetNav = nav
        presentSheetWhenReady(nav, for: sessionID)
    }

    @MainActor
    private func bindSheet(_ vc: NetworkBreakpointSheetViewController, for sessionID: UUID) {
        activeSheetVC = vc
        vc.onExecute = { [weak self] edited in
            self?.finishActiveSession(id: sessionID, outcome: .execute(edited))
        }
        vc.onCancel = { [weak self] in
            self?.finishActiveSession(id: sessionID, outcome: .cancel)
        }
        vc.onAbort = { [weak self] in
            self?.finishActiveSession(id: sessionID, outcome: .abort)
        }
        vc.onMinimize = { [weak self, weak vc] in
            self?.minimizeActiveSheet(vc, for: sessionID)
        }
    }

    @MainActor
    private func detachSheet(_ vc: NetworkBreakpointSheetViewController?) {
        vc?.onExecute = nil
        vc?.onCancel = nil
        vc?.onAbort = nil
        vc?.onMinimize = nil
        vc?.toolbarItems = nil
    }

    @MainActor
    private func showMiniBarForActiveSession(id sessionID: UUID) {
        guard var session = activeSession, session.id == sessionID else { return }
        session.latestSnapshot.remainingSeconds = session.remainingSeconds
        activeSession = session
        let isModified = session.latestSnapshot.hasEdits(comparedTo: session.originalSnapshot)

        NetworkBreakpointMiniBarView.show(
            snapshot: session.latestSnapshot,
            isModified: isModified,
            totalSeconds: Self.timeoutSeconds,
            onExpand: { [weak self] in
                self?.showSheetForActiveSession(id: sessionID)
            },
            onExecute: { [weak self] in
                guard let self,
                      let current = self.activeSession,
                      current.id == sessionID else { return }
                self.finishActiveSession(id: sessionID, outcome: .execute(current.latestSnapshot))
            },
            onCancel: { [weak self] in
                self?.finishActiveSession(id: sessionID, outcome: .cancel)
            },
            onAbort: { [weak self] in
                self?.finishActiveSession(id: sessionID, outcome: .abort)
            }
        )
    }

    @MainActor
    private func presentSheetWhenReady(_ nav: UINavigationController, for sessionID: UUID) {
        guard activeSession?.id == sessionID, activeSheetNav === nav else { return }

        var presenter: UIViewController? = WindowManager.rootNavigation
        while let presented = presenter?.presentedViewController, !presented.isBeingDismissed {
            presenter = presented
        }

        guard let presenter else {
            finishActiveSession(id: sessionID, outcome: .cancel)
            return
        }

        let activeCoordinator = presenter.presentedViewController?.transitionCoordinator
            ?? presenter.transitionCoordinator
        if let coordinator = activeCoordinator {
            coordinator.animate(alongsideTransition: nil) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.presentSheetWhenReady(nav, for: sessionID)
                }
            }
            return
        }

        presenter.present(nav, animated: true)
    }

    @MainActor
    private func minimizeActiveSheet(
        _ vc: NetworkBreakpointSheetViewController?,
        for sessionID: UUID
    ) {
        guard activeSession?.id == sessionID else { return }

        if let current = vc?.currentSnapshot {
            activeSession?.latestSnapshot = current
        }

        detachSheet(vc)

        let navToDismiss = activeSheetNav
        activeSheetVC = nil

        if let navToDismiss, navToDismiss.presentingViewController != nil {
            dismissNavigationController(navToDismiss) { [weak self] in
                Task { @MainActor [weak self] in
                    if self?.activeSheetNav === navToDismiss {
                        self?.activeSheetNav = nil
                    }
                    self?.showMiniBarForActiveSession(id: sessionID)
                }
            }
        } else {
            activeSheetNav = nil
            showMiniBarForActiveSession(id: sessionID)
        }
    }

    @MainActor
    private func startCountdownTimer(for sessionID: UUID) {
        countdownTimer?.invalidate()
        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self,
                      var session = self.activeSession,
                      session.id == sessionID else { return }

                let remaining = max(
                    0,
                    Int(ceil(session.deadlineUptime - ProcessInfo.processInfo.systemUptime))
                )
                session.remainingSeconds = remaining
                session.latestSnapshot.remainingSeconds = remaining
                self.activeSession = session

                self.activeSheetVC?.updateCountdown(remaining)
                NetworkBreakpointMiniBarView.updateCountdown(remaining)

                if remaining == 0 {
                    self.finishActiveSession(id: sessionID, outcome: .cancel)
                }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        countdownTimer = timer
    }

    @MainActor
    private func finishActiveSession(id: UUID, outcome: SessionOutcome) {
        guard let current = activeSession, current.id == id else { return }
        activeSession = nil
        isDismissingUI = true
        current.continuation.resume(returning: outcome)

        dismissActiveUI { [weak self] in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isDismissingUI = false
                self.startNextSessionIfIdle()
            }
        }
    }

    @MainActor
    private func dismissActiveUI(completion: @escaping @Sendable () -> Void) {
        countdownTimer?.invalidate()
        countdownTimer = nil
        NetworkBreakpointMiniBarView.hide()

        detachSheet(activeSheetVC)

        let nav = activeSheetNav
        activeSheetNav = nil
        activeSheetVC = nil

        dismissNavigationController(nav, completion: completion)
    }

    @MainActor
    private func dismissNavigationController(
        _ nav: UINavigationController?,
        retriesRemaining: Int = 3,
        completion: @escaping @Sendable () -> Void
    ) {
        guard let nav, let presenter = nav.presentingViewController else {
            completion()
            return
        }

        let isTransitioning = nav.isBeingPresented
            || nav.isBeingDismissed
            || nav.presentedViewController?.isBeingPresented == true
            || nav.presentedViewController?.isBeingDismissed == true

        if isTransitioning {
            if let coordinator = nav.presentedViewController?.transitionCoordinator ?? nav.transitionCoordinator {
                coordinator.animate(alongsideTransition: nil) { [weak self] _ in
                    Task { @MainActor [weak self] in
                        guard let self else { completion(); return }
                        self.dismissNavigationController(nav, retriesRemaining: retriesRemaining, completion: completion)
                    }
                }
                return
            }

            if retriesRemaining > 0 {
                Task { @MainActor [weak self] in
                    await Task.yield()
                    guard let self else { completion(); return }
                    self.dismissNavigationController(nav, retriesRemaining: retriesRemaining - 1, completion: completion)
                }
                return
            }
        }

        presenter.dismiss(animated: true) {
            completion()
        }
    }

    // MARK: - Helpers

    private func makeSnapshot(
        phase: BreakpointPhase,
        request: URLRequest,
        statusCode: Int?,
        headers: [NetworkBreakpointHeaderItem],
        rawBodyData: Data?
    ) -> NetworkBreakpointSnapshot {
        let host = request.url?.host ?? ""
        let path = request.url?.path ?? ""
        let query = request.url?.query.map { "?\($0)" } ?? ""
        let endpoint = "\(host)\(path)\(query)"
        let (bodyText, isBinary) = Self.describeBody(rawBodyData)

        return .init(
            phase: phase,
            method: request.httpMethod ?? "GET",
            endpoint: endpoint.isEmpty ? (request.url?.absoluteString ?? "") : endpoint,
            statusCode: statusCode,
            headers: headers,
            body: bodyText,
            rawBodyData: rawBodyData,
            isBinaryBody: isBinary,
            isBodyModified: false,
            remainingSeconds: Self.timeoutSeconds
        )
    }

    private static func deduplicatedHeaders(
        from items: [NetworkBreakpointHeaderItem]
    ) -> [String: String] {
        var canonicalKeyByLowercased: [String: String] = [:]
        var result: [String: String] = [:]
        for item in items {
            let lowercased = item.key.lowercased()
            if let previousKey = canonicalKeyByLowercased[lowercased], previousKey != item.key {
                result.removeValue(forKey: previousKey)
            }
            canonicalKeyByLowercased[lowercased] = item.key
            result[item.key] = item.value
        }
        return result
    }

    private static func describeBody(_ data: Data?) -> (text: String, isBinary: Bool) {
        guard let data, !data.isEmpty else {
            return ("", false)
        }
        if let text = String(data: data, encoding: .utf8) {
            return (text, false)
        }
        let formattedSize = ByteCountFormatter.string(
            fromByteCount: Int64(data.count),
            countStyle: .file
        )
        return ("<Binary payload: \(formattedSize)>", true)
    }

    private func loadPersistedRules() -> [NetworkBreakpointRule] {
        guard let data = UserDefaults.standard.data(forKey: PersistenceKeys.rules),
              let decoded = try? JSONDecoder().decode([NetworkBreakpointRule].self, from: data) else {
            return []
        }
        return decoded
    }

    private func persistRules(_ rules: [NetworkBreakpointRule]) {
        if rules.isEmpty {
            UserDefaults.standard.removeObject(forKey: PersistenceKeys.rules)
            return
        }
        if let data = try? JSONEncoder().encode(rules) {
            UserDefaults.standard.set(data, forKey: PersistenceKeys.rules)
        }
    }
}
