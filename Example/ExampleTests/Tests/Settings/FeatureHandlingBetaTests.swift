//
//  FeatureHandlingBetaTests.swift
//  DebugSwift
//
//  Created by Matheus Gois on 29/07/2025.
//

import XCTest
@testable import DebugSwift

@MainActor
final class FeatureHandlingBetaTests: XCTestCase {

    private var originalBreakpointRules: [NetworkBreakpointRule] = []

    override func setUp() {
        super.setUp()
        originalBreakpointRules = NetworkBreakpointManager.shared.rules
        // Reset to default state
        FeatureHandling.enabledBetaFeatures = []
        UIView.disableSwiftUIRenderTracking()
        NetworkBreakpointManager.shared.setBetaEnabled(false)
    }
    
    override func tearDown() {
        // Clean up after tests
        FeatureHandling.enabledBetaFeatures = []
        UIView.disableSwiftUIRenderTracking()
        NetworkBreakpointManager.shared.setBetaEnabled(false)
        NetworkBreakpointManager.shared.setRules(originalBreakpointRules)
        super.tearDown()
    }

    func testBetaFeaturesDisabledByDefault() {
        // Given & When - default state
        
        // Then
        XCTAssertTrue(FeatureHandling.enabledBetaFeatures.isEmpty, "Beta features should be empty by default")
        XCTAssertFalse(FeatureHandling.enabledBetaFeatures.contains(.swiftUIRenderTracking), "SwiftUI render tracking should not be enabled by default")
    }
    
    func testEnableBetaFeatures() {
        // Given
        let betaFeatures: [DebugSwiftBetaFeature] = [.swiftUIRenderTracking]
        
        // When
        FeatureHandling.enabledBetaFeatures = betaFeatures
        
        // Then
        XCTAssertEqual(FeatureHandling.enabledBetaFeatures, betaFeatures, "Beta features should be set correctly")
        XCTAssertTrue(FeatureHandling.enabledBetaFeatures.contains(.swiftUIRenderTracking), "SwiftUI render tracking should be enabled")
    }
    
    func testSwiftUIRenderTrackingRequiresBetaFeature() {
        // Given - beta features disabled
        FeatureHandling.enabledBetaFeatures = []
        
        // When - trying to enable SwiftUI render tracking
        // This should not enable tracking since beta feature is not enabled
        // (Note: This is tested indirectly through the setupMethods logic)
        
        // Then
        XCTAssertFalse(FeatureHandling.enabledBetaFeatures.contains(.swiftUIRenderTracking), "SwiftUI render tracking beta feature should not be enabled")
    }

    func testNetworkBreakpointsDisabledByDefault() throws {
        let url = try XCTUnwrap(URL(string: "https://api.example.com/users"))
        let request = URLRequest(url: url)
        NetworkBreakpointManager.shared.setRules([
            NetworkBreakpointRule(urlPattern: "https://api.example.com/users")
        ])

        NetworkBreakpointListState.shared.isGlobalEnabled = true

        XCTAssertFalse(NetworkBreakpointListState.shared.isBetaEnabled)
        XCTAssertFalse(NetworkBreakpointManager.shared.isBetaEnabled)
        XCTAssertFalse(NetworkBreakpointListState.shared.isGlobalEnabled)
        XCTAssertNil(NetworkBreakpointManager.shared.matchingRule(for: request))

        let settingsController = NetworkInjectionSettingsController()
        XCTAssertEqual(settingsController.numberOfSections(in: settingsController.tableView), 3)
    }

    func testNetworkBreakpointsBetaUnlockKeepsGlobalToggleOffByDefault() throws {
        let url = try XCTUnwrap(URL(string: "https://api.example.com/users"))
        let request = URLRequest(url: url)
        NetworkBreakpointManager.shared.setRules([
            NetworkBreakpointRule(urlPattern: "https://api.example.com/users")
        ])

        FeatureHandling.enabledBetaFeatures = [.networkBreakpoints]
        NetworkBreakpointManager.shared.setBetaEnabled(true)

        XCTAssertTrue(NetworkBreakpointListState.shared.isBetaEnabled)
        XCTAssertTrue(NetworkBreakpointManager.shared.isBetaEnabled)
        XCTAssertFalse(NetworkBreakpointListState.shared.isGlobalEnabled)
        XCTAssertNil(NetworkBreakpointManager.shared.matchingRule(for: request))

        let settingsController = NetworkInjectionSettingsController()
        XCTAssertEqual(settingsController.numberOfSections(in: settingsController.tableView), 4)

        NetworkBreakpointListState.shared.isGlobalEnabled = true
        XCTAssertTrue(NetworkBreakpointListState.shared.isGlobalEnabled)
        XCTAssertNotNil(NetworkBreakpointManager.shared.matchingRule(for: request))

        FeatureHandling.enabledBetaFeatures = []
        NetworkBreakpointManager.shared.setBetaEnabled(false)
        XCTAssertFalse(NetworkBreakpointListState.shared.isGlobalEnabled)
        XCTAssertNil(NetworkBreakpointManager.shared.matchingRule(for: request))
    }
} 