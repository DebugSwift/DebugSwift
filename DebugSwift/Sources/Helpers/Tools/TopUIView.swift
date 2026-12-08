//
//  TopUIView.swift
//  DebugSwift
//
//  Created by Matheus Gois on 16/12/23.
//  Copyright © 2023 apple. All rights reserved.
//

import UIKit

class TopLevelViewWrapper: UIView {
    private var visibilityTransition = 0

    func toggle(with newValue: Bool) {
        visibilityTransition += 1
        let activeTransition = visibilityTransition

        if newValue {
            isHidden = false
            showWidgetWindow()
        }

        UIView.animate(
            withDuration: 0.35,
            delay: 0,
            options: [.beginFromCurrentState, .curveEaseInOut],
            animations: {
                self.alpha = newValue ? 1.0 : 0.0
            }
        ) { _ in
            guard self.visibilityTransition == activeTransition else { return }
            self.isHidden = !newValue
            if !newValue {
                self.removeWidgetWindow()
            }
        }
    }

    func showWidgetWindow() {
        WindowManager.window.rootViewController?.view.addSubview(self)
        alpha = .zero
        UIView.animate(withDuration: 0.35) { self.alpha = 1.0 }
    }

    func removeWidgetWindow() {
        removeFromSuperview()
    }
}
