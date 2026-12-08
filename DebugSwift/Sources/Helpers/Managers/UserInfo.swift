//
//  UserInfo.swift
//  DebugSwift
//
//  Created by Matheus Gois on 19/12/23.
//

import UIKit

public enum UserInfo {
    public struct Info {
        public let title: String
        public let detail: String

        public init(title: String, detail: String) {
            self.title = title
            self.detail = detail
        }
    }

    public struct Group {
        public let title: String
        public let infos: [Info]

        public init(title: String, infos: [Info]) {
            self.title = title
            self.infos = infos
        }
    }

    @MainActor
    static var sections: [Group] {
        let groups = [
            Group(
                title: "App",
                infos: [
                    getAppVersionInfo(),
                    getAppBuildInfo(),
                    getBundleName(),
                    getAppDisplayName(),
                    getBundleId(),
                    getMeasureAppStartUpTime()
                ].compactMap { $0 }
            ),
            Group(
                title: "Device",
                infos: [
                    getDeviceNameInfo(),
                    getDeviceModelInfo(),
                    getHardwareIdentifierInfo(),
                    getDeviceFamilyInfo(),
                    getIOSVersionInfo(),
                    getOSBuildInfo(),
                    getVendorIdentifierInfo(),
                    getScreenSizeInfo(),
                    getScreenResolution(),
                    getDisplayScaleInfo(),
                    getRefreshRateInfo(),
                    getSafeAreaInfo(),
                    getOrientationInfo()
                ].compactMap { $0 }
            ),
            Group(
                title: "Environment",
                infos: [
                    getRuntimeEnvironmentInfo(),
                    getReachability(),
                    getPhysicalMemoryInfo(),
                    getProcessorCountInfo(),
                    getAvailableStorageInfo(),
                    getSystemUptimeInfo(),
                    getLowPowerModeInfo(),
                    getThermalStateInfo(),
                    getLocaleInfo(),
                    getTimeZoneInfo()
                ].compactMap { $0 }
            ),
            Group(
                title: "Notifications",
                infos: [
                    getAPNSTokenInfo(),
                    getAPNSEnvironmentInfo(),
                    getNotificationRegistrationInfo()
                ].compactMap { $0 }
            )
        ]

        return groups.filter { !$0.infos.isEmpty }
    }

    @MainActor
    static var infos: [Info] {
        sections.flatMap(\.infos)
    }

    static func getAppVersionInfo() -> Info? {
        guard let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String else {
            return nil
        }

        return Info(title: "App Version:", detail: version)
    }

    static func getAppBuildInfo() -> Info? {
        guard let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String else {
            return nil
        }

        return Info(title: "Build Version:", detail: build)
    }

    static func getBundleName() -> Info? {
        guard let bundleName = Bundle.main.infoDictionary?["CFBundleName"] as? String else {
            return nil
        }

        return Info(title: "Bundle Name:", detail: bundleName)
    }

    static func getAppDisplayName() -> Info? {
        let displayName = Bundle.main.infoDictionary?["CFBundleDisplayName"] as? String
            ?? Bundle.main.infoDictionary?["CFBundleName"] as? String
        guard let displayName, !displayName.isEmpty else { return nil }

        return Info(title: "Display Name:", detail: displayName)
    }

    static func getBundleId() -> Info? {
        guard let bundleID = Bundle.main.bundleIdentifier else { return nil }
        return Info(title: "Bundle ID:", detail: bundleID)
    }

    @MainActor
    static func getDeviceNameInfo() -> Info {
        Info(title: "Device Name:", detail: UIDevice.current.name)
    }

    @MainActor
    static func getDeviceModelInfo() -> Info {
        Info(title: "Device Model:", detail: UIDevice.current.modelName)
    }

    @MainActor
    static func getHardwareIdentifierInfo() -> Info {
        let simulatorIdentifier = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"]
        let identifier = simulatorIdentifier ?? UIDevice.current.hardwareIdentifier
        return Info(title: "Hardware Identifier:", detail: identifier)
    }

    @MainActor
    static func getDeviceFamilyInfo() -> Info {
        Info(title: "Device Family:", detail: UIDevice.current.model)
    }

    @MainActor
    static func getIOSVersionInfo() -> Info {
        Info(title: "iOS Version:", detail: UIDevice.current.systemVersion)
    }

    @MainActor
    static func getOSBuildInfo() -> Info {
        Info(title: "OS Build:", detail: ProcessInfo.processInfo.operatingSystemVersionString)
    }

    @MainActor
    static func getVendorIdentifierInfo() -> Info? {
        guard let identifier = UIDevice.current.identifierForVendor?.uuidString else { return nil }
        return Info(title: "Vendor Identifier (IDFV):", detail: identifier)
    }

    @MainActor
    static func getScreenSizeInfo() -> Info {
        let bounds = currentScreen.bounds
        return Info(
            title: "Screen Size:",
            detail: "\(Int(bounds.width)) × \(Int(bounds.height)) pt"
        )
    }

    @MainActor
    static func getScreenResolution() -> Info {
        let screen = currentScreen
        let width = Int((screen.bounds.width * screen.scale).rounded())
        let height = Int((screen.bounds.height * screen.scale).rounded())
        return Info(title: "Screen Resolution:", detail: "\(width) × \(height) px")
    }

    @MainActor
    static func getDisplayScaleInfo() -> Info {
        let scale = currentScreen.scale
        let value = scale.rounded() == scale ? "\(Int(scale))×" : String(format: "%.2f×", scale)
        return Info(title: "Display Scale:", detail: value)
    }

    @MainActor
    static func getRefreshRateInfo() -> Info {
        Info(title: "Maximum Refresh Rate:", detail: "\(currentScreen.maximumFramesPerSecond) Hz")
    }

    @MainActor
    static func getSafeAreaInfo() -> Info? {
        guard let window = activeWindow else { return nil }
        let insets = window.safeAreaInsets
        return Info(
            title: "Safe Area Insets:",
            detail: "Top \(Int(insets.top)) · Bottom \(Int(insets.bottom)) · "
                + "Left \(Int(insets.left)) · Right \(Int(insets.right)) pt"
        )
    }

    @MainActor
    static func getOrientationInfo() -> Info? {
        guard let scene = activeWindowScene else { return nil }
        let orientation: String
        switch scene.interfaceOrientation {
        case .portrait: orientation = "Portrait"
        case .portraitUpsideDown: orientation = "Portrait Upside Down"
        case .landscapeLeft: orientation = "Landscape Left"
        case .landscapeRight: orientation = "Landscape Right"
        case .unknown: orientation = "Unknown"
        @unknown default: orientation = "Unknown"
        }
        return Info(title: "Interface Orientation:", detail: orientation)
    }

    @MainActor
    static func getAPNSTokenInfo() -> Info {
        APNSTokenManager.shared.getTokenInfo()
    }

    @MainActor
    static func getAPNSEnvironmentInfo() -> Info {
        let environment: String
        switch APNSTokenManager.shared.apnsEnvironment {
        case .development: environment = "Development"
        case .production: environment = "Production"
        case .unknown: environment = "Unknown"
        }
        return Info(title: "APNs Environment:", detail: environment)
    }

    @MainActor
    static func getNotificationRegistrationInfo() -> Info {
        let tokenManager = APNSTokenManager.shared
        let status: String
        switch tokenManager.registrationState {
        case .notRequested: status = "Not requested"
        case .pending: status = "Registration pending"
        case .registered: status = "Registered"
        case .failed: status = "Failed: \(tokenManager.registrationError ?? "Unknown error")"
        case .denied: status = "Permission denied"
        }
        return Info(title: "Push Notifications:", detail: status)
    }

    static func getMeasureAppStartUpTime() -> Info? {
        guard let launchStartTime = LaunchTimeTracker.shared.launchStartTime else { return nil }
        return Info(
            title: "Initialization Time:",
            detail: String(format: "%.4f s", launchStartTime)
        )
    }

    static func getReachability() -> Info {
        Info(title: "Connection Type:", detail: ReachabilityManager.connection.description)
    }

    @MainActor
    static func getRuntimeEnvironmentInfo() -> Info {
        #if targetEnvironment(simulator)
        let environment = "iOS Simulator"
        #else
        let environment = "Physical Device"
        #endif
        return Info(title: "Runtime Environment:", detail: environment)
    }

    static func getPhysicalMemoryInfo() -> Info {
        let memory = ByteCountFormatter.string(
            fromByteCount: Int64(ProcessInfo.processInfo.physicalMemory),
            countStyle: .memory
        )
        return Info(title: "Physical Memory:", detail: memory)
    }

    static func getProcessorCountInfo() -> Info {
        Info(title: "Active CPU Cores:", detail: "\(ProcessInfo.processInfo.activeProcessorCount)")
    }

    static func getAvailableStorageInfo() -> Info? {
        guard
            let attributes = try? FileManager.default.attributesOfFileSystem(forPath: NSHomeDirectory()),
            let freeBytes = attributes[.systemFreeSize] as? NSNumber
        else {
            return nil
        }

        let storage = ByteCountFormatter.string(fromByteCount: freeBytes.int64Value, countStyle: .file)
        return Info(title: "Available Storage:", detail: storage)
    }

    static func getSystemUptimeInfo() -> Info {
        let hours = ProcessInfo.processInfo.systemUptime / 3_600
        return Info(title: "System Uptime:", detail: String(format: "%.1f hours", hours))
    }

    static func getLowPowerModeInfo() -> Info {
        Info(
            title: "Low Power Mode:",
            detail: ProcessInfo.processInfo.isLowPowerModeEnabled ? "On" : "Off"
        )
    }

    static func getThermalStateInfo() -> Info {
        let state: String
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: state = "Nominal"
        case .fair: state = "Fair"
        case .serious: state = "Serious"
        case .critical: state = "Critical"
        @unknown default: state = "Unknown"
        }
        return Info(title: "Thermal State:", detail: state)
    }

    static func getLocaleInfo() -> Info {
        Info(title: "Locale:", detail: Locale.current.identifier)
    }

    static func getTimeZoneInfo() -> Info {
        Info(title: "Time Zone:", detail: TimeZone.current.identifier)
    }

    @MainActor
    private static var activeWindowScene: UIWindowScene? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first(where: { $0.activationState == .foregroundActive })
    }

    @MainActor
    private static var activeWindow: UIWindow? {
        activeWindowScene?.windows.first(where: \.isKeyWindow)
    }

    @MainActor
    private static var currentScreen: UIScreen {
        activeWindowScene?.screen ?? UIScreen.main
    }
}
