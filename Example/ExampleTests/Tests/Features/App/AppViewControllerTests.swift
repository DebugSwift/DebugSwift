import XCTest
@testable import DebugSwift

final class AppViewControllerTests: XCTestCase {
    @MainActor
    func testDeviceInfoOpensAsDedicatedGroupedScreen() {
        let appController = AppViewController()
        let navigationController = UINavigationController(rootViewController: appController)
        navigationController.loadViewIfNeeded()

        let appTableView = appController.view.subviews.compactMap { $0 as? UITableView }.first
        XCTAssertNotNil(appTableView)
        guard let appTableView else { return }

        XCTAssertEqual(appController.tableView(appTableView, numberOfRowsInSection: 0), 1)
        let entryCell = appController.tableView(
            appTableView,
            cellForRowAt: IndexPath(row: 0, section: 0)
        )
        XCTAssertEqual(entryCell.accessibilityIdentifier, "DebugSwift.app.deviceInfo")
        XCTAssertTrue(entryCell.accessibilityLabel?.contains("Device Info") == true)

        appController.tableView(appTableView, didSelectRowAt: IndexPath(row: 0, section: 0))

        guard let deviceInfoController = navigationController.topViewController as? DeviceInfoViewController else {
            XCTFail("Device Info should open in its own screen")
            return
        }
        deviceInfoController.loadViewIfNeeded()

        XCTAssertEqual(deviceInfoController.title, "Device Info")
        XCTAssertEqual(deviceInfoController.tableView.style, .insetGrouped)
        XCTAssertEqual(
            deviceInfoController.numberOfSections(in: deviceInfoController.tableView),
            UserInfo.sections.count
        )

        let deviceCell = deviceInfoController.tableView(
            deviceInfoController.tableView,
            cellForRowAt: IndexPath(row: 0, section: 1)
        ) as? DeviceInfoCell
        XCTAssertNotNil(deviceCell?.valueLabel.text)
        XCTAssertFalse(deviceCell?.valueLabel.text?.isEmpty ?? true)
    }
}
