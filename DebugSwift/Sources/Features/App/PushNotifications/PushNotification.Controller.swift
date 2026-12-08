//
//  PushNotification.Controller.swift
//  DebugSwift
//

import UIKit

@MainActor
final class PushNotificationController: BaseController {
    private enum Section: Int, CaseIterable {
        case overview
        case simulation
        case quickActions
        case templates
        case history
        case settings

        var title: String? {
            switch self {
            case .overview: return nil
            case .simulation: return "Simulation"
            case .quickActions: return "Quick Actions"
            case .templates: return "Templates"
            case .history: return "Recent Activity"
            case .settings: return "Settings"
            }
        }
    }

    private struct CardContent {
        let title: String
        let subtitle: String
        let symbolName: String
        let symbolColor: UIColor
        let accessibilityIdentifier: String
        let isOn: Bool?
        let isInteractive: Bool
        let accessibilityHint: String?
    }

    private let tableView: UITableView = {
        let tableView = UITableView(frame: .zero, style: .plain)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        return tableView
    }()

    private let simulator = PushNotificationSimulator.shared
    private var notificationPermissionStatus: UNAuthorizationStatus = .notDetermined

    private var visibleTemplateCount: Int {
        min(simulator.templates.count, 3)
    }

    private var visibleHistoryCount: Int {
        min(simulator.notificationHistory.count, 3)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupTableView()
        setupConstraints()
        updateNotificationPermissionStatus()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        tableView.reloadData()
        updateNotificationPermissionStatus()
    }

    private func setupUI() {
        title = "Push Notifications"
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "Test",
            style: .plain,
            target: self,
            action: #selector(showQuickTestAlert)
        )
    }

    private func setupTableView() {
        DebugSwiftTheme.apply(to: tableView)
        tableView.separatorStyle = .none
        tableView.estimatedRowHeight = 96
        tableView.estimatedSectionHeaderHeight = 38
        tableView.dataSource = self
        tableView.delegate = self

        tableView.register(
            PushNotificationSummaryCell.self,
            forCellReuseIdentifier: PushNotificationSummaryCell.identifier
        )
        tableView.register(
            DebugSwiftFeatureCardCell.self,
            forCellReuseIdentifier: DebugSwiftFeatureCardCell.identifier
        )

        tableView.tableFooterView = UIView(frame: .zero)
    }

    private func setupConstraints() {
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    private func updateNotificationPermissionStatus() {
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            let status = settings.authorizationStatus
            DispatchQueue.main.async {
                self?.notificationPermissionStatus = status
                self?.tableView.reloadData()
            }
        }
    }

    @objc private func showQuickTestAlert() {
        let alert = UIAlertController(
            title: "Quick Test",
            message: "Choose a notification to schedule.",
            preferredStyle: .actionSheet
        )

        alert.addAction(UIAlertAction(title: "Simple Message", style: .default) { _ in
            DebugSwift.PushNotification.simulate(
                title: "Test Message",
                body: "This is a test notification"
            )
        })
        alert.addAction(UIAlertAction(title: "Message with Badge", style: .default) { _ in
            DebugSwift.PushNotification.simulate(
                title: "New Message",
                body: "You have a new message",
                badge: 1,
                sound: "default"
            )
        })
        alert.addAction(UIAlertAction(title: "Delayed Notification (5s)", style: .default) { _ in
            DebugSwift.PushNotification.simulate(
                title: "Delayed Message",
                body: "This notification appeared after five seconds",
                delay: 5
            )
        })
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))

        if let popover = alert.popoverPresentationController {
            popover.barButtonItem = navigationItem.rightBarButtonItem
        }

        present(alert, animated: true)
    }

    private func rowCount(for section: Section) -> Int {
        switch section {
        case .overview:
            return 1
        case .simulation:
            return 2
        case .quickActions:
            return 4
        case .templates:
            return simulator.templates.isEmpty ? 1 : visibleTemplateCount + 1
        case .history:
            return simulator.notificationHistory.isEmpty ? 1 : visibleHistoryCount + 1
        case .settings:
            return 3
        }
    }

    private func cardContent(at indexPath: IndexPath) -> CardContent? {
        guard let section = Section(rawValue: indexPath.section) else { return nil }

        switch section {
        case .overview:
            return nil

        case .simulation:
            if indexPath.row == 0 {
                return CardContent(
                    title: "Local Simulation",
                    subtitle: simulator.isEnabled
                        ? "Create and schedule test notifications in this app."
                        : "Turn on to create and schedule local test notifications.",
                    symbolName: "bell.badge.fill",
                    symbolColor: .systemBlue,
                    accessibilityIdentifier: "DebugSwift.pushNotifications.simulation",
                    isOn: simulator.isEnabled,
                    isInteractive: true,
                    accessibilityHint: nil
                )
            }
            return permissionCardContent

        case .quickActions:
            switch indexPath.row {
            case 0:
                return CardContent(
                    title: "Create Notification",
                    subtitle: "Compose a payload and choose when it arrives.",
                    symbolName: "plus.bubble.fill",
                    symbolColor: .systemBlue,
                    accessibilityIdentifier: "DebugSwift.pushNotifications.create",
                    isOn: nil,
                    isInteractive: true,
                    accessibilityHint: "Opens the notification composer."
                )
            case 1:
                return CardContent(
                    title: "Manage Templates",
                    subtitle: "\(simulator.templates.count) reusable notification payloads.",
                    symbolName: "square.stack.3d.up.fill",
                    symbolColor: DebugSwiftTheme.Colors.cyan,
                    accessibilityIdentifier: "DebugSwift.pushNotifications.templates",
                    isOn: nil,
                    isInteractive: true,
                    accessibilityHint: "Opens saved notification templates."
                )
            case 2:
                return CardContent(
                    title: "Test Scenarios",
                    subtitle: "Run message, news, campaign, or system alert flows.",
                    symbolName: "play.rectangle.fill",
                    symbolColor: .systemPurple,
                    accessibilityIdentifier: "DebugSwift.pushNotifications.scenarios",
                    isOn: nil,
                    isInteractive: true,
                    accessibilityHint: "Choose a predefined notification test."
                )
            case 3:
                let historyIsEmpty = simulator.notificationHistory.isEmpty
                return CardContent(
                    title: "Clear History",
                    subtitle: historyIsEmpty
                        ? "History is already empty."
                        : "Remove all \(simulator.notificationHistory.count) recorded notifications.",
                    symbolName: "trash.fill",
                    symbolColor: .systemRed,
                    accessibilityIdentifier: "DebugSwift.pushNotifications.clearHistory",
                    isOn: nil,
                    isInteractive: !historyIsEmpty,
                    accessibilityHint: "Permanently removes all notification history."
                )
            default:
                return nil
            }

        case .templates:
            guard !simulator.templates.isEmpty else {
                return CardContent(
                    title: "No Templates Yet",
                    subtitle: "Create reusable payloads for your notification tests.",
                    symbolName: "plus.square.on.square",
                    symbolColor: DebugSwiftTheme.Colors.cyan,
                    accessibilityIdentifier: "DebugSwift.pushNotifications.emptyTemplates",
                    isOn: nil,
                    isInteractive: true,
                    accessibilityHint: "Opens template management."
                )
            }

            guard indexPath.row < visibleTemplateCount else {
                return CardContent(
                    title: "View All Templates",
                    subtitle: "Browse and manage all \(simulator.templates.count) saved templates.",
                    symbolName: "arrow.right.circle.fill",
                    symbolColor: DebugSwiftTheme.Colors.cyan,
                    accessibilityIdentifier: "DebugSwift.pushNotifications.viewTemplates",
                    isOn: nil,
                    isInteractive: true,
                    accessibilityHint: "Opens all notification templates."
                )
            }

            let template = simulator.templates[indexPath.row]
            return CardContent(
                title: template.name,
                subtitle: "\(template.title) · \(template.body)",
                symbolName: template.isDefault ? "bell.badge.fill" : "bell.badge",
                symbolColor: template.isDefault ? .systemBlue : .systemPurple,
                accessibilityIdentifier: "DebugSwift.pushNotifications.template.\(template.id)",
                isOn: nil,
                isInteractive: true,
                accessibilityHint: "Choose whether to send this template now or after a delay."
            )

        case .history:
            guard !simulator.notificationHistory.isEmpty else {
                return CardContent(
                    title: "No Notifications Yet",
                    subtitle: "Sent and scheduled test notifications will appear here.",
                    symbolName: "tray",
                    symbolColor: .systemGray,
                    accessibilityIdentifier: "DebugSwift.pushNotifications.emptyHistory",
                    isOn: nil,
                    isInteractive: true,
                    accessibilityHint: "Opens notification history."
                )
            }

            guard indexPath.row < visibleHistoryCount else {
                return CardContent(
                    title: "View Full History",
                    subtitle: "Inspect status, timing, and interactions for all notifications.",
                    symbolName: "list.bullet.rectangle",
                    symbolColor: .systemBlue,
                    accessibilityIdentifier: "DebugSwift.pushNotifications.viewHistory",
                    isOn: nil,
                    isInteractive: true,
                    accessibilityHint: "Opens the full notification history."
                )
            }

            let notification = simulator.notificationHistory[indexPath.row]
            return CardContent(
                title: notification.title,
                subtitle: "\(notification.status.rawValue) · \(notification.body)",
                symbolName: symbolName(for: notification.status),
                symbolColor: color(for: notification.status),
                accessibilityIdentifier: "DebugSwift.pushNotifications.history.\(notification.id)",
                isOn: nil,
                isInteractive: true,
                accessibilityHint: "Opens notification details and interaction actions."
            )

        case .settings:
            switch indexPath.row {
            case 0:
                return CardContent(
                    title: "Notification Settings",
                    subtitle: "Configure foreground display, sound, badges, and behavior.",
                    symbolName: "slider.horizontal.3",
                    symbolColor: .systemOrange,
                    accessibilityIdentifier: "DebugSwift.pushNotifications.settings",
                    isOn: nil,
                    isInteractive: true,
                    accessibilityHint: "Opens notification simulation settings."
                )
            case 1:
                return CardContent(
                    title: "Request Permission",
                    subtitle: permissionSettingsSubtitle,
                    symbolName: "bell.badge",
                    symbolColor: .systemGreen,
                    accessibilityIdentifier: "DebugSwift.pushNotifications.requestPermission",
                    isOn: nil,
                    isInteractive: true,
                    accessibilityHint: "Requests notification access or opens system settings."
                )
            case 2:
                return CardContent(
                    title: "About Simulation",
                    subtitle: "Learn how local push testing works.",
                    symbolName: "info.circle",
                    symbolColor: .systemGray,
                    accessibilityIdentifier: "DebugSwift.pushNotifications.about",
                    isOn: nil,
                    isInteractive: true,
                    accessibilityHint: "Shows information about local notification simulation."
                )
            default:
                return nil
            }
        }
    }

    private var permissionCardContent: CardContent {
        let content: (title: String, subtitle: String, symbolName: String, color: UIColor)

        switch notificationPermissionStatus {
        case .authorized:
            content = (
                "Notifications Allowed",
                "Alerts, sounds, and badges are available.",
                "checkmark.seal.fill",
                .systemGreen
            )
        case .denied:
            content = (
                "Notifications Blocked",
                "Open Settings to allow test alerts.",
                "bell.slash.fill",
                .systemRed
            )
        case .notDetermined:
            content = (
                "Permission Not Requested",
                "Request access before testing displayed alerts.",
                "bell.badge",
                .systemOrange
            )
        case .provisional:
            content = (
                "Provisional Access",
                "Notifications are delivered quietly.",
                "bell.badge",
                .systemYellow
            )
        case .ephemeral:
            content = (
                "Temporary Access",
                "Notifications are allowed for this app session.",
                "bell.badge.fill",
                .systemBlue
            )
        @unknown default:
            content = (
                "Permission Status Unavailable",
                "Check this app’s notification access in Settings.",
                "questionmark.circle",
                .systemGray
            )
        }

        return CardContent(
            title: content.title,
            subtitle: content.subtitle,
            symbolName: content.symbolName,
            symbolColor: content.color,
            accessibilityIdentifier: "DebugSwift.pushNotifications.permission",
            isOn: nil,
            isInteractive: true,
            accessibilityHint: "Opens notification permission settings."
        )
    }

    private var permissionSettingsSubtitle: String {
        switch notificationPermissionStatus {
        case .notDetermined:
            return "Ask iOS for permission to show test alerts."
        case .denied:
            return "Open Settings to enable notification alerts."
        case .authorized, .provisional, .ephemeral:
            return "Review this app’s notification permissions in Settings."
        @unknown default:
            return "Review notification access in Settings."
        }
    }

    private func symbolName(for status: SimulatedNotification.NotificationStatus) -> String {
        switch status {
        case .scheduled: return "clock.fill"
        case .delivered: return "checkmark.circle.fill"
        case .interacted: return "hand.tap.fill"
        case .dismissed: return "xmark.circle.fill"
        case .failed: return "exclamationmark.triangle.fill"
        }
    }

    private func color(for status: SimulatedNotification.NotificationStatus) -> UIColor {
        switch status {
        case .scheduled: return .systemOrange
        case .delivered: return .systemGreen
        case .interacted: return .systemBlue
        case .dismissed: return .systemGray
        case .failed: return .systemRed
        }
    }
}

extension PushNotificationController: UITableViewDataSource {
    func numberOfSections(in _: UITableView) -> Int {
        Section.allCases.count
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        guard let section = Section(rawValue: section) else { return 0 }
        return rowCount(for: section)
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        guard let section = Section(rawValue: indexPath.section) else {
            return UITableViewCell()
        }

        if section == .overview {
            let cell = tableView.dequeueReusableCell(
                withIdentifier: PushNotificationSummaryCell.identifier,
                for: indexPath
            ) as! PushNotificationSummaryCell
            cell.configure(
                isEnabled: simulator.isEnabled,
                templateCount: simulator.templates.count,
                historyCount: simulator.notificationHistory.count
            )
            return cell
        }

        guard let content = cardContent(at: indexPath) else {
            return UITableViewCell()
        }

        let cell = tableView.dequeueReusableCell(
            withIdentifier: DebugSwiftFeatureCardCell.identifier,
            for: indexPath
        ) as! DebugSwiftFeatureCardCell
        cell.delegate = content.isOn == nil ? nil : self
        cell.configure(
            title: content.title,
            subtitle: content.subtitle,
            symbolName: content.symbolName,
            symbolColor: content.symbolColor,
            isOn: content.isOn,
            accessibilityIdentifier: content.accessibilityIdentifier
        )
        cell.accessibilityHint = content.accessibilityHint
        cell.isUserInteractionEnabled = content.isInteractive
        cell.alpha = content.isInteractive ? 1 : 0.58
        return cell
    }

    func tableView(_: UITableView, titleForHeaderInSection section: Int) -> String? {
        guard let section = Section(rawValue: section) else { return nil }
        switch section {
        case .overview:
            return nil
        case .templates:
            return "Templates (\(simulator.templates.count))"
        case .history:
            return "Recent Activity (\(simulator.notificationHistory.count))"
        default:
            return section.title
        }
    }

    func tableView(
        _: UITableView,
        willDisplayHeaderView view: UIView,
        forSection _: Int
    ) {
        guard let header = view as? UITableViewHeaderFooterView else { return }
        header.textLabel?.font = UIFontMetrics(forTextStyle: .subheadline).scaledFont(
            for: .systemFont(ofSize: 14, weight: .semibold)
        )
        header.textLabel?.textColor = DebugSwiftTheme.Colors.secondaryText
        header.textLabel?.adjustsFontForContentSizeCategory = true
        header.textLabel?.numberOfLines = 0
        header.contentView.backgroundColor = DebugSwiftTheme.Colors.canvas
    }
}

extension PushNotificationController: UITableViewDelegate {
    func tableView(
        _ tableView: UITableView,
        heightForHeaderInSection section: Int
    ) -> CGFloat {
        guard Section(rawValue: section) != .overview else { return .leastNormalMagnitude }
        return UITableView.automaticDimension
    }

    func tableView(_: UITableView, heightForRowAt _: IndexPath) -> CGFloat {
        UITableView.automaticDimension
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: false)
        guard let section = Section(rawValue: indexPath.section) else { return }

        switch section {
        case .overview:
            break
        case .simulation:
            if indexPath.row == 1 {
                requestOrOpenNotificationSettings()
            }
        case .quickActions:
            handleQuickActionSelection(at: indexPath.row)
        case .templates:
            handleTemplateSelection(at: indexPath.row)
        case .history:
            handleHistorySelection(at: indexPath.row)
        case .settings:
            handleSettingsSelection(at: indexPath.row)
        }
    }

    private func handleQuickActionSelection(at row: Int) {
        switch row {
        case 0:
            navigationController?.pushViewController(PushNotificationCreateController(), animated: true)
        case 1:
            navigationController?.pushViewController(PushNotificationTemplatesController(), animated: true)
        case 2:
            showTestScenariosActionSheet()
        case 3:
            guard !simulator.notificationHistory.isEmpty else { return }
            showClearHistoryAlert()
        default:
            break
        }
    }

    private func handleTemplateSelection(at row: Int) {
        guard row < visibleTemplateCount else {
            navigationController?.pushViewController(PushNotificationTemplatesController(), animated: true)
            return
        }

        let template = simulator.templates[row]
        showTemplateActionSheet(for: template, at: IndexPath(row: row, section: Section.templates.rawValue))
    }

    private func handleHistorySelection(at row: Int) {
        guard row < visibleHistoryCount else {
            navigationController?.pushViewController(PushNotificationHistoryController(), animated: true)
            return
        }

        let notification = simulator.notificationHistory[row]
        showNotificationDetailAlert(for: notification)
    }

    private func handleSettingsSelection(at row: Int) {
        switch row {
        case 0:
            navigationController?.pushViewController(PushNotificationSettingsController(), animated: true)
        case 1:
            requestOrOpenNotificationSettings()
        case 2:
            showAboutAlert()
        default:
            break
        }
    }

    private func requestOrOpenNotificationSettings() {
        guard notificationPermissionStatus == .notDetermined else {
            openApplicationSettings()
            return
        }

        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { [weak self] _, _ in
            DispatchQueue.main.async {
                self?.updateNotificationPermissionStatus()
            }
        }
    }

    private func openApplicationSettings() {
        guard let settingsURL = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(settingsURL)
    }

    private func showTestScenariosActionSheet() {
        let alert = UIAlertController(
            title: "Test Scenarios",
            message: "Choose a ready-made notification flow.",
            preferredStyle: .actionSheet
        )

        alert.addAction(UIAlertAction(title: "Message Flow", style: .default) { _ in
            DebugSwift.PushNotification.runTestScenario(.messageFlow)
        })
        alert.addAction(UIAlertAction(title: "News Updates", style: .default) { _ in
            DebugSwift.PushNotification.runTestScenario(.newsUpdates)
        })
        alert.addAction(UIAlertAction(title: "Marketing Campaign", style: .default) { _ in
            DebugSwift.PushNotification.runTestScenario(.marketingCampaign)
        })
        alert.addAction(UIAlertAction(title: "System Alerts", style: .default) { _ in
            DebugSwift.PushNotification.runTestScenario(.systemAlerts)
        })
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))

        if let popover = alert.popoverPresentationController {
            popover.sourceView = tableView
            popover.sourceRect = tableView.rectForRow(
                at: IndexPath(row: 2, section: Section.quickActions.rawValue)
            )
        }

        present(alert, animated: true)
    }

    private func showTemplateActionSheet(for template: NotificationTemplate, at indexPath: IndexPath) {
        let alert = UIAlertController(
            title: template.name,
            message: template.title,
            preferredStyle: .actionSheet
        )

        alert.addAction(UIAlertAction(title: "Send Now", style: .default) { _ in
            DebugSwift.PushNotification.simulateFromTemplate(template.name)
        })
        alert.addAction(UIAlertAction(title: "Send in 5 Seconds", style: .default) { _ in
            DebugSwift.PushNotification.simulateFromTemplate(template.name, delay: 5)
        })
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))

        if let popover = alert.popoverPresentationController {
            popover.sourceView = tableView
            popover.sourceRect = tableView.rectForRow(at: indexPath)
        }

        present(alert, animated: true)
    }

    private func showClearHistoryAlert() {
        let alert = UIAlertController(
            title: "Clear Notification History?",
            message: "This removes all recorded notifications from this device.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Clear History", style: .destructive) { [weak self] _ in
            DebugSwift.PushNotification.clearHistory()
            self?.tableView.reloadData()
        })
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(alert, animated: true)
    }

    private func showNotificationDetailAlert(for notification: SimulatedNotification) {
        let message = """
        Status: \(notification.status.rawValue)
        Trigger: \(notification.trigger.description)
        Scheduled: \(DateFormatter.localizedString(from: notification.scheduledDate, dateStyle: .short, timeStyle: .short))

        \(notification.body)
        """
        let alert = UIAlertController(
            title: notification.title,
            message: message,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Simulate Interaction", style: .default) { [weak self] _ in
            DebugSwift.PushNotification.simulateInteraction(identifier: notification.id)
            self?.tableView.reloadData()
        })
        alert.addAction(UIAlertAction(title: "Remove", style: .destructive) { [weak self] _ in
            DebugSwift.PushNotification.removeNotification(id: notification.id)
            self?.tableView.reloadData()
        })
        alert.addAction(UIAlertAction(title: "Close", style: .cancel))
        present(alert, animated: true)
    }

    private func showAboutAlert() {
        let message = """
        Push Notification Simulation lets you test local notification delivery without a push server.

        Create payloads, reuse templates, exercise delivery scenarios, and inspect notification interactions.
        """
        let alert = UIAlertController(title: "About Simulation", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Got it", style: .default))
        present(alert, animated: true)
    }
}

extension PushNotificationController: DebugSwiftFeatureCardCellDelegate {
    func debugSwiftFeatureCardCell(_ cell: DebugSwiftFeatureCardCell, didSetOn isOn: Bool) {
        if isOn {
            DebugSwift.PushNotification.enableSimulation()
        } else {
            DebugSwift.PushNotification.disableSimulation()
        }
        tableView.reloadData()
    }
}
