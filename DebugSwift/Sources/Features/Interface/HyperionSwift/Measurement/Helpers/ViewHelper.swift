//
//  ViewHelper.swift
//  HyperionSwift
//
//  Created by Matheus Gois on 01/01/25.
//

import UIKit

enum ViewHelper {
    /**
     * Retrieves a list of subviews that intersect a certain point.
     * @param view The view to find intersecting subviews in.
     * @param point The point at which an intersection of the views should be checked (in view's coordinate system).
     */
    @MainActor
    static func findSubviews(in view: UIView, intersectingPoint point: CGPoint) -> [UIView] {
        // Skip hidden view hierarchies, debug overlays, and points clipped by an ancestor.
        guard !view.isHidden, view.alpha > 0.01,
              !isDebugOverlay(view),
              !view.clipsToBounds || view.bounds.contains(point) else {
            return []
        }

        var potentialSelectionViews: [UIView] = []

        for subView in view.subviews.reversed() {
            guard !subView.isHidden, subView.alpha > 0.01,
                  !isDebugOverlay(subView) else { continue }

            let pointInSubView = view.convert(point, to: subView)
            // Keep noninteractive labels, images, and unclipped subviews outside their parent's bounds selectable.
            potentialSelectionViews.append(contentsOf: findSubviews(in: subView, intersectingPoint: pointInSubView))

            guard subView.bounds.contains(pointInSubView), !shouldIgnoreForSelection(subView) else { continue }
            // Full-screen floating navigation containers can let touches pass through empty areas.
            // Skip the container at those points so views behind it and its visible children remain selectable.
            guard !subView.isUserInteractionEnabled || subView.hitTest(pointInSubView, with: nil) != nil else { continue }
            potentialSelectionViews.append(subView)
        }

        return potentialSelectionViews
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
