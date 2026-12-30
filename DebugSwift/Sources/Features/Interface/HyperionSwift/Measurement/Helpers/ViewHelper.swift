//
//  ViewHelper.swift
//  HyperionSwift
//
//  Created by Matheus Gois on 01/01/25.
//

import UIKit

enum ViewHelper {
    private enum SelectionThreshold {
        /// Matches UIKit's hit-testing cutoff where alpha/opacity <= 0.01 is treated as invisible.
        static let minimumVisibleAlpha: CGFloat = 0.01
        /// Covers 1 physical pixel of rounding drift on @2x (0.5pt) and @3x (0.33pt) displays.
        static let subpixelTolerance: CGFloat = 0.5
        /// Filters zero-size placeholder layers while keeping 1px hairlines (e.g. @3x Divider at 0.33pt) selectable.
        static let minimumLayerDimension: CGFloat = 0.1
        /// Absorbs subpixel snapping and glyph/stroke overhang while skipping identical-size UIKit wrappers.
        static let enclosingTolerance: CGFloat = 1.0
    }

    /**
     * Retrieves a list of subviews that intersect a certain point.
     * @param view The view to find intersecting subviews in.
     * @param point The point at which an intersection of the views should be checked (in view's coordinate system).
     */
    @MainActor
    static func findSubviews(in view: UIView, intersectingPoint point: CGPoint) -> [UIView] {
        findTargets(in: view, intersectingPoint: point, includeNonViewLayers: false).compactMap { target in
            if case .view(let view) = target { return view }
            return nil
        }
    }

    /**
     * Retrieves selectable measurement targets (UIViews and rendered non-view CALayers such as
     * SwiftUI drawing/image/shape layers) intersecting a point, ordered front-to-back.
     */
    @MainActor
    static func findTargets(
        in view: UIView,
        intersectingPoint point: CGPoint,
        includeNonViewLayers: Bool = true,
        insidePassThroughSubtree: Bool = false
    ) -> [MeasurementTarget] {
        guard !view.isHidden, view.alpha > SelectionThreshold.minimumVisibleAlpha,
              !isDebugOverlay(view),
              !view.clipsToBounds || view.bounds.contains(point) else {
            return []
        }

        var targets: [MeasurementTarget] = []

        for subView in view.subviews.reversed() {
            guard !subView.isHidden, subView.alpha > SelectionThreshold.minimumVisibleAlpha,
                  !isDebugOverlay(subView) else { continue }

            let pointInSubView = view.convert(point, to: subView)
            // Full-screen floating navigation containers let touches pass through empty areas.
            // Propagate that state so transparent hosting children inside them do not mask views behind.
            let isPassThrough = subView.isUserInteractionEnabled && subView.hitTest(pointInSubView, with: nil) == nil

            targets.append(
                contentsOf: findTargets(
                    in: subView,
                    intersectingPoint: pointInSubView,
                    includeNonViewLayers: includeNonViewLayers,
                    insidePassThroughSubtree: insidePassThroughSubtree || isPassThrough
                )
            )

            guard subView.bounds.contains(pointInSubView),
                  !shouldIgnoreForSelection(subView),
                  !isPassThrough,
                  !insidePassThroughSubtree || hasVisibleRendering(subView) else { continue }
            targets.append(.view(subView))
        }

        if includeNonViewLayers {
            let hostSelectable = !shouldIgnoreForSelection(view) && (!insidePassThroughSubtree || hasVisibleRendering(view))
            for sublayer in (view.layer.sublayers ?? []).reversed() where sublayer.delegate as? UIView == nil {
                appendNonViewSublayers(
                    from: sublayer,
                    parentLayer: view.layer,
                    hostView: view,
                    skipFullBoundsLayer: hostSelectable,
                    pointInParent: point,
                    into: &targets
                )
            }
        }

        return targets
    }

    @MainActor
    private static func appendNonViewSublayers(
        from layer: CALayer,
        parentLayer: CALayer,
        hostView: UIView,
        skipFullBoundsLayer: Bool,
        pointInParent: CGPoint,
        into targets: inout [MeasurementTarget]
    ) {
        guard !layer.isHidden, layer.opacity > Float(SelectionThreshold.minimumVisibleAlpha) else { return }

        let className = NSStringFromClass(type(of: layer))
        guard className != "CABackdropLayer", className != "CAPortalLayer" else { return }

        let pointInLayer = parentLayer.convert(pointInParent, to: layer)
        guard !layer.masksToBounds || layer.bounds.contains(pointInLayer) else { return }

        for sublayer in (layer.sublayers ?? []).reversed() where sublayer.delegate as? UIView == nil {
            appendNonViewSublayers(
                from: sublayer,
                parentLayer: layer,
                hostView: hostView,
                skipFullBoundsLayer: skipFullBoundsLayer,
                pointInParent: pointInLayer,
                into: &targets
            )
        }

        guard layer.bounds.width > SelectionThreshold.minimumLayerDimension,
              layer.bounds.height > SelectionThreshold.minimumLayerDimension,
              layer.bounds.contains(pointInLayer),
              isVisibleLayer(layer) else {
            return
        }

        if skipFullBoundsLayer {
            let rectInHost = layer.convert(layer.bounds, to: hostView.layer)
            let isSameBounds = abs(rectInHost.minX - hostView.bounds.minX) <= SelectionThreshold.subpixelTolerance
                && abs(rectInHost.minY - hostView.bounds.minY) <= SelectionThreshold.subpixelTolerance
                && abs(rectInHost.width - hostView.bounds.width) <= SelectionThreshold.subpixelTolerance
                && abs(rectInHost.height - hostView.bounds.height) <= SelectionThreshold.subpixelTolerance
            if isSameBounds { return }
        }

        targets.append(.layer(layer, hostView: hostView))
    }

    /**
     * Resolves the nearest visual container behind `target` that strictly encloses it,
     * skipping identical-size wrappers.
     */
    @MainActor
    static func enclosingTarget(
        for target: MeasurementTarget,
        candidates: [MeasurementTarget],
        in coordinateView: UIView,
        attachedWindow: UIWindow?
    ) -> MeasurementTarget? {
        guard let selectedRect = target.rect(in: coordinateView, attachedWindow: attachedWindow) else {
            return target.fallbackParentTarget()
        }

        let startIndex = candidates.firstIndex(of: target).map { candidates.index(after: $0) } ?? candidates.startIndex
        if let enclosing = candidates[startIndex...].first(where: { candidate in
            candidate.rect(in: coordinateView, attachedWindow: attachedWindow)
                .map { isStrictlyEnclosing($0, around: selectedRect) } ?? false
        }) {
            return enclosing
        }

        guard let firstParent = target.fallbackParentTarget() else { return nil }
        let ancestorChain = sequence(first: firstParent) { $0.fallbackParentTarget() }
        return ancestorChain.first { parent in
            parent.rect(in: coordinateView, attachedWindow: attachedWindow)
                .map { isStrictlyEnclosing($0, around: selectedRect) } ?? false
        } ?? firstParent
    }

    private static func isStrictlyEnclosing(_ outer: CGRect, around inner: CGRect) -> Bool {
        let tolerance = SelectionThreshold.enclosingTolerance
        guard outer.insetBy(dx: -tolerance, dy: -tolerance).contains(inner) else { return false }
        let hasLargerDimension = abs(outer.width - inner.width) > tolerance
            || abs(outer.height - inner.height) > tolerance
        return hasLargerDimension && (outer.width * outer.height) > (inner.width * inner.height)
    }

    @MainActor
    private static func hasVisibleRendering(_ view: UIView) -> Bool {
        view is UILabel
            || view is UIImageView
            || view is UIControl
            || view is UITextView
            || view is UITextField
            || view is UIProgressView
            || view is UIActivityIndicatorView
            || view is UIVisualEffectView
            || isVisibleLayer(view.layer)
    }

    private static func isVisibleLayer(_ layer: CALayer) -> Bool {
        let minAlpha = SelectionThreshold.minimumVisibleAlpha
        if layer.contents != nil || layer is CATextLayer { return true }
        if (layer.backgroundColor?.alpha ?? 0) > minAlpha { return true }
        if layer.borderWidth > 0, (layer.borderColor?.alpha ?? 0) > minAlpha { return true }
        if let gradient = layer as? CAGradientLayer, gradient.colors?.isEmpty == false { return true }
        if let shape = layer as? CAShapeLayer, shape.path != nil {
            return (shape.fillColor?.alpha ?? 0) > minAlpha
                || (shape.lineWidth > 0 && (shape.strokeColor?.alpha ?? 0) > minAlpha)
        }
        return false
    }

    /**
     * Checks if the view surrounds the given point.
     * @param view The view to check.
     * @param point The point to check.
     * @param relativeTo The coordinate system to convert to.
     */
    @MainActor
    static func view(_ view: UIView, surroundsPoint point: CGPoint, relativeTo coordinateView: UIView) -> Bool {
        guard view.superview != nil else { return false }
        // Check the converted point in local bounds to handle rotation, scaling, and scrolling.
        return view.bounds.contains(view.convert(point, from: coordinateView))
    }

    /**
     * Returns a list of views that we do not want to show up as selectable views.
     */
    static func blacklistedViews() -> Set<String> {
        return ["_UINavigationControllerPaletteClippingView"]
    }

    /**
     * Excludes internal DebugSwift/Hyperion measurement views from being selected.
     */
    static func shouldIgnoreForSelection(_ view: UIView) -> Bool {
        let className = NSStringFromClass(type(of: view))

        if blacklistedViews().contains(className) {
            return true
        }

        return isDebugOverlay(view)
    }

    /// Exclude the entire debug overlay subtree. Children of excluded system containers remain selectable.
    private static func isDebugOverlay(_ view: UIView) -> Bool {
        let className = NSStringFromClass(type(of: view))
        return className.hasPrefix("DebugSwift.") || className.hasPrefix("HyperionSwift.")
    }
}
