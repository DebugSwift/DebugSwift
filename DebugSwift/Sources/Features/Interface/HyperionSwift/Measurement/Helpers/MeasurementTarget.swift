//
//  MeasurementTarget.swift
//  HyperionSwift
//

import UIKit

@MainActor
enum MeasurementTarget: Equatable {
    case view(UIView)
    case layer(CALayer, hostView: UIView)

    nonisolated static func == (lhs: MeasurementTarget, rhs: MeasurementTarget) -> Bool {
        switch (lhs, rhs) {
        case (.view(let lhsView), .view(let rhsView)):
            return lhsView === rhsView
        case (.layer(let lhsLayer, _), .layer(let rhsLayer, _)):
            return lhsLayer === rhsLayer
        default:
            return false
        }
    }

    func rect(in targetView: UIView, attachedWindow: UIWindow?) -> CGRect? {
        switch self {
        case .view(let view):
            guard view === targetView || view.superview != nil || view is UIWindow else { return nil }
            return view.convert(view.bounds, to: targetView)
        case .layer(let layer, let hostView):
            guard layer.superlayer != nil else { return nil }
            if let window = attachedWindow ?? hostView.window {
                let rectInWindow = layer.convert(layer.bounds, to: window.layer)
                return window.convert(rectInWindow, to: targetView)
            }
            let rectInHost = layer.convert(layer.bounds, to: hostView.layer)
            return hostView.convert(rectInHost, to: targetView)
        }
    }

    func fallbackParentTarget() -> MeasurementTarget? {
        switch self {
        case .view(let view):
            return view.superview.map(MeasurementTarget.view)
        case .layer(let layer, let hostView):
            if let superlayer = layer.superlayer, superlayer !== hostView.layer {
                return .layer(superlayer, hostView: hostView)
            }
            return .view(hostView)
        }
    }
}
