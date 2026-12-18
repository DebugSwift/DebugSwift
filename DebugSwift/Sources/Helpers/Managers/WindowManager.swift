//
//  WindowManager.swift
//  DebugSwift
//
//  Created by Matheus Gois on 18/12/23.
//

import Foundation
import UIKit

@MainActor
enum WindowManager {
    nonisolated(unsafe) static var isSelectingWindow = false

    static var rootNavigation: UINavigationController? {
        window.rootViewController as? UINavigationController
    }

    static let window: CustomWindow = {
        let window: CustomWindow
        if let scene = UIApplication.keyWindow?.windowScene {
            window = CustomWindow(windowScene: scene)
        } else {
            window = CustomWindow(frame: UIScreen.main.bounds)
        }
        window.windowLevel = .alert + 1

        let navigation = OrientationForwardingNavigationController(rootViewController: UIViewController())
        navigation.interactivePopGestureRecognizer?.isEnabled = false
        navigation.setBackgroundColor(color: .clear)
        window.rootViewController = navigation
        window.isHidden = false
        return window
    }()

    static func presentDebugger() {
        guard !FloatViewManager.isShowingDebuggerView,
              let viewController = FloatViewManager.shared.floatViewController
        else { return }
        FloatViewManager.isShowingDebuggerView = true
        // Prevent clicks
        window.isUserInteractionEnabled = false
        // Remove keyboard, if opened.
        UIWindow.keyWindow?.endEditing(true)

        rootNavigation?.pushViewController(
            viewController,
            animated: true
        )
        window.isUserInteractionEnabled = true
    }

    static func removeDebugger() {
        FloatViewManager.isShowingDebuggerView = false
        removeNavigationBar()
        rootNavigation?.topViewController?.view.layer.mask = nil
        rootNavigation?.popViewController(animated: true)
    }

    static func showNavigationBar() {
        rootNavigation?.setBackgroundColor()
    }

    static func removeNavigationBar() {
        rootNavigation?.setBackgroundColor(color: .clear)
    }

    static func presentViewDebugger() {
        guard !FloatViewManager.isShowingDebuggerView else { return }
        FloatViewManager.isShowingDebuggerView = true

        let alertController = UIAlertController(
            title: "Select a Window",
            message: nil,
            preferredStyle: .actionSheet
        )

        alertController.popoverPresentationController?.sourceView = WindowManager.rootNavigation?.view

        if let popoverController = alertController.popoverPresentationController {
            popoverController.sourceView = FloatViewManager.shared.ballView
            popoverController.sourceRect = FloatViewManager.shared.ballView.bounds
        }

        let filteredWindows = UIWindowScene._windows.filter { window in
            String(describing: type(of: window)) != "UITextEffectsWindow"
                && window.windowLevel < UIWindow.Level.alert
        }

        guard filteredWindows.count > 1 else {
            InAppViewDebugger.presentForWindow(filteredWindows.first)
            return
        }

        // Add an action for each window
        for window in filteredWindows {
            let className = NSStringFromClass(type(of: window))
            let moduleName = Bundle(for: type(of: window)).bundleIdentifier ?? "Unknown Module"

            let actionTitle = "\(className) - \(moduleName)"
            let action = UIAlertAction(title: actionTitle, style: .default) { _ in
                // Handle the selected window here
                isSelectingWindow = false
                InAppViewDebugger.presentForWindow(window)
            }
            alertController.addAction(action)
        }

        // Add a cancel action
        let cancelAction = UIAlertAction(title: "Cancel", style: .cancel) { _ in
            isSelectingWindow = false
            removeViewDebugger()
        }
        alertController.addAction(cancelAction)

        // Present the UIAlertController
        isSelectingWindow = true
        rootNavigation?.present(alertController, animated: true)
    }

    static func removeViewDebugger() {
        FloatViewManager.isShowingDebuggerView = false
        rootNavigation?.dismiss(animated: true)
    }
}

final class CustomWindow: UIWindow {
    override func layoutSubviews() {
        super.layoutSubviews()

        for subview in subviews {
            if let ballView = subview as? FloatBallView {
                ballView.layer.position = FloatBallPositionHelper.restoreSavedPosition(in: self)
            } else if let bottomView = subview as? BottomFloatView {
                bottomView.frame = FloatBallPositionHelper.hiddenBottomFrame(in: self)
            }
        }
    }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        if WindowManager.isSelectingWindow { return true }

        if let performanceWidget = rootViewController?.view.subviews
            .compactMap({ $0 as? PerformanceWidgetView })
            .first(where: { !$0.isHidden && $0.alpha > 0.01 }),
           performanceWidget.point(inside: convert(point, to: performanceWidget), with: event) {
            return true
        }

        if let miniBar = NetworkBreakpointMiniBarView.activeBar,
           miniBar.superview === self,
           !miniBar.isHidden,
           miniBar.alpha > 0.01,
           miniBar.point(inside: convert(point, to: miniBar), with: event) {
            return true
        }

        let ballView = FloatViewManager.shared.ballView
        if
            (ballView.window === self && ballView.point(inside: convert(point, to: ballView), with: event)) ||
            FloatViewManager.isShowingDebuggerView {
            return true
        }

        // Interactions presented inside this window (e.g. alerts) must stay hit-testable,
        // otherwise taps pass through them to the window below.
        if WindowManager.rootNavigation?.presentedViewController != nil {
            return true
        }

        return false
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        if let performanceWidget = rootViewController?.view.subviews
            .compactMap({ $0 as? PerformanceWidgetView })
            .first(where: { !$0.isHidden && $0.alpha > 0.01 }) {
            let widgetPoint = convert(point, to: performanceWidget)
            if let target = performanceWidget.hitTest(widgetPoint, with: event) {
                return target
            }
        }

        return super.hitTest(point, with: event)
    }
}
