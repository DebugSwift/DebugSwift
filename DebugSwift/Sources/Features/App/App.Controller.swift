//
//  App.Controller.swift
//  DebugSwift
//
//  Created by Matheus Gois on 14/12/23.
//  Copyright © 2023 apple. All rights reserved.
//

import UIKit

final class AppViewController: BaseController, MainFeatureType {
    var controllerType: DebugSwiftFeature { .app }

    private struct CardContent {
        let title: String
        let subtitle: String
        let symbolName: String
        let symbolColor: UIColor
        let accessibilityIdentifier: String
    }

    private let tableView: UITableView = {
        let tableView = UITableView(frame: .zero, style: .plain)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        return tableView
    }()

    private let viewModel = AppViewModel()

    override init() {
        super.init()
        setup()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupTable()
        let share = UIBarButtonItem(barButtonSystemItem: .action, target: self, action: #selector(shareDiagnostics))
        share.accessibilityLabel = "Share Diagnostics"
        share.accessibilityIdentifier = "DebugSwift.app.shareDiagnostics"
        navigationItem.rightBarButtonItem = share
    }

    @objc private func shareDiagnostics() {
        navigationController?.pushViewController(DiagnosticsViewController(), animated: true)
    }

    func setupTable() {
        DebugSwiftTheme.apply(to: tableView)
        tableView.separatorStyle = .none
        tableView.estimatedRowHeight = 88
        tableView.delegate = self
        tableView.dataSource = self

        tableView.register(
            DebugSwiftFeatureCardCell.self,
            forCellReuseIdentifier: DebugSwiftFeatureCardCell.identifier
        )

        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    func setup() {
        title = "App"
        tabBarItem = UITabBarItem(
            title: title,
            image: .named("app"),
            tag: 4
        )
    }
    
}

extension AppViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch Sections(rawValue: section) {
        case .overview:
            return 1
        case .customData:
            return viewModel.customInfos.count
        case .actions:
            return ActionInfo.allCasesWithPermission.count
        case .customAction:
            return viewModel.customActions.count
        case nil:
            return .zero
        }
    }

    func numberOfSections(in _: UITableView) -> Int {
        Sections.allCases.count
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        guard let content = cardContent(at: indexPath) else { return UITableViewCell() }
        let cell = tableView.dequeueReusableCell(
            withIdentifier: DebugSwiftFeatureCardCell.identifier,
            for: indexPath
        ) as! DebugSwiftFeatureCardCell
        cell.configure(
            title: content.title,
            subtitle: content.subtitle,
            symbolName: content.symbolName,
            symbolColor: content.symbolColor,
            isOn: nil,
            accessibilityIdentifier: content.accessibilityIdentifier
        )
        return cell
    }

    private func cardContent(at indexPath: IndexPath) -> CardContent? {
        switch Sections(rawValue: indexPath.section) {
        case .overview:
            return CardContent(
                title: "Device Info",
                subtitle: "App, device, display and runtime details",
                symbolName: "iphone",
                symbolColor: .systemBlue,
                accessibilityIdentifier: "DebugSwift.app.deviceInfo"
            )
        case .actions:
            guard ActionInfo.allCasesWithPermission.indices.contains(indexPath.row) else { return nil }
            let action = ActionInfo.allCasesWithPermission[indexPath.row]
            return CardContent(
                title: action.title,
                subtitle: action.subtitle,
                symbolName: action.symbolName,
                symbolColor: action.symbolColor,
                accessibilityIdentifier: "DebugSwift.app.action.\(action.rawValue)"
            )
        case .customData:
            guard viewModel.customInfos.indices.contains(indexPath.row) else { return nil }
            let info = viewModel.customInfos[indexPath.row]
            return CardContent(
                title: info.title,
                subtitle: "\(info.infos.count) custom values to inspect.",
                symbolName: "square.stack.3d.up.fill",
                symbolColor: DebugSwiftTheme.Colors.cyan,
                accessibilityIdentifier: "DebugSwift.app.customData.\(indexPath.row)"
            )
        case .customAction:
            guard viewModel.customActions.indices.contains(indexPath.row) else { return nil }
            let action = viewModel.customActions[indexPath.row]
            return CardContent(
                title: action.title,
                subtitle: "\(action.actions.count) custom actions.",
                symbolName: "bolt.fill",
                symbolColor: .systemOrange,
                accessibilityIdentifier: "DebugSwift.app.customAction.\(indexPath.row)"
            )
        case nil:
            return nil
        }
    }

    func tableView(_: UITableView, titleForHeaderInSection section: Int) -> String? {
        viewModel.getTitle(for: section)
    }

    func tableView(_: UITableView, heightForRowAt _: IndexPath) -> CGFloat {
        UITableView.automaticDimension
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        
        switch Sections(rawValue: indexPath.section) {
        case .overview:
            navigationController?.pushViewController(DeviceInfoViewController(), animated: true)
            
        case .customData:
            let data = viewModel.customInfos[indexPath.row]
            let viewModel = AppCustomInfoViewModel(data: data)
            let controller = ResourcesGenericController(viewModel: viewModel)
            navigationController?.pushViewController(controller, animated: true)

        case .customAction:
            let data = viewModel.customActions[indexPath.row]
            let viewModel = AppCustomActionViewModel(data: data)
            let controller = ResourcesGenericController(viewModel: viewModel)
            navigationController?.pushViewController(controller, animated: true)

        case .actions:
            switch ActionInfo.allCasesWithPermission[indexPath.row] {
            case .console:
                navigationController?.pushViewController(ConsoleTabbedViewController(), animated: true)
            case .location:
                let controller = LocationViewController()
                navigationController?.pushViewController(controller, animated: true)
            case .crash:
                let controller = CrashViewController()
                navigationController?.pushViewController(controller, animated: true)
            case .loadedLibraries:
                let controller = LoadedLibrariesViewController()
                navigationController?.pushViewController(controller, animated: true)
            case .pushNotifications:
                let controller = PushNotificationController()
                navigationController?.pushViewController(controller, animated: true)
            case .deepLink:
                let controller = DeepLinkViewController()
                navigationController?.pushViewController(controller, animated: true)
            case .eventTimeline:
                let controller = EventTimelineViewController()
                navigationController?.pushViewController(controller, animated: true)
            case .agentDebugLog:
                let controller = AgentDebugLogViewController()
                navigationController?.pushViewController(controller, animated: true)
            }
        default:
            break
        }
    }
    
}

extension AppViewController {
    enum Sections: Int, CaseIterable {
        case overview
        case actions
        case customData
        case customAction

        var title: String? {
            switch self {
            case .overview:
                return "Overview"
            case .actions:
                return "Actions"
            case .customData:
                return "Custom Data"
            case .customAction:
                return "Custom Actions"
            }
        }
    }
}

extension AppViewController {
    enum ActionInfo: Int, CaseIterable {
        case crash
        case console
        case location
        case loadedLibraries
        case pushNotifications
        case deepLink
        case eventTimeline
        case agentDebugLog

        var title: String {
            switch self {
            case .location:
                return "Simulated location"
            case .console:
                return "Console"
            case .crash:
                return "Crashes"
            case .loadedLibraries:
                return "Loaded Libraries"
            case .pushNotifications:
                return "Push Notifications"
            case .deepLink:
                return "Deep Links"
            case .eventTimeline:
                return "Event Timeline"
            case .agentDebugLog:
                return "Agent Debug Log"
            }
        }

        var subtitle: String {
            switch self {
            case .crash: return "Inspect captured crashes and stack traces."
            case .console: return "Browse Prints, NSLog and OSLog output."
            case .location: return "Choose a simulated device location."
            case .loadedLibraries: return "Review libraries loaded by the app."
            case .pushNotifications: return "Send and inspect test notifications."
            case .deepLink: return "Open or test app links."
            case .eventTimeline: return "Review recent app events."
            case .agentDebugLog: return "Inspect DebugSwift agent diagnostics."
            }
        }

        var symbolName: String {
            switch self {
            case .crash: return "exclamationmark.triangle.fill"
            case .console: return "text.alignleft"
            case .location: return "location.fill"
            case .loadedLibraries: return "shippingbox.fill"
            case .pushNotifications: return "bell.badge.fill"
            case .deepLink: return "link"
            case .eventTimeline: return "clock.arrow.circlepath"
            case .agentDebugLog: return "doc.text.magnifyingglass"
            }
        }

        var symbolColor: UIColor {
            switch self {
            case .crash: return .systemRed
            case .console: return .systemBlue
            case .location: return .systemGreen
            case .loadedLibraries: return .systemPurple
            case .pushNotifications: return .systemOrange
            case .deepLink: return .systemIndigo
            case .eventTimeline: return DebugSwiftTheme.Colors.cyan
            case .agentDebugLog: return .systemPink
            }
        }

        @MainActor
        static var allCasesWithPermission: [ActionInfo] {
            var actions = ActionInfo.allCases
            let disabledActions = DebugSwift.App.shared.disableMethods

            if disabledActions.contains(.crashManager) {
                actions.removeAll(where: { $0 == .crash })
            }

            if disabledActions.contains(.location) {
                actions.removeAll(where: { $0 == .location })
            }

            if disabledActions.contains(.console) {
                // Unified OSLog is available independently of Print/NSLog capture on iOS 15+.
                if #unavailable(iOS 15.0) {
                    actions.removeAll(where: { $0 == .console })
                }
            }

            if disabledActions.contains(.pushNotifications) {
                actions.removeAll(where: { $0 == .pushNotifications })
            }

            if !FeatureHandling.enabledBetaFeatures.contains(.agentDebugLog) {
                actions.removeAll(where: { $0 == .agentDebugLog })
            }

            return actions
        }
    }
}
