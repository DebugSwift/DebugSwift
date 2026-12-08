//
//  Performance.Controller.swift
//  DebugSwift
//
//  Created by Matheus Gois on 14/12/23.
//  Copyright © 2023 Apple. All rights reserved.
//

import UIKit

final class PerformanceViewController: BaseTableController, PerformanceToolkitDelegate, MainFeatureType {
    var controllerType: DebugSwiftFeature { .performance }

    lazy var performanceToolkit = PerformanceToolkit(widgetDelegate: self)
    private let memoryWarningSimulator = PerformanceMemoryWarning()
    private let ioMonitor = DiskIOMonitor.shared
    private let diskAnalyzer = DiskAnalyzer()
    private let batteryMonitor = BatteryMonitor.shared
    private var isOpenFilesExpanded = false

    private var isDiskMonitoringEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: "debugswift.disk.monitoringEnabled") }
        set {
            UserDefaults.standard.set(newValue, forKey: "debugswift.disk.monitoringEnabled")
            if newValue { ioMonitor.start() } else { ioMonitor.stop() }
            if !newValue { isOpenFilesExpanded = false }
            tableView.reloadData()
        }
    }

    private var isBatteryMonitoringEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: "debugswift.battery.monitoringEnabled") }
        set {
            UserDefaults.standard.set(newValue, forKey: "debugswift.battery.monitoringEnabled")
            if newValue { batteryMonitor.start() } else { batteryMonitor.stop() }
            tableView.reloadData()
        }
    }

    private var isFrameDropMonitoringEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: "debugswift.framedrop.monitoringEnabled") }
        set {
            UserDefaults.standard.set(newValue, forKey: "debugswift.framedrop.monitoringEnabled")
            if newValue { FrameDropAdapter.shared.start() } else { FrameDropAdapter.shared.stop() }
            tableView.reloadData()
        }
    }

    private var isHangDetectionEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: "debugswift.hang.monitoringEnabled") }
        set {
            UserDefaults.standard.set(newValue, forKey: "debugswift.hang.monitoringEnabled")
            if newValue { HangDetectorRunner.shared.start() } else { HangDetectorRunner.shared.stop() }
            tableView.reloadData()
        }
    }

    private enum Section: Int, CaseIterable {
        case liveMetrics
        case display
        case frameDrops
        case battery
        case diskActivity
        case diskUsage
        case openFiles
        case diagnostics
        case hangDetection
        case backtrace
        case memoryPressure
    }

    private enum DiagnosticItem: Equatable {
        case leaks
        case threadChecker
        case superCall
    }

    private var diagnosticItems: [DiagnosticItem] {
        var items: [DiagnosticItem] = []
        let disabledFeatures = DebugSwift.App.shared.disableMethods
        if !disabledFeatures.contains(.leaksDetector) {
            items.append(contentsOf: [.leaks, .threadChecker])
        }
        if !disabledFeatures.contains(.superCallDetector) {
            items.append(.superCall)
        }
        return items
    }

    private var batteryStatusRowCount: Int {
        isBatteryMonitoringEnabled && batteryMonitor.isAvailable ? 3 : 0
    }

    // MARK: - UIViewController Lifecycle

    override init() {
        super.init(style: .plain)
        performanceToolkit.delegate = self
        setup()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupTableView()
        diskAnalyzer.measure()
        if isDiskMonitoringEnabled { ioMonitor.start() }
        if isBatteryMonitoringEnabled { batteryMonitor.start() }
        if isFrameDropMonitoringEnabled { FrameDropAdapter.shared.start() }
        if isHangDetectionEnabled { HangDetectorRunner.shared.start() }
    }

    // MARK: - Setup Methods

    private func setup() {
        title = "Performance"
        tabBarItem = UITabBarItem(
            title: title,
            image: .named("speedometer"),
            tag: 1
        )
    }

    private func setupTableView() {
        tableView.register(
            DebugSwiftFeatureCardCell.self,
            forCellReuseIdentifier: DebugSwiftFeatureCardCell.identifier
        )
        tableView.register(
            SparklineMetricCell.self,
            forCellReuseIdentifier: SparklineMetricCell.identifier
        )
        tableView.register(
            PerformanceValueCardCell.self,
            forCellReuseIdentifier: PerformanceValueCardCell.identifier
        )
        tableView.register(
            OpenFileDescriptorCell.self,
            forCellReuseIdentifier: OpenFileDescriptorCell.identifier
        )
        DebugSwiftTheme.apply(to: tableView)
        tableView.separatorStyle = .none
        tableView.estimatedRowHeight = 88
        tableView.estimatedSectionHeaderHeight = 44
        view.backgroundColor = DebugSwiftTheme.Colors.canvas
    }

    // MARK: - UITableViewDataSource

    override func numberOfSections(in _: UITableView) -> Int {
        Section.allCases.count
    }

    override func tableView(_: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch Section(rawValue: section)! {
        case .liveMetrics:
            return 2
        case .frameDrops:
            // 0: toggle · 1: live FPS sparkline · 2: "View Timeline" disclosure
            return isFrameDropMonitoringEnabled ? 3 : 1
        case .display:
            return 1
        case .battery:
            return 1 + batteryStatusRowCount + (isBatteryMonitoringEnabled ? 1 : 0)
        case .diskActivity:
            return 1 + (isDiskMonitoringEnabled ? 1 : 0)
        case .diskUsage:
            return diskAnalyzer.usageInfo != nil ? 7 : 0
        case .openFiles:
            guard isDiskMonitoringEnabled else { return 0 }
            return isOpenFilesExpanded ? 1 + ioMonitor.openFiles.count : 1
        case .diagnostics:
            return diagnosticItems.count
        case .hangDetection:
            // 0: toggle · 1: "View Hangs" disclosure
            return isHangDetectionEnabled ? 2 : 1
        case .backtrace:
            // 0: "Capture Now" action · 1: "View Captures" disclosure
            return 2
        case .memoryPressure:
            return 1
        }
    }

    override func tableView(_: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch Section(rawValue: section)! {
        case .liveMetrics: return "Live Metrics"
        case .display: return "Display"
        case .frameDrops: return "Frame Drops & FPS"
        case .battery: return "Battery"
        case .diskActivity: return "Disk Activity"
        case .diskUsage: return diskAnalyzer.usageInfo != nil ? "Storage" : nil
        case .openFiles: return nil
        case .diagnostics: return diagnosticItems.isEmpty ? nil : "Code Diagnostics"
        case .hangDetection: return "Hang Detection"
        case .backtrace: return "Backtrace Capture"
        case .memoryPressure: return "Memory Pressure"
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        switch Section(rawValue: indexPath.section)! {
        case .liveMetrics:
            switch indexPath.row {
            case 0: return cpuCell(at: indexPath.row)
            case 1: return memoryCell(at: indexPath.row)
            default: return UITableViewCell()
            }
        case .display:
            return widgetToggleCell()
        case .frameDrops:
            switch indexPath.row {
            case 0: return frameDropToggleCell()
            case 1: return frameDropSparklineCell()
            case 2: return frameDropTimelineRowCell()
            default: return UITableViewCell()
            }
        case .battery:
            if indexPath.row == 0 { return batteryToggleCell() }
            if indexPath.row <= batteryStatusRowCount {
                return batteryStatusCell(at: indexPath.row - 1)
            }
            return batteryHistoryCell()
        case .diskActivity:
            return indexPath.row == 0 ? diskToggleCell() : diskMetricsCell(at: indexPath.row - 1)
        case .diskUsage:
            return diskUsageCell(at: indexPath.row)
        case .openFiles:
            return indexPath.row == 0 ? openFilesSummaryCell() : openFileCell(at: indexPath.row - 1)
        case .diagnostics:
            return diagnosticCell(at: indexPath.row)
        case .hangDetection:
            switch indexPath.row {
            case 0: return hangToggleCell()
            case 1: return hangEventsRowCell()
            default: return UITableViewCell()
            }
        case .backtrace:
            switch indexPath.row {
            case 0: return backtraceCaptureCell()
            case 1: return backtraceEventsRowCell()
            default: return UITableViewCell()
            }
        case .memoryPressure:
            return memoryWarningCell()
        }
    }

    override func tableView(_: UITableView, willDisplayHeaderView view: UIView, forSection _: Int) {
        if let header = view as? UITableViewHeaderFooterView {
            header.textLabel?.textColor = DebugSwiftTheme.Colors.secondaryText
            header.textLabel?.font = UIFontMetrics(forTextStyle: .subheadline).scaledFont(
                for: .systemFont(ofSize: 14, weight: .semibold)
            )
            header.textLabel?.adjustsFontForContentSizeCategory = true
            header.textLabel?.numberOfLines = 0
        }
    }

    // MARK: - UITableViewDelegate

    override func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        return UITableView.automaticDimension
    }

    override func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        guard self.tableView(tableView, numberOfRowsInSection: section) > 0,
              self.tableView(tableView, titleForHeaderInSection: section) != nil
        else {
            return .leastNormalMagnitude
        }
        return UITableView.automaticDimension
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        switch Section(rawValue: indexPath.section)! {
        case .memoryPressure:
            handleMemoryWarningTap(cell: tableView.cellForRow(at: indexPath))
        case .openFiles where indexPath.row == 0:
            isOpenFilesExpanded.toggle()
            tableView.reloadSections(
                IndexSet(integer: Section.openFiles.rawValue),
                with: .automatic
            )
        case .diagnostics:
            guard diagnosticItems.indices.contains(indexPath.row) else { return }
            switch diagnosticItems[indexPath.row] {
            case .leaks:
                let viewModel = LeaksViewModel()
                let controller = ResourcesGenericController(viewModel: viewModel)
                navigationController?.pushViewController(controller, animated: true)
            case .threadChecker:
                let threadCheckerController = PerformanceThreadCheckerViewController()
                navigationController?.pushViewController(threadCheckerController, animated: true)
            case .superCall:
                let viewModel = SuperCallViolationsViewModel()
                let controller = ResourcesGenericController(viewModel: viewModel)
                viewModel.onShowDetail = { [weak controller] violation in
                    let detailController = SuperCallViolationDetailViewController(violation: violation)
                    controller?.navigationController?.pushViewController(detailController, animated: true)
                }
                navigationController?.pushViewController(controller, animated: true)
            }
        case .frameDrops where indexPath.row == 2:
            let controller = FrameDropTimelineViewController()
            navigationController?.pushViewController(controller, animated: true)
        case .hangDetection where indexPath.row == 1:
            let controller = HangEventsViewController()
            navigationController?.pushViewController(controller, animated: true)
        case .backtrace:
            if indexPath.row == 1 {
                let controller = BacktraceEventsViewController()
                navigationController?.pushViewController(controller, animated: true)
            } else {
                _ = DebugSwift.Performance.Backtrace.capture(label: "Manual Capture")
                tableView.reloadSections(
                    IndexSet(integer: Section.backtrace.rawValue),
                    with: .none
                )
            }
        default:
            break
        }
    }

    // MARK: - Card Cells

    private func featureCardCell(
        title: String,
        subtitle: String,
        symbolName: String,
        symbolColor: UIColor,
        isOn: Bool? = nil,
        switchTag: Int? = nil,
        accessibilityIdentifier: String,
        accessibilityHint: String? = nil
    ) -> DebugSwiftFeatureCardCell {
        let cell = tableView.dequeueReusableCell(
            withIdentifier: DebugSwiftFeatureCardCell.identifier
        ) as? DebugSwiftFeatureCardCell ?? DebugSwiftFeatureCardCell(
            style: .default,
            reuseIdentifier: DebugSwiftFeatureCardCell.identifier
        )
        cell.configure(
            title: title,
            subtitle: subtitle,
            symbolName: symbolName,
            symbolColor: symbolColor,
            isOn: isOn,
            accessibilityIdentifier: accessibilityIdentifier,
            accessibilityHint: accessibilityHint
        )
        cell.valueSwitch.tag = switchTag ?? -1
        cell.delegate = switchTag == nil ? nil : self
        return cell
    }

    private func valueCardCell(
        title: String,
        value: String,
        symbolName: String,
        tintColor: UIColor,
        valueColor: UIColor = DebugSwiftTheme.Colors.secondaryText,
        accessibilityIdentifier: String
    ) -> PerformanceValueCardCell {
        let cell = tableView.dequeueReusableCell(
            withIdentifier: PerformanceValueCardCell.identifier
        ) as? PerformanceValueCardCell ?? PerformanceValueCardCell(
            style: .default,
            reuseIdentifier: PerformanceValueCardCell.identifier
        )
        cell.configure(
            title: title,
            value: value,
            symbolName: symbolName,
            tintColor: tintColor,
            valueColor: valueColor,
            accessibilityIdentifier: accessibilityIdentifier
        )
        return cell
    }

    // MARK: - Cells: Display

    private func widgetToggleCell() -> UITableViewCell {
        featureCardCell(
            title: "Show Floating HUD",
            subtitle: "Keep live CPU and memory metrics visible.",
            symbolName: "speedometer",
            symbolColor: .systemPurple,
            isOn: performanceToolkit.isWidgetShown,
            switchTag: 0,
            accessibilityIdentifier: "DebugSwift.performance.toggle.hud"
        )
    }

    // MARK: - Cells: CPU

    private func cpuCell(at row: Int) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: SparklineMetricCell.identifier) as? SparklineMetricCell ?? SparklineMetricCell()
        let peak = performanceToolkit.maxCPU
        let current = performanceToolkit.currentCPU
        cell.configure(
            title: "CPU",
            value: String(format: "%.1f%%", current),
            color: current < 30 ? .systemGreen : current < 70 ? .systemYellow : .systemRed,
            measurements: performanceToolkit.cpuMeasurements,
            peakText: String(format: "Peak %.0f%% · Min %.0f%%", peak, performanceToolkit.cpuMeasurements.min() ?? 0)
        )
        return cell
    }

    // MARK: - Cells: Memory

    private func memoryCell(at _: Int) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: SparklineMetricCell.identifier) as? SparklineMetricCell ?? SparklineMetricCell()
        let memory = performanceToolkit.memory
        let valueText: String
        let color: UIColor
        if let current = memory.current {
            valueText = current >= 1024
                ? String(format: "%.1f GB", current / 1024)
                : String(format: "%.0f MB", current)
            color = current < 200 ? .systemGreen : current < 500 ? .systemYellow : .systemRed
        }
        else {
            valueText = "Unavailable"
            color = .systemGray
        }
        let peakText: String
        if let peak = memory.peak, let minimum = memory.history.min() {
            peakText = String(format: "Peak %.0fMB · Min %.0fMB", peak, minimum)
        } else {
            peakText = "Peak — · Min —"
        }
        cell.configure(
            title: memory.metric.title,
            value: valueText,
            color: color,
            measurements: memory.history,
            peakText: peakText
        )
        return cell
    }

    private func memoryWarningCell() -> UITableViewCell {
        let isSimulating = memoryWarningSimulator.isCurrentlySimulating
        return featureCardCell(
            title: isSimulating ? "Stop Memory Warning Simulation" : "Simulate Memory Warning",
            subtitle: isSimulating
                ? "A memory warning simulation is running."
                : "Test how your app responds to memory pressure.",
            symbolName: "exclamationmark.triangle.fill",
            symbolColor: isSimulating ? .systemOrange : .systemRed,
            accessibilityIdentifier: "DebugSwift.performance.action.memoryWarning",
            accessibilityHint: "Opens a confirmation before changing memory pressure."
        )
    }

    // MARK: - Cells: Leaks

    private func diagnosticCell(at row: Int) -> UITableViewCell {
        guard diagnosticItems.indices.contains(row) else { return UITableViewCell() }
        switch diagnosticItems[row] {
        case .leaks:
            return featureCardCell(
                title: "Show Leaks",
                subtitle: "Inspect potential retain cycles and leaking views.",
                symbolName: "drop.fill",
                symbolColor: .systemPink,
                accessibilityIdentifier: "DebugSwift.performance.action.leaks"
            )
        case .threadChecker:
            return featureCardCell(
                title: "Thread Checker",
                subtitle: "Review thread-safety and UIKit access violations.",
                symbolName: "waveform.path.ecg",
                symbolColor: .systemYellow,
                accessibilityIdentifier: "DebugSwift.performance.action.threadChecker"
            )
        case .superCall:
            return featureCardCell(
                title: "Super Call Violations",
                subtitle: "Find overrides that omit required super calls.",
                symbolName: "arrow.uturn.backward",
                symbolColor: .systemIndigo,
                accessibilityIdentifier: "DebugSwift.performance.action.superCall"
            )
        }
    }

    // MARK: - Cells: Disk

    private func diskToggleCell() -> UITableViewCell {
        featureCardCell(
            title: "Disk I/O Monitoring",
            subtitle: "Track file descriptors and disk writes.",
            symbolName: "internaldrive.fill",
            symbolColor: DebugSwiftTheme.Colors.cyan,
            isOn: isDiskMonitoringEnabled,
            switchTag: 1,
            accessibilityIdentifier: "DebugSwift.performance.toggle.disk"
        )
    }

    private func diskMetricsCell(at row: Int) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: SparklineMetricCell.identifier) as? SparklineMetricCell ?? SparklineMetricCell()

        let writeValues = ioMonitor.writeHistory.map { CGFloat($0.bytesPerSecond) }
        let current = ioMonitor.writeBytesPerSecond
        cell.configure(
            title: "Writing",
            value: formattedRate(current),
            color: .systemRed,
            measurements: writeValues,
            peakText: diskPeakMinText(writeValues)
        )
        return cell
    }

    private func diskPeakMinText(_ values: [CGFloat]) -> String {
        guard !values.isEmpty, let peak = values.max(), let min = values.min() else {
            return "Waiting for data…"
        }
        return "Peak \(formattedRateCompact(Double(peak))) · Min \(formattedRateCompact(Double(min)))"
    }

    private func formattedRateCompact(_ bytesPerSecond: Double) -> String {
        let kb = bytesPerSecond / 1024
        if kb < 0.1 { return "0KB/s" }
        if kb < 1024 { return String(format: "%.0fKB/s", kb) }
        let mb = kb / 1024
        if mb < 1024 { return String(format: "%.1fMB/s", mb) }
        let gb = mb / 1024
        return String(format: "%.2fGB/s", gb)
    }

    private func diskUsageCell(at row: Int) -> UITableViewCell {
        guard let info = diskAnalyzer.usageInfo else { return UITableViewCell() }

        let title: String
        let value: String
        let symbolName: String
        let tintColor: UIColor
        let valueColor: UIColor

        switch row {
        case 0:
            title = "Total Space"
            value = formatBytes(info.totalSpace)
            symbolName = "internaldrive"
            tintColor = .systemBlue
            valueColor = DebugSwiftTheme.Colors.secondaryText
        case 1:
            title = "Free Space"
            value = formatBytes(info.freeSpace)
            symbolName = "externaldrive"
            tintColor = .systemGreen
            valueColor = DebugSwiftTheme.Colors.secondaryText
        case 2:
            title = "Bundle Size"
            value = formatBytes(info.bundleSize)
            symbolName = "shippingbox"
            tintColor = .systemPurple
            valueColor = DebugSwiftTheme.Colors.secondaryText
        case 3:
            title = "Caches"
            value = formatBytes(info.cachesSize)
            symbolName = "arrow.clockwise"
            tintColor = .systemOrange
            valueColor = DebugSwiftTheme.Colors.secondaryText
        case 4:
            title = "Temp"
            value = formatBytes(info.tempSize)
            symbolName = "clock"
            tintColor = .systemYellow
            valueColor = DebugSwiftTheme.Colors.secondaryText
        case 5:
            title = "Documents"
            value = formatBytes(info.documentsSize)
            symbolName = "doc.text"
            tintColor = .systemTeal
            valueColor = DebugSwiftTheme.Colors.secondaryText
        case 6:
            title = "24h Writes (MetricKit)"
            value = DiskWriteTracker.shared.metricKitCumulativeWrites ?? "Pending…"
            symbolName = "chart.bar.fill"
            tintColor = .systemTeal
            valueColor = .systemTeal
        default:
            return UITableViewCell()
        }
        return valueCardCell(
            title: title,
            value: value,
            symbolName: symbolName,
            tintColor: tintColor,
            valueColor: valueColor,
            accessibilityIdentifier: "DebugSwift.performance.storage.\(row)"
        )
    }

    private func openFileCell(at row: Int) -> UITableViewCell {
        let indexPath = IndexPath(row: row, section: Section.openFiles.rawValue)
        let cell = tableView.dequeueReusableCell(
            withIdentifier: OpenFileDescriptorCell.identifier,
            for: indexPath
        ) as! OpenFileDescriptorCell
        guard ioMonitor.openFiles.indices.contains(row) else { return cell }
        cell.configure(with: ioMonitor.openFiles[row])
        return cell
    }

    private func openFilesSummaryCell() -> UITableViewCell {
        let indexPath = IndexPath(row: 0, section: Section.openFiles.rawValue)
        let cell = tableView.dequeueReusableCell(
            withIdentifier: PerformanceValueCardCell.identifier,
            for: indexPath
        ) as! PerformanceValueCardCell
        cell.configure(
            title: "Open Files",
            value: "\(ioMonitor.openFiles.count)",
            symbolName: "doc.on.doc",
            tintColor: DebugSwiftTheme.Colors.cyan,
            accessibilityIdentifier: "DebugSwift.performance.openFiles.summary",
            disclosureSymbolName: isOpenFilesExpanded ? "chevron.up" : "chevron.down",
            accessibilityHint: isOpenFilesExpanded
                ? "Collapse the open file descriptors."
                : "Expand to show open file descriptors."
        )
        return cell
    }

    // MARK: - Cells: Battery

    private func batteryToggleCell() -> UITableViewCell {
        featureCardCell(
            title: "Battery Monitoring",
            subtitle: "Collect battery level, state, and energy impact.",
            symbolName: "battery.100",
            symbolColor: .systemGreen,
            isOn: isBatteryMonitoringEnabled,
            switchTag: 2,
            accessibilityIdentifier: "DebugSwift.performance.toggle.battery"
        )
    }

    // MARK: - Cells: Hang

    private func hangToggleCell() -> UITableViewCell {
        featureCardCell(
            title: "Hang Detection",
            subtitle: isHangDetectionEnabled
                ? "Recording main-thread stalls over 0.25 seconds."
                : "Find main-thread hangs and capture their backtraces.",
            symbolName: "hourglass",
            symbolColor: .systemOrange,
            isOn: isHangDetectionEnabled,
            switchTag: 4,
            accessibilityIdentifier: "DebugSwift.performance.toggle.hangDetection"
        )
    }

    private func hangEventsRowCell() -> UITableViewCell {
        let events = HangDetectorRunner.shared.events
        return featureCardCell(
            title: "View Hangs",
            subtitle: events.isEmpty ? "No hangs captured yet." : "\(events.count) captured hang\(events.count == 1 ? "" : "s").",
            symbolName: "waveform.path",
            symbolColor: .systemOrange,
            accessibilityIdentifier: "DebugSwift.performance.action.hangs"
        )
    }

    // MARK: - Cells: Backtrace

    private func backtraceCaptureCell() -> UITableViewCell {
        featureCardCell(
            title: "Capture Now",
            subtitle: "Save the current call stack for inspection.",
            symbolName: "camera.metering.center.weighted",
            symbolColor: .systemBlue,
            accessibilityIdentifier: "DebugSwift.performance.action.captureBacktrace"
        )
    }

    private func backtraceEventsRowCell() -> UITableViewCell {
        let count = BacktraceManager.shared.backtraces.count
        return featureCardCell(
            title: "View Captures",
            subtitle: count == 0 ? "No backtraces captured yet." : "\(count) saved capture\(count == 1 ? "" : "s").",
            symbolName: "list.bullet.rectangle",
            symbolColor: .systemPurple,
            accessibilityIdentifier: "DebugSwift.performance.action.viewBacktraces"
        )
    }

    private func batteryStatusCell(at row: Int) -> UITableViewCell {
        // Use latest snapshot if available, fall back to live values
        let latestSnapshot = batteryMonitor.snapshots.last

        switch row {
        case 0:
            let level = latestSnapshot?.level ?? batteryMonitor.currentLevel
            let value = level >= 0 ? "\(Int(level * 100))%" : "N/A"
            return valueCardCell(
                title: "Battery Level",
                value: value,
                symbolName: "battery.100",
                tintColor: batteryLevelColor(level),
                valueColor: batteryLevelColor(level),
                accessibilityIdentifier: "DebugSwift.performance.battery.level"
            )
        case 1:
            let state = latestSnapshot?.state ?? batteryMonitor.currentState
            return valueCardCell(
                title: "State",
                value: state.displayName,
                symbolName: "bolt.fill",
                tintColor: .systemYellow,
                accessibilityIdentifier: "DebugSwift.performance.battery.state"
            )
        case 2:
            let impact = batteryMonitor.currentImpact
            return valueCardCell(
                title: "Energy Impact",
                value: impact?.level.label ?? "Unknown",
                symbolName: "bolt.fill",
                tintColor: impact?.level.color ?? DebugSwiftTheme.Colors.secondaryText,
                valueColor: impact?.level.color ?? DebugSwiftTheme.Colors.secondaryText,
                accessibilityIdentifier: "DebugSwift.performance.battery.energyImpact"
            )
        default:
            return UITableViewCell()
        }
    }

    private func batteryHistoryCell() -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(
            withIdentifier: SparklineMetricCell.identifier
        ) as? SparklineMetricCell ?? SparklineMetricCell()

        let measurements = batteryMonitor.snapshots.map { CGFloat($0.level * 100) }

        guard measurements.count >= 2 else {
            cell.configure(
                title: "Battery Level",
                value: "—",
                color: .systemGray,
                measurements: [],
                peakText: "Waiting for data…"
            )
            return cell
        }

        let current = measurements.last ?? 0
        let peak = measurements.max() ?? 0
        let min = measurements.min() ?? 0

        cell.configure(
            title: "Battery Level",
            value: "\(Int(current))%",
            color: batteryLevelColor(Float(current / 100)),
            measurements: measurements,
            peakText: "Peak \(Int(peak))% · Min \(Int(min))%"
        )

        return cell
    }

    // MARK: - Cells: Frame Drops

    private func frameDropToggleCell() -> UITableViewCell {
        featureCardCell(
            title: "Frame Drop Recording",
            subtitle: isFrameDropMonitoringEnabled
                ? "Recording FPS below \(Int(FrameDropAdapter.shared.timeline.dropThreshold)). Open the timeline to review."
                : "Records FPS below \(Int(FrameDropAdapter.shared.timeline.dropThreshold)) for timeline review.",
            symbolName: "film",
            symbolColor: .systemOrange,
            isOn: isFrameDropMonitoringEnabled,
            switchTag: 3,
            accessibilityIdentifier: "DebugSwift.performance.toggle.frameDrops"
        )
    }

    private func frameDropSparklineCell() -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(
            withIdentifier: SparklineMetricCell.identifier
        ) as? SparklineMetricCell ?? SparklineMetricCell()
        let adapter = FrameDropAdapter.shared
        let measurements = adapter.fpsHistory.map { CGFloat($0) }
        let current = adapter.currentFPS ?? 0
        let dropCount = adapter.timeline.events.count
        let peakText: String
        if measurements.isEmpty {
            peakText = "Waiting for samples…"
        } else {
            let peak = measurements.max() ?? 0
            let min = measurements.min() ?? 0
            peakText = "Peak \(Int(peak)) fps · Min \(Int(min)) fps · \(dropCount) drops"
        }
        cell.configure(
            title: "FPS (Live)",
            value: String(format: "%.0f fps", current),
            color: current >= 55 ? .systemGreen : current >= 40 ? .systemYellow : .systemRed,
            measurements: measurements,
            peakText: peakText
        )
        return cell
    }

    private func frameDropTimelineRowCell() -> UITableViewCell {
        let events = FrameDropAdapter.shared.timeline.events
        return featureCardCell(
            title: "View Timeline",
            subtitle: events.isEmpty ? "No frame drops captured yet." : "\(events.count) frame drop\(events.count == 1 ? "" : "s") captured.",
            symbolName: "chart.bar.fill",
            symbolColor: .systemBlue,
            accessibilityIdentifier: "DebugSwift.performance.action.frameDropTimeline"
        )
    }

    // MARK: - Battery Formatting

    private func batteryLevelColor(_ level: Float) -> UIColor {
        switch level {
        case 0.5...: return .systemGreen
        case 0.2..<0.5: return .systemYellow
        default: return .systemRed
        }
    }

    // MARK: - Storage Formatting

    private func formattedRate(_ bytesPerSecond: Double) -> String {
        let kb = bytesPerSecond / 1024
        if kb < 0.1 { return "0 KB/s" }
        if kb < 1024 { return String(format: "%.0f KB/s", kb) }
        let mb = kb / 1024
        if mb < 1024 { return String(format: "%.1f MB/s", mb) }
        let gb = mb / 1024
        return String(format: "%.2f GB/s", gb)
    }

    private func formatBytes(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    // MARK: - Memory Warning Handling

    private func handleMemoryWarningTap(cell: UITableViewCell?) {
        if memoryWarningSimulator.isCurrentlySimulating {
            showStopSimulationAlert()
            return
        }
        cell?.simulateButtonTap()
        showMemoryWarningConfirmation()
    }

    private func showMemoryWarningConfirmation() {
        let alert = UIAlertController(
            title: "Simulate Memory Warning",
            message: "This will trigger a memory warning throughout your app and simulate memory pressure.\n\n⚠️ May cause temporary app slowdown.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Simulate Now", style: .default) { [weak self] _ in
            self?.executeMemoryWarningSimulation()
        })
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(alert, animated: true)
    }

    private func showStopSimulationAlert() {
        let alert = UIAlertController(
            title: "Stop Memory Simulation?",
            message: "A memory warning simulation is currently running.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Stop", style: .destructive) { [weak self] _ in
            self?.memoryWarningSimulator.stopSimulation()
            self?.tableView.reloadData()
        })
        alert.addAction(UIAlertAction(title: "Continue", style: .cancel))
        present(alert, animated: true)
    }

    private func executeMemoryWarningSimulation() {
        tableView.reloadData()
        memoryWarningSimulator.generate()
        DispatchQueue.main.asyncAfter(deadline: .now() + 6.0) { [weak self] in
            self?.tableView.reloadData()
        }
    }
}

// MARK: - DebugSwiftFeatureCardCellDelegate

extension PerformanceViewController: DebugSwiftFeatureCardCellDelegate {
    func debugSwiftFeatureCardCell(_ cell: DebugSwiftFeatureCardCell, didSetOn isOn: Bool) {
        switch cell.valueSwitch.tag {
        case 0: performanceToolkit.isWidgetShown = isOn
        case 1: isDiskMonitoringEnabled = isOn
        case 2: isBatteryMonitoringEnabled = isOn
        case 3: isFrameDropMonitoringEnabled = isOn
        case 4: isHangDetectionEnabled = isOn
        default: break
        }
    }
}

// MARK: - PerformanceToolkitDelegate

extension PerformanceViewController {
    func performanceToolkitDidUpdateStats(_: PerformanceToolkit) {
        tableView.reloadData()
    }
}

extension PerformanceViewController: PerformanceWidgetViewDelegate {
    func performanceWidgetView(
        _: PerformanceWidgetView, didTapOnSection _: PerformanceSection
    ) {}
}
