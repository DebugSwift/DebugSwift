//
//  NetworkBreakpointListState.swift
//  DebugSwift
//
//  Created by Adjie Satryo Pamungkas on 18/12/26.
//

import UIKit

enum BreakpointPhase: String {
    case request = "REQ"
    case response = "RES"

    var tintColor: UIColor {
        switch self {
        case .request: return DebugSwiftTheme.Colors.warning
        case .response: return DebugSwiftTheme.Colors.cyan
        }
    }
}

enum BreakpointRibbonState {
    case none
    case active
    case disabled
    case muted

    func iconImage(size: CGSize = CGSize(width: 22, height: 13)) -> UIImage {
        UIGraphicsImageRenderer(size: size).image { _ in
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
    }
}

@MainActor
final class NetworkBreakpointListState {
    static let shared = NetworkBreakpointListState()

    var isGlobalEnabled = false
    var quickBreakpointKeys: Set<String> = []

    private init() {}
}
