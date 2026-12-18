//
//  FeatureBase.swift
//  DebugSwift
//
//  Created by Matheus Gois on 11/06/24.
//

import UIKit

@MainActor
public protocol MainFeatureType {
    var controllerType: DebugSwiftFeature { get }
}

public enum DebugSwiftFeature: String, CaseIterable {
    case network
    case performance
    case interface
    case resources
    case app
}

public enum DebugSwiftSwizzleFeature: String, CaseIterable {
    case network
    case webSocket
    case wkWebView
    case location
    case views
    case crashManager
    case leaksDetector
    case console
    case pushNotifications
    case swiftUIRender
    case orientationForwarding
    case superCallDetector
}

@MainActor
public enum DebugSwiftBetaFeature: String, CaseIterable {
    case swiftUIRenderTracking
    case networkSessionPersistence
    /// Aggregates network logs, crashes, console output, and debug events
    /// into a single NDJSON file (`Documents/agent-debug.ndjson`) that an
    /// AI agent can pull from the simulator/device. See
    /// https://github.com/DebugSwift/skills/blob/main/skills/swift-agent-debug-log/SKILL.md
    case agentDebugLog
    /// Pauses matching HTTP requests and responses for live inspection and editing.
    case networkBreakpoints
}

@available(*, deprecated, renamed: "DebugSwiftFeature", message: "Use now DebugSwiftFeature")
public typealias DebugSwiftFeatures = DebugSwiftFeature
