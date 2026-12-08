//
//  Resources.Controller.swift
//  DebugSwift
//
//  Created by Matheus Gois on 14/12/23.
//  Copyright © 2023 apple. All rights reserved.
//

import UIKit

final class ResourcesViewController: BaseController, MainFeatureType {
    private enum Item: CaseIterable {
        case fileManager
        case userDefaults
        case keychain
        case persistentData
        case coreData
        case swiftData
        case httpCookies
        case database
        case securityAudit

        var localized: String {
            switch self {
            case .fileManager:
                "Files"
            case .userDefaults:
                "User Defaults"
            case .keychain:
                "Keychain"
            case .persistentData:
                "Persistent Data"
            case .coreData:
                "Core Data"
            case .swiftData:
                "SwiftData Browser"
            case .httpCookies:
                "HTTP Cookies"
            case .database:
                "Database Browser"
            case .securityAudit:
                "Security Audit"
            }
        }

        var presentation: Presentation {
            switch self {
            case .fileManager:
                Presentation(
                    subtitle: "Browse app files and directories.",
                    symbolName: "folder.fill",
                    symbolColor: .systemBlue,
                    accessibilityKey: "files"
                )
            case .userDefaults:
                Presentation(
                    subtitle: "Inspect and edit stored preferences.",
                    symbolName: "slider.horizontal.3",
                    symbolColor: .systemOrange,
                    accessibilityKey: "userDefaults"
                )
            case .keychain:
                Presentation(
                    subtitle: "Review items stored in Keychain.",
                    symbolName: "key.fill",
                    symbolColor: .systemPurple,
                    accessibilityKey: "keychain"
                )
            case .persistentData:
                Presentation(
                    subtitle: "Explore app persistence stores.",
                    symbolName: "externaldrive.fill",
                    symbolColor: .systemGreen,
                    accessibilityKey: "persistentData"
                )
            case .coreData:
                Presentation(
                    subtitle: "Browse Core Data entities and records.",
                    symbolName: "square.stack.3d.up.fill",
                    symbolColor: .systemIndigo,
                    accessibilityKey: "coreData"
                )
            case .swiftData:
                Presentation(
                    subtitle: "Browse SwiftData models and records.",
                    symbolName: "shippingbox.fill",
                    symbolColor: DebugSwiftTheme.Colors.cyan,
                    accessibilityKey: "swiftData"
                )
            case .httpCookies:
                Presentation(
                    subtitle: "Inspect cookies used by web requests.",
                    symbolName: "globe",
                    symbolColor: .systemTeal,
                    accessibilityKey: "httpCookies"
                )
            case .database:
                Presentation(
                    subtitle: "Inspect SQLite databases and tables.",
                    symbolName: "tablecells",
                    symbolColor: .systemYellow,
                    accessibilityKey: "database"
                )
            case .securityAudit:
                Presentation(
                    subtitle: "Review sensitive data and app settings.",
                    symbolName: "checkmark.shield.fill",
                    symbolColor: .systemRed,
                    accessibilityKey: "securityAudit"
                )
            }
        }

        struct Presentation {
            let subtitle: String
            let symbolName: String
            let symbolColor: UIColor
            let accessibilityKey: String
        }
    }

    var controllerType: DebugSwiftFeature { .resources }

    private let tableView: UITableView = {
        let tableView = UITableView(frame: .zero, style: .plain)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        return tableView
    }()

    private let items: [Item] = [
        .fileManager,
        .userDefaults,
        .keychain,
        .persistentData,
        .httpCookies,
        .coreData,
        .swiftData,
        .database,
        .securityAudit
    ]

    override init() {
        super.init()
        setupTabBar()
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        setupTable()
    }

    func setupTable() {
        DebugSwiftTheme.apply(to: tableView)
        tableView.separatorStyle = .none
        tableView.estimatedRowHeight = 88
        tableView.contentInset.bottom = DebugSwiftTheme.Spacing.xLarge
        tableView.verticalScrollIndicatorInsets.bottom = DebugSwiftTheme.Spacing.xLarge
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

    func setupTabBar() {
        title = "Resources"
        tabBarItem = UITabBarItem(
            title: title,
            image: .named("filemenu.and.selection"),
            tag: 2
        )
    }
}

extension ResourcesViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int {
        items.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let item = items[indexPath.row]
        let presentation = item.presentation
        let cell = tableView.dequeueReusableCell(
            withIdentifier: DebugSwiftFeatureCardCell.identifier,
            for: indexPath
        ) as! DebugSwiftFeatureCardCell
        cell.configure(
            title: item.localized,
            subtitle: presentation.subtitle,
            symbolName: presentation.symbolName,
            symbolColor: presentation.symbolColor,
            isOn: nil,
            accessibilityIdentifier: "DebugSwift.resources.\(presentation.accessibilityKey)"
        )
        return cell
    }

    func tableView(_: UITableView, heightForRowAt _: IndexPath) -> CGFloat {
        UITableView.automaticDimension
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: false)
        var controller: UIViewController?
        switch items[indexPath.row] {
        case .fileManager:
            // Handle "File" selection
            controller = ResourcesFilesViewController()
        case .userDefaults:
            let viewModel = ResourcesUserDefaultsViewModel()
            let genericController = ResourcesGenericController(viewModel: viewModel)
            genericController.addDefaultsDiffButton()
            controller = genericController
        case .keychain:
            let viewModel = ResourcesKeychainViewModel()
            controller = ResourcesGenericController(viewModel: viewModel)
        case .persistentData:
            controller = ResourcesTabbedController()
        case .coreData:
            controller = CoreDataBrowserViewController()
        case .swiftData:
            if #available(iOS 17.0, *) {
                controller = SwiftDataBrowserViewController()
            } else {
                let alert = UIAlertController(
                    title: "SwiftData Unavailable",
                    message: "SwiftData Browser requires iOS 17.0 or newer.",
                    preferredStyle: .alert
                )
                alert.addAction(UIAlertAction(title: "OK", style: .default))
                present(alert, animated: true)
            }

        case .httpCookies:
            let viewModel = ResourcesHTTPCookiesViewModel()
            controller = ResourcesGenericController(viewModel: viewModel)
        case .database:
            controller = DatabaseBrowserViewController()
        case .securityAudit:
            controller = SecurityAuditViewController()
        }
        if let controller {
            navigationController?.pushViewController(controller, animated: true)
        }
    }
}
