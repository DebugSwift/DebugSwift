//
//  FeatureBaseTests.swift
//  DebugSwift
//
//  Created by Matheus Gois on 27/12/2024.
//

import XCTest
@testable import DebugSwift

class FeatureBaseTests: XCTestCase {

    func testDebugSwiftFeature_allCases() {
        // Given
        let expectedCases: [DebugSwiftFeature] = [.network, .performance, .interface, .resources, .app]

        // When
        let allCases = DebugSwiftFeature.allCases

        // Then
        XCTAssertEqual(allCases, expectedCases, "DebugSwiftFeature.allCases should return all defined cases")
    }

    func testDebugSwiftSwizzleFeature_allCases() {
        // Given
        let expectedCases: [DebugSwiftSwizzleFeature] = [.network, .webSocket, .wkWebView, .location, .views, .crashManager, .leaksDetector, .console, .pushNotifications, .swiftUIRender, .orientationForwarding, .superCallDetector]

        // When
        let allCases = DebugSwiftSwizzleFeature.allCases

        // Then
        XCTAssertEqual(allCases, expectedCases, "DebugSwiftSwizzleFeature.allCases should return all defined cases")
    }

    func testDebugSwiftBetaFeature_allCases() {
        // Given
        let expectedCases: [DebugSwiftBetaFeature] = [
            .swiftUIRenderTracking,
            .networkSessionPersistence,
            .agentDebugLog,
            .networkBreakpoints
        ]

        // When
        let allCases = DebugSwiftBetaFeature.allCases

        // Then
        XCTAssertEqual(allCases, expectedCases, "DebugSwiftBetaFeature.allCases should return all defined cases")
    }

}
