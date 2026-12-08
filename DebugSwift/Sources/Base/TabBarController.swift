//
//  TabBarController.swift
//  LaunchTimeTracker
//
//  Created by Matheus Gois on 16/12/23.
//  Copyright © 2023 apple. All rights reserved.
//

import UIKit

class TabBarController: UITabBarController {
    private var wasParentNavigationBarHidden = false

    override func viewDidLoad() {
        super.viewDidLoad()
        configureTabBar()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if let navigationController {
            wasParentNavigationBarHidden = navigationController.isNavigationBarHidden
            navigationController.setNavigationBarHidden(true, animated: false)
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        navigationController?.setNavigationBarHidden(wasParentNavigationBarHidden, animated: false)
    }

    private func configureTabBar() {
        let customControllers = DebugSwift.App.shared.customControllers?() ?? []
        let controllers = DebugSwift.App.shared.defaultControllers + customControllers

        viewControllers = controllers.map { controller in
            let navigationController = UINavigationController(rootViewController: controller)
            controller.navigationItem.largeTitleDisplayMode = .never
            navigationController.navigationBar.prefersLargeTitles = false
            if let featureController = controller as? MainFeatureType {
                controller.tabBarItem.accessibilityLabel = controller.title
                    ?? featureController.controllerType.rawValue.capitalized
                controller.tabBarItem.accessibilityIdentifier =
                    "DebugSwift.tab.\(featureController.controllerType.rawValue)"
            }

            let closeButton = UIBarButtonItem(
                image: .named("arrow.down.right.and.arrow.up.left", default: "Close"),
                style: .plain,
                target: self,
                action: #selector(closeButtonTapped)
            )
            closeButton.tintColor = DebugSwiftTheme.Colors.primaryText
            closeButton.accessibilityLabel = "Close DebugSwift"
            closeButton.accessibilityHint = "Closes the DebugSwift inspector"
            controller.navigationItem.leftBarButtonItem = closeButton
            return navigationController
        }

        overrideUserInterfaceStyle = .dark
        DebugSwiftTheme.apply(to: tabBar)
    }

    @objc private func closeButtonTapped() {
        WindowManager.removeDebugger()
    }
}
