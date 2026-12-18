//
//  NetworkBreakpointListState.swift
//  DebugSwift
//
//  Created by Adjie Satryo Pamungkas on 18/12/26.
//

import UIKit

enum BreakpointPhase: String, Sendable {
    case request = "REQ"
    case response = "RES"

    var tintColor: UIColor {
        switch self {
        case .request: return DebugSwiftTheme.Colors.warning
        case .response: return DebugSwiftTheme.Colors.cyan
        }
    }
}

enum BreakpointRibbonState: Hashable {
    case none
    case active
    case disabled
    case muted

    private static let defaultSize = CGSize(width: 22, height: 13)
    @MainActor private static var cachedIcons: [BreakpointRibbonState: UIImage] = [:]

    @MainActor
    func iconImage(size: CGSize = BreakpointRibbonState.defaultSize) -> UIImage {
        if size == Self.defaultSize, let cached = Self.cachedIcons[self] {
            return cached
        }

        let image = UIGraphicsImageRenderer(size: size).image { _ in
            let rect = CGRect(origin: .zero, size: size).insetBy(dx: 0.75, dy: 0.75)
            let tip: CGFloat = 4.5
            let r: CGFloat = 2.0
            let path = UIBezierPath()
            path.move(to: CGPoint(x: rect.minX + r, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX - tip, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX - tip, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX + r, y: rect.maxY))
            path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY - r), controlPoint: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
            path.addQuadCurve(to: CGPoint(x: rect.minX + r, y: rect.minY), controlPoint: CGPoint(x: rect.minX, y: rect.minY))
            path.close()

            switch self {
            case .none:
                DebugSwiftTheme.Colors.tertiaryText.setStroke()
                path.lineWidth = 1.2
                path.setLineDash([2.5, 2.0], count: 2, phase: 0)
                path.stroke()
            case .active:
                DebugSwiftTheme.Colors.accent.setFill()
                path.fill()
            case .disabled:
                DebugSwiftTheme.Colors.accent.withAlphaComponent(0.28).setFill()
                path.fill()
                DebugSwiftTheme.Colors.accent.setStroke()
                path.lineWidth = 1.2
                path.stroke()
            case .muted:
                DebugSwiftTheme.Colors.secondaryText.withAlphaComponent(0.25).setFill()
                path.fill()
                DebugSwiftTheme.Colors.secondaryText.setStroke()
                path.lineWidth = 1.2
                path.stroke()
            }
        }.withRenderingMode(.alwaysOriginal)

        if size == Self.defaultSize {
            Self.cachedIcons[self] = image
        }
        return image
    }
}

struct NetworkBreakpointRule: Codable, Equatable, Sendable {
    let id: UUID
    var urlPattern: String
    var httpMethod: HTTPMethod?
    var isEnabled: Bool
    var breakOnRequest: Bool
    var breakOnResponse: Bool
    var hitCount: Int

    init(
        id: UUID = UUID(),
        urlPattern: String,
        httpMethod: HTTPMethod? = nil,
        isEnabled: Bool = true,
        breakOnRequest: Bool = true,
        breakOnResponse: Bool = true,
        hitCount: Int = 0
    ) {
        self.id = id
        self.urlPattern = urlPattern
        self.httpMethod = httpMethod
        self.isEnabled = isEnabled
        self.breakOnRequest = breakOnRequest
        self.breakOnResponse = breakOnResponse
        self.hitCount = hitCount
    }
}

@MainActor
final class NetworkBreakpointListState {
    static let shared = NetworkBreakpointListState()

    var isGlobalEnabled: Bool {
        get { NetworkBreakpointManager.shared.isGlobalEnabled }
        set { NetworkBreakpointManager.shared.isGlobalEnabled = newValue }
    }

    var rules: [NetworkBreakpointRule] {
        get { NetworkBreakpointManager.shared.rules }
        set { NetworkBreakpointManager.shared.setRules(newValue) }
    }

    private init() {}

    func mutateRules(_ transform: @escaping @Sendable (inout [NetworkBreakpointRule]) -> Void) {
        NetworkBreakpointManager.shared.mutateRules(transform)
    }

    func toggleRule(url: URL?, fallbackPattern: String, method: HTTPMethod?) {
        let trimmedPattern = fallbackPattern.trimmingCharacters(in: .whitespacesAndNewlines)
        mutateRules { updated in
            if let exactIndex = updated.firstIndex(where: {
                $0.urlPattern == fallbackPattern
                    && $0.httpMethod == method
                    && !$0.urlPattern.contains("*")
                    && !$0.urlPattern.contains("?")
            }) {
                updated.remove(at: exactIndex)
            } else if let activeBroadIndex = updated.firstIndex(where: {
                $0.isEnabled && Self.matches($0, url: url, fallbackPattern: fallbackPattern, method: method)
            }) {
                updated[activeBroadIndex].isEnabled = false
            } else if let disabledBroadIndex = updated.firstIndex(where: {
                Self.matches($0, url: url, fallbackPattern: fallbackPattern, method: method)
            }) {
                updated[disabledBroadIndex].isEnabled = true
            } else {
                guard !trimmedPattern.isEmpty else { return }
                updated.insert(NetworkBreakpointRule(urlPattern: trimmedPattern, httpMethod: method), at: 0)
            }
        }
    }

    func ribbonState(url: URL?, fallbackPattern: String, method: HTTPMethod?) -> BreakpointRibbonState {
        let currentRules = rules
        let matchedRule = currentRules.first(where: {
            $0.isEnabled && Self.matches($0, url: url, fallbackPattern: fallbackPattern, method: method)
        }) ?? currentRules.first(where: {
            Self.matches($0, url: url, fallbackPattern: fallbackPattern, method: method)
        })

        guard let rule = matchedRule else {
            return .none
        }
        guard isGlobalEnabled else { return .muted }
        return rule.isEnabled ? .active : .disabled
    }

    private nonisolated static func matches(
        _ rule: NetworkBreakpointRule,
        url: URL?,
        fallbackPattern: String,
        method: HTTPMethod?
    ) -> Bool {
        if let ruleMethod = rule.httpMethod, ruleMethod != method {
            return false
        }
        if rule.urlPattern == fallbackPattern {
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
}
