//
//  TabBarControllerTests.swift
//  DebugSwiftTests
//
//  Created by Matheus Gois on 27/12/2024.
//

@testable import DebugSwift
import XCTest

class TabBarControllerTests: XCTestCase {
    private var tabBarController: TabBarController!
    private var window: UIWindow!

    override func setUpWithError() throws {
        // Initialize the TabBarController before each test
        tabBarController = TabBarController()

        // Create a window for the TabBarController to load in
        window = UIWindow()
        window.rootViewController = tabBarController
        window.makeKeyAndVisible()
    }

    override func tearDownWithError() throws {
        // Clean up after each test
        tabBarController = nil
        window = nil
    }

    @MainActor
    func testTabBarConfiguration() {
        // Test that the TabBar is properly configured.
        XCTAssertNotNil(tabBarController.tabBar)
        XCTAssertEqual(tabBarController.tabBar.tintColor, DebugSwiftTheme.Colors.primaryText)
        XCTAssertEqual(tabBarController.tabBar.unselectedItemTintColor, DebugSwiftTheme.Colors.secondaryText)
        let shadowColor = tabBarController.tabBar.standardAppearance.shadowColor
        XCTAssertTrue(shadowColor == nil || shadowColor?.cgColor.alpha == 0)
    }

    @MainActor
    func testTabBarRespondsToOneHundredSelectionChanges() {
        let tabCount = tabBarController.viewControllers?.count ?? 0
        guard tabCount > 0 else {
            XCTFail("The tab bar should contain at least one feature")
            return
        }

        for interaction in 0..<100 {
            let selectedIndex = interaction % tabCount
            tabBarController.selectedIndex = selectedIndex
            XCTAssertEqual(tabBarController.selectedIndex, selectedIndex)
        }
    }

    @MainActor
    func testViewControllersAreSet() {
        // Test that the view controllers are set correctly
        let customControllers = DebugSwift.App.shared.customControllers?() ?? []
        let controllers = DebugSwift.App.shared.defaultControllers + customControllers

        XCTAssertEqual(tabBarController.viewControllers?.count, controllers.count)

        // Check that each view controller is wrapped in a UINavigationController
        tabBarController.viewControllers?.forEach { navController in
            XCTAssertTrue(navController is UINavigationController)
        }
    }

    @MainActor
    func testNavigationItemConfigured() {
        let rootControllers = tabBarController.viewControllers?.compactMap {
            ($0 as? UINavigationController)?.viewControllers.first
        }

        XCTAssertEqual(rootControllers?.count, tabBarController.viewControllers?.count)
        XCTAssertTrue(rootControllers?.allSatisfy { controller in
            controller.navigationItem.leftBarButtonItem?.accessibilityLabel == "Close DebugSwift"
        } == true)
        XCTAssertTrue(rootControllers?.allSatisfy { controller in
            controller.tabBarItem.accessibilityIdentifier?.hasPrefix("DebugSwift.tab.") == true
        } == true)
        XCTAssertTrue(rootControllers?.allSatisfy { controller in
            controller.navigationItem.largeTitleDisplayMode == .never
        } == true)
        XCTAssertTrue(tabBarController.viewControllers?.allSatisfy { controller in
            (controller as? UINavigationController)?.navigationBar.prefersLargeTitles == false
        } == true)
    }

    @MainActor
    func testPrimaryListsUseFullWidthTableStyle() {
        let controllers: [UIViewController] = [
            AppViewController(),
            InterfaceViewController(),
            ResourcesViewController(),
            PerformanceViewController()
        ]

        for controller in controllers {
            controller.loadViewIfNeeded()
            let tableView = (controller as? UITableViewController)?.tableView
                ?? controller.view.subviews.compactMap { $0 as? UITableView }.first
            XCTAssertEqual(tableView?.style, .plain, controller.title ?? "Primary tab")
        }
    }

}
