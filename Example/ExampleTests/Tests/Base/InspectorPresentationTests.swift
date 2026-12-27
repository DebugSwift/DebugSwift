import SwiftUI
import XCTest
@testable import Example

final class InspectorPresentationTests: XCTestCase {
    @MainActor
    func testInspectorUsesTheNavigationBarOfEachTab() throws {
        let host = UIHostingController(rootView: DebugViewControllerRepresentable(onDismiss: {}))
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = host
        window.isHidden = false
        defer { window.isHidden = true }
        host.view.layoutIfNeeded()

        let tabs = try XCTUnwrap(host.children.first as? UITabBarController)
        XCTAssertNil(tabs.navigationController)
        let controllers = try XCTUnwrap(tabs.viewControllers)
        XCTAssertFalse(controllers.isEmpty)
        for controller in controllers {
            let navigation = try XCTUnwrap(controller as? UINavigationController)
            let root = try XCTUnwrap(navigation.viewControllers.first)
            root.loadViewIfNeeded()
            let close = try XCTUnwrap(root.navigationItem.leftBarButtonItem)
            XCTAssertEqual(close.accessibilityLabel, "Close DebugSwift")
        }
    }
}
