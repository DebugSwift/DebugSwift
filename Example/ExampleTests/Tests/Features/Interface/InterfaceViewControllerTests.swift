@testable import DebugSwift
import XCTest

final class InterfaceViewControllerTests: XCTestCase {
    @MainActor
    func testSettingsAreGroupedAndAccessible() {
        let controller = InterfaceViewController()
        controller.loadViewIfNeeded()

        guard let tableView = controller.view.subviews.compactMap({ $0 as? UITableView }).first else {
            XCTFail("Interface settings table should be visible")
            return
        }

        XCTAssertEqual(tableView.style, .plain)
        XCTAssertEqual(controller.numberOfSections(in: tableView), 3)
        XCTAssertEqual(
            (0..<3).compactMap { controller.tableView(tableView, titleForHeaderInSection: $0) },
            ["Visual Feedback", "Appearance", "Inspection Tools"]
        )

        let firstFeatureCell = controller.tableView(
            tableView,
            cellForRowAt: IndexPath(row: 0, section: 0)
        )
        guard let switchCell = firstFeatureCell as? InterfaceFeatureCell else {
            XCTFail("The first visual feedback row should be a switch")
            return
        }

        XCTAssertTrue(switchCell.hasToggle)
        XCTAssertFalse(switchCell.titleLabel.text?.isEmpty ?? true)
        XCTAssertFalse(switchCell.valueSwitch.accessibilityHint?.isEmpty ?? true)

        let gridIndex = controller.tableView(tableView, numberOfRowsInSection: 0) - 1
        let gridCell = controller.tableView(
            tableView,
            cellForRowAt: IndexPath(row: gridIndex, section: 0)
        )
        guard let gridCell = gridCell as? InterfaceFeatureCell else {
            XCTFail("Grid should be displayed as a feature card")
            return
        }
        XCTAssertFalse(gridCell.hasToggle)
        XCTAssertEqual(gridCell.titleLabel.text, "Grid overlay")
        XCTAssertEqual(gridCell.subtitleLabel.text, "Tune grid size, opacity and color.")
        XCTAssertEqual(gridCell.accessibilityHint, "Opens grid overlay.")
    }

    @MainActor
    func testSelectionIsClearedWhenInterfaceTabReappears() {
        let controller = InterfaceViewController()
        controller.loadViewIfNeeded()

        guard let tableView = controller.view.subviews.compactMap({ $0 as? UITableView }).first else {
            XCTFail("Interface settings table should be visible")
            return
        }

        let gridIndex = IndexPath(
            row: controller.tableView(tableView, numberOfRowsInSection: 0) - 1,
            section: 0
        )
        tableView.selectRow(at: gridIndex, animated: false, scrollPosition: .none)
        XCTAssertEqual(tableView.indexPathForSelectedRow, gridIndex)

        controller.viewWillAppear(false)

        XCTAssertNil(tableView.indexPathForSelectedRow)
    }

    @MainActor
    func testScreenshotStudioIsAvailableAndOpensFromInspectionTools() {
        let controller = InterfaceViewController()
        let navigationController = UINavigationController(rootViewController: controller)
        controller.loadViewIfNeeded()

        guard let tableView = controller.view.subviews.compactMap({ $0 as? UITableView }).first else {
            XCTFail("Interface settings table should be visible")
            return
        }

        let section = 2
        let row = controller.tableView(tableView, numberOfRowsInSection: section) - 1
        let indexPath = IndexPath(row: row, section: section)
        let cell = controller.tableView(tableView, cellForRowAt: indexPath)

        XCTAssertEqual((cell as? InterfaceFeatureCell)?.titleLabel.text, "Screenshot Studio")
        XCTAssertEqual(
            (cell as? InterfaceFeatureCell)?.subtitleLabel.text,
            "Style app captures and export polished screenshots."
        )

        controller.tableView(tableView, didSelectRowAt: indexPath)

        XCTAssertTrue(navigationController.topViewController is ScreenshotStudioController)
    }
}
