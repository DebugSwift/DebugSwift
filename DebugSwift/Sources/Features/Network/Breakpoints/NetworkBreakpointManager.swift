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

    private final class DecisionBox<T: Sendable>: @unchecked Sendable {
        var value: T?
    }

    private let stateQueue = DispatchQueue(label: "com.debugswift.breakpoint.state", attributes: .concurrent)
    private let fifoQueue = DispatchQueue(label: "com.debugswift.breakpoint.fifo")

    private var _isGlobalEnabled = false
    private var _rules: [NetworkBreakpointRule] = []

    @MainActor private weak var activeSheetNav: UINavigationController?
    @MainActor private weak var activeSheetVC: NetworkBreakpointSheetViewController?
    @MainActor private var activeRemainingSeconds = 60
    @MainActor private var countdownTimer: Timer?
    @MainActor private var reopenActiveSheet: (() -> Void)?

    private init() {
        _rules = loadPersistedRules()
    }

    // MARK: - Rule Store & Persistence

    var isGlobalEnabled: Bool {
        get { stateQueue.sync { _isGlobalEnabled } }
        set {
            stateQueue.async(flags: .barrier) { [weak self] in
                self?._isGlobalEnabled = newValue
            }
        }
    }

    var rules: [NetworkBreakpointRule] {
        stateQueue.sync { _rules }
    }

    func setRules(_ newRules: [NetworkBreakpointRule]) {
        stateQueue.async(flags: .barrier) { [weak self] in
            self?._rules = newRules
            self?.persistRules(newRules)
        }
    }

    // MARK: - Matching

    func matchingRule(for request: URLRequest) -> NetworkBreakpointRule? {
        let (enabled, snapshotRules) = stateQueue.sync { (_isGlobalEnabled, _rules) }
        guard enabled, let url = request.url else { return nil }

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

    // MARK: - Interception (FIFO + 60s Auto-Cancel)

    func interceptRequest(
        _ request: URLRequest,
        rule: NetworkBreakpointRule
    ) -> RequestDecision {
        guard !Thread.isMainThread else { return .cancel }

        let headers = (request.allHTTPHeaderFields ?? [:])
            .sorted { $0.key.lowercased() < $1.key.lowercased() }
            .map { NetworkBreakpointSheetViewController.HeaderItem(key: $0.key, value: $0.value) }
        let bodyString = Self.extractBodyString(from: request)

        let snapshot = makeSnapshot(
            phase: .request,
            rule: rule,
            request: request,
            statusCode: nil,
            headers: headers,
            body: bodyString
        )

        let result = runPausedSession(snapshot: snapshot, ruleID: rule.id)
        switch result {
        case .execute(let edited):
            let updatedHeaders = Dictionary(
                edited.headers.map { ($0.key, $0.value) },
                uniquingKeysWith: { _, latest in latest }
            )
            let updatedBody: Data? = edited.body.isEmpty ? nil : edited.body.data(using: .utf8)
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
        data: Data,
        rule: NetworkBreakpointRule
    ) -> ResponseDecision {
        guard !Thread.isMainThread else { return .cancel }

        let headers = response.allHeaderFields
            .compactMap { key, value -> NetworkBreakpointSheetViewController.HeaderItem? in
                guard let keyStr = key as? String else { return nil }
                return .init(key: keyStr, value: "\(value)")
            }
            .sorted { $0.key.lowercased() < $1.key.lowercased() }
        let bodyString = String(data: data, encoding: .utf8) ?? ""

        let snapshot = makeSnapshot(
            phase: .response,
            rule: rule,
            request: request,
            statusCode: response.statusCode,
            headers: headers,
            body: bodyString
        )

        let result = runPausedSession(snapshot: snapshot, ruleID: rule.id)
        switch result {
        case .execute(let edited):
            let updatedHeaders = Dictionary(
                edited.headers.map { ($0.key, $0.value) },
                uniquingKeysWith: { _, latest in latest }
            )
            let updatedData = edited.body.data(using: .utf8) ?? Data()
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

    // MARK: - Internal FIFO Coordinator

    private enum SessionOutcome: Sendable {
        case execute(NetworkBreakpointSheetViewController.Snapshot)
        case cancel
        case abort
    }

    private func runPausedSession(
        snapshot: NetworkBreakpointSheetViewController.Snapshot,
        ruleID: UUID
    ) -> SessionOutcome {
        incrementHitCount(for: ruleID)

        return fifoQueue.sync {
            let semaphore = DispatchSemaphore(value: 0)
            let box = DecisionBox<SessionOutcome>()
            let lock = NSLock()

            let complete: @Sendable (SessionOutcome) -> Void = { outcome in
                lock.lock()
                let alreadyResolved = box.value != nil
                if !alreadyResolved {
                    box.value = outcome
                }
                lock.unlock()

                if !alreadyResolved {
                    Task { @MainActor in
                        self.dismissActiveUI {
                            semaphore.signal()
                        }
                    }
                }
            }

            Task { @MainActor in
                self.presentBreakpointUI(snapshot: snapshot, complete: complete)
            }

            let waitResult = semaphore.wait(timeout: .now() + .seconds(Self.timeoutSeconds))
            if waitResult == .timedOut {
                complete(.cancel)
            }

            lock.lock()
            let finalOutcome = box.value ?? .cancel
            lock.unlock()
            return finalOutcome
        }
    }

    @MainActor
    private func presentBreakpointUI(
        snapshot: NetworkBreakpointSheetViewController.Snapshot,
        complete: @escaping @Sendable (SessionOutcome) -> Void
    ) {
        var latestSnapshot = snapshot
        activeRemainingSeconds = Self.timeoutSeconds

        let showSheet: @MainActor () -> Void = { [weak self] in
            guard let self else { return }
            NetworkBreakpointMiniBarView.hide()
            if let existingNav = self.activeSheetNav, existingNav.presentingViewController != nil {
                return
            }

            latestSnapshot.remainingSeconds = self.activeRemainingSeconds
            let nav = NetworkBreakpointSheetViewController.makePresentedNavigationController(snapshot: latestSnapshot) { [weak self] vc in
                self?.activeSheetVC = vc
                vc.onExecute = { edited in complete(.execute(edited)) }
                vc.onCancel = { complete(.cancel) }
                vc.onAbort = { complete(.abort) }
                vc.onMinimize = { [weak self, weak vc] in
                    vc?.onExecute = nil
                    vc?.onCancel = nil
                    vc?.onAbort = nil
                    vc?.onMinimize = nil
                    vc?.toolbarItems = nil
                    vc?.dismiss(animated: true) {
                        guard let self else { return }
                        latestSnapshot.remainingSeconds = self.activeRemainingSeconds
                        NetworkBreakpointMiniBarView.show(
                            snapshot: latestSnapshot,
                            totalSeconds: Self.timeoutSeconds,
                            onExpand: { [weak self] in
                                self?.reopenActiveSheet?()
                            },
                            onExecute: { complete(.execute(latestSnapshot)) },
                            onCancel: { complete(.cancel) },
                            onAbort: { complete(.abort) }
                        )
                    }
                }
            }

            self.activeSheetNav = nav
            var presenter: UIViewController? = WindowManager.rootNavigation
            while let presented = presenter?.presentedViewController, !presented.isBeingDismissed {
                presenter = presented
            }
            presenter?.present(nav, animated: true)
        }

        reopenActiveSheet = showSheet
        showSheet()

        countdownTimer?.invalidate()
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.activeRemainingSeconds = max(0, self.activeRemainingSeconds - 1)
                self.activeSheetVC?.updateCountdown(self.activeRemainingSeconds)
            }
        }
    }

    @MainActor
    private func dismissActiveUI(completion: @escaping @Sendable () -> Void) {
        countdownTimer?.invalidate()
        countdownTimer = nil
        reopenActiveSheet = nil
        NetworkBreakpointMiniBarView.hide()

        if let vc = activeSheetVC {
            vc.onExecute = nil
            vc.onCancel = nil
            vc.onAbort = nil
            vc.onMinimize = nil
            vc.toolbarItems = nil
        }

        let nav = activeSheetNav
        activeSheetNav = nil
        activeSheetVC = nil

        if let nav, nav.presentingViewController != nil, !nav.isBeingDismissed {
            nav.dismiss(animated: true) {
                completion()
            }
        } else {
            completion()
        }
    }

    // MARK: - Helpers

    private func incrementHitCount(for ruleID: UUID) {
        stateQueue.async(flags: .barrier) { [weak self] in
            guard let self,
                  let index = self._rules.firstIndex(where: { $0.id == ruleID }) else { return }
            self._rules[index].hitCount += 1
        }
    }

    private func makeSnapshot(
        phase: BreakpointPhase,
        rule: NetworkBreakpointRule,
        request: URLRequest,
        statusCode: Int?,
        headers: [NetworkBreakpointSheetViewController.HeaderItem],
        body: String
    ) -> NetworkBreakpointSheetViewController.Snapshot {
        let host = request.url?.host ?? ""
        let path = request.url?.path ?? ""
        let query = request.url?.query.map { "?\($0)" } ?? ""
        let endpoint = "\(host)\(path)\(query)"
        return .init(
            phase: phase,
            method: request.httpMethod ?? "GET",
            endpoint: endpoint.isEmpty ? (request.url?.absoluteString ?? "") : endpoint,
            statusCode: statusCode,
            headers: headers,
            body: body,
            remainingSeconds: Self.timeoutSeconds
        )
    }

    private static func extractBodyString(from request: URLRequest) -> String {
        if let data = request.httpBody, let text = String(data: data, encoding: .utf8) {
            return text
        }
        if let stream = request.httpBodyStream {
            stream.open()
            defer { stream.close() }
            var data = Data()
            var buffer = [UInt8](repeating: 0, count: 4096)
            while stream.hasBytesAvailable {
                let read = stream.read(&buffer, maxLength: buffer.count)
                if read > 0 {
                    data.append(buffer, count: read)
                } else {
                    break
                }
            }
            return String(data: data, encoding: .utf8) ?? ""
        }
        return ""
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
