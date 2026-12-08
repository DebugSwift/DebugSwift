//
//  UserInfoTests.swift
//  DebugSwift
//
//  Created by Matheus Gois on 15/12/2024.
//

import XCTest
@testable import DebugSwift

final class UserInfoTests: XCTestCase {

    func testGetAppVersionInfo() {
        // Given
        let expectedTitle = "App Version:"
        let expectedDetail = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String

        // When
        let info = UserInfo.getAppVersionInfo()

        // Then
        XCTAssertEqual(info?.title, expectedTitle)
        XCTAssertEqual(info?.detail, expectedDetail)
    }

    func testGetAppBuildInfo() {
        // Given
        let expectedTitle = "Build Version:"
        let expectedDetail = Bundle.main.infoDictionary?["CFBundleVersion"] as? String

        // When
        let info = UserInfo.getAppBuildInfo()

        // Then
        XCTAssertEqual(info?.title, expectedTitle)
        XCTAssertEqual(info?.detail, expectedDetail)
    }

    func testGetBundleName() {
        // Given
        let expectedTitle = "Bundle Name:"
        let expectedDetail = Bundle.main.infoDictionary?["CFBundleName"] as? String

        // When
        let info = UserInfo.getBundleName()

        // Then
        XCTAssertEqual(info?.title, expectedTitle)
        XCTAssertEqual(info?.detail, expectedDetail)
    }

    func testGetBundleId() {
        // Given
        let expectedTitle = "Bundle ID:"
        let expectedDetail = Bundle.main.bundleIdentifier

        // When
        let info = UserInfo.getBundleId()

        // Then
        XCTAssertEqual(info?.title, expectedTitle)
        XCTAssertEqual(info?.detail, expectedDetail)
    }

    @MainActor
    func testGetScreenResolution() {
        // Given
        let screen = UIScreen.main
        let bounds = screen.bounds
        let scale = screen.scale
        let expectedTitle = "Screen Resolution:"
        let width = Int((bounds.size.width * scale).rounded())
        let height = Int((bounds.size.height * scale).rounded())
        let expectedDetail = "\(width) × \(height) px"

        // When
        let info = UserInfo.getScreenResolution()

        // Then
        XCTAssertEqual(info.title, expectedTitle)
        XCTAssertEqual(info.detail, expectedDetail)
    }

    @MainActor
    func testGetDeviceModelInfo() {
        // Given
        let expectedTitle = "Device Model:"
        let expectedDetail = UIDevice.current.modelName

        // When
        let info = UserInfo.getDeviceModelInfo()

        // Then
        XCTAssertEqual(info.title, expectedTitle)
        XCTAssertEqual(info.detail, expectedDetail)
    }

    @MainActor
    func testGetIOSVersionInfo() {
        // Given
        let expectedTitle = "iOS Version:"
        let expectedDetail = UIDevice.current.systemVersion

        // When
        let info = UserInfo.getIOSVersionInfo()

        // Then
        XCTAssertEqual(info.title, expectedTitle)
        XCTAssertEqual(info.detail, expectedDetail)
    }

    func testGetReachability() {
        // Given
        let expectedTitle = "Connection Type:"
        let expectedDetail = ReachabilityManager.connection.description

        // When
        let info = UserInfo.getReachability()

        // Then
        XCTAssertEqual(info.title, expectedTitle)
        XCTAssertEqual(info.detail, expectedDetail)
    }

    @MainActor
    func testDeviceInfoIsGroupedAndEveryVisibleValueIsPresent() {
        let sections = UserInfo.sections
        let allInfos = sections.flatMap(\.infos)

        XCTAssertEqual(sections.map(\.title), ["App", "Device", "Environment", "Notifications"])
        XCTAssertTrue(allInfos.contains { $0.title == "Hardware Identifier:" })
        XCTAssertTrue(allInfos.contains { $0.title == "Maximum Refresh Rate:" })
        XCTAssertTrue(allInfos.contains { $0.title == "Thermal State:" })
        XCTAssertTrue(allInfos.allSatisfy { !$0.detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
    }
}
