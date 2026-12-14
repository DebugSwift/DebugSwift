//
//  Interface.Controller.swift
//  DebugSwift
//
//  Created by Matheus Gois on 14/12/23.
//  Copyright © 2023 apple. All rights reserved.
//

import UIKit

final class InterfaceViewController: BaseController, MainFeatureType {
    var controllerType: DebugSwiftFeature { .interface }

    private enum Section: Int, CaseIterable {
        case visualFeedback
        case appearance
        case inspectionTools

        var title: String {
            switch self {
            case .visualFeedback: return "Visual Feedback"
            case .appearance: return "Appearance"
            case .inspectionTools: return "Inspection Tools"
            }
        }

        var features: [Features] {
            switch self {
            case .visualFeedback:
                return [.colorize, .animations, .touches, .grid]
            case .appearance:
                return [.darkMode]
            case .inspectionTools:
                return [.measurement, .swiftUIRenderSettings, .docRecorder, .colorPalette, .screenshotStudio]
            }
        }
    }

    private let tableView: UITableView = {
        let tableView = UITableView(frame: .zero, style: .plain)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        return tableView
    }()

    private var visibleSections: [Section] {
        Section.allCases.filter { !features(in: $0).isEmpty }
    }

    private func features(in section: Section) -> [Features] {
        let availableFeatures = Features.allCasesWithPermissions
        return section.features.filter { availableFeatures.contains($0) }
    }

    private func feature(at indexPath: IndexPath) -> Features? {
        guard visibleSections.indices.contains(indexPath.section) else { return nil }
        let sectionFeatures = features(in: visibleSections[indexPath.section])
        guard sectionFeatures.indices.contains(indexPath.row) else { return nil }
        return sectionFeatures[indexPath.row]
    }

    override init() {
        super.init()
        setupTabBar()
        setupNotifications()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupTable()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        guard let selectedIndexPath = tableView.indexPathForSelectedRow else { return }
        tableView.deselectRow(at: selectedIndexPath, animated: animated)
    }

    private func setupNotifications() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(measurementStateChanged),
            name: MeasurementWindowManager.measurementStateChangedNotification,
            object: nil
        )
    }

    @objc private func measurementStateChanged() {
        DispatchQueue.main.async { [weak self] in
            self?.tableView.reloadData()
        }
    }

    func setupTable() {
        DebugSwiftTheme.apply(to: tableView)
        tableView.separatorStyle = .none
        tableView.estimatedRowHeight = 88
        tableView.estimatedSectionHeaderHeight = 40
        tableView.delegate = self
        tableView.dataSource = self

        tableView.register(
            DebugSwiftFeatureCardCell.self,
            forCellReuseIdentifier: DebugSwiftFeatureCardCell.identifier
        )

        view.backgroundColor = DebugSwiftTheme.Colors.canvas
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    func setupTabBar() {
        title = "Interface"
        tabBarItem = UITabBarItem(
            title: title,
            image: .named("square.grid.2x2"),
            tag: 3
        )
    }
}

extension InterfaceViewController: UITableViewDataSource, UITableViewDelegate {
    func numberOfSections(in _: UITableView) -> Int {
        visibleSections.count
    }

    func tableView(_: UITableView, numberOfRowsInSection section: Int) -> Int {
        guard visibleSections.indices.contains(section) else { return 0 }
        return features(in: visibleSections[section]).count
    }

    func tableView(_: UITableView, titleForHeaderInSection section: Int) -> String? {
        guard visibleSections.indices.contains(section) else { return nil }
        return visibleSections[section].title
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
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        guard let feature = feature(at: indexPath), let title = feature.title else {
            return UITableViewCell()
        }

        let cell = tableView.dequeueReusableCell(
            withIdentifier: DebugSwiftFeatureCardCell.identifier,
            for: indexPath
        ) as! DebugSwiftFeatureCardCell
        cell.tag = feature.rawValue
        cell.delegate = self
        cell.configure(
            title: title,
            subtitle: feature.subtitle,
            symbolName: feature.symbolName,
            symbolColor: feature.symbolColor,
            isOn: feature.isToggle ? feature.isOn : nil,
            accessibilityIdentifier: "DebugSwift.interface.\(feature.rawValue)"
        )
        return cell
    }

    func tableView(_: UITableView, heightForRowAt _: IndexPath) -> CGFloat {
        UITableView.automaticDimension
    }

    func tableView(_: UITableView, didSelectRowAt indexPath: IndexPath) {
        guard let feature = feature(at: indexPath) else { return }
        var controller: UIViewController?
        switch feature {
        case .grid:
            controller = InterfaceGridController()
        case .swiftUIRenderSettings:
            controller = InterfaceSwiftUIRenderController()
        case .docRecorder:
            controller = DocRecorderPanelController()
        case .colorPalette:
            controller = ColorPaletteController()
        case .screenshotStudio:
            controller = ScreenshotStudioController()
        default:
            break
        }
        if let controller {
            navigationController?.pushViewController(controller, animated: true)
        }
    }
}

extension InterfaceViewController: DebugSwiftFeatureCardCellDelegate {
    func debugSwiftFeatureCardCell(_ cell: DebugSwiftFeatureCardCell, didSetOn isOn: Bool) {
        guard let feature = Features(rawValue: cell.tag) else { return }
        switch feature {
        case .colorize:
            UserInterfaceToolkit.colorizedViewBordersEnabled = isOn

        case .animations:
            UserInterfaceToolkit.shared.slowAnimationsEnabled = isOn

        case .touches:
            UserInterfaceToolkit.shared.showingTouchesEnabled = isOn

        case .darkMode:
            UserInterfaceToolkit.shared.darkModeEnabled = isOn

        case .measurement:
            if isOn {
                DebugSwift.Measurement.activate()
            } else {
                DebugSwift.Measurement.deactivate()
            }

        default: break
        }
    }
}

extension InterfaceViewController {
    @MainActor
    enum Features: Int, CaseIterable {
        case colorize
        case animations
        case touches
        case grid
        case darkMode
        case measurement
        case swiftUIRenderSettings
        case docRecorder
        case colorPalette
        case screenshotStudio

        var title: String? {
            switch self {
            case .touches:
                return "Showing touches"
            case .grid:
                return "Grid overlay"
            case .colorize:
                return "Colorized view borders"
            case .animations:
                return "Slow animations"
            case .darkMode:
                return "Dark Mode"
            case .measurement:
                return "UI measurements"
            case .swiftUIRenderSettings:
                return "SwiftUI render tracking"
            case .docRecorder:
                return "Documentation Recorder"
            case .colorPalette:
                return "Color palette extractor"
            case .screenshotStudio:
                return "Screenshot Studio"
            }
        }

        var isOn: Bool {
            switch self {
            case .colorize:
                return UserInterfaceToolkit.colorizedViewBordersEnabled
            case .animations:
                return UserInterfaceToolkit.shared.slowAnimationsEnabled
            case .touches:
                return UserInterfaceToolkit.shared.showingTouchesEnabled
            case .darkMode:
                return UserInterfaceToolkit.shared.darkModeEnabled
            case .measurement:
                return DebugSwift.Measurement.isActive
            default:
                return false
            }
        }

        var subtitle: String {
            switch self {
            case .colorize:
                return "Outline nested views with color."
            case .animations:
                return "Inspect animation timing."
            case .touches:
                return "Show touch points in the app."
            case .grid:
                return "Tune grid size, opacity and color."
            case .darkMode:
                return "Match the app’s appearance."
            case .measurement:
                return "Measure on-screen spacing."
            case .swiftUIRenderSettings:
                return "Inspect SwiftUI render updates."
            case .docRecorder:
                return "Capture screens and interactions."
            case .colorPalette:
                return "Extract colors from the UI."
            case .screenshotStudio:
                return "Style app captures and export polished screenshots."
            }
        }

        var isToggle: Bool {
            switch self {
            case .colorize, .animations, .touches, .darkMode, .measurement:
                return true
            case .grid, .swiftUIRenderSettings, .docRecorder, .colorPalette, .screenshotStudio:
                return false
            }
        }

        var symbolName: String {
            switch self {
            case .colorize: return "square.dashed"
            case .animations: return "tortoise.fill"
            case .touches: return "hand.tap"
            case .grid: return "square.grid.3x3"
            case .darkMode: return "moon.fill"
            case .measurement: return "ruler"
            case .swiftUIRenderSettings: return "arrow.triangle.2.circlepath"
            case .docRecorder: return "record.circle"
            case .colorPalette: return "eyedropper"
            case .screenshotStudio: return "rectangle.on.rectangle.angled"
            }
        }

        var symbolColor: UIColor {
            switch self {
            case .colorize: return DebugSwiftTheme.Colors.accent
            case .animations: return DebugSwiftTheme.Colors.warning
            case .touches: return DebugSwiftTheme.Colors.success
            case .grid: return DebugSwiftTheme.Colors.cyan
            case .darkMode: return .systemIndigo
            case .measurement: return .systemYellow
            case .swiftUIRenderSettings: return .systemPurple
            case .docRecorder: return .systemPink
            case .colorPalette: return .systemTeal
            case .screenshotStudio: return .systemOrange
            }
        }

        static var allCasesWithPermissions: [Features] {
            var cases = Features.allCases
            if DebugSwift.App.shared.disableMethods.contains(.views) {
                cases.removeAll(where: { $0 == .colorize || $0 == .touches })
            }

            if DebugSwift.App.shared.disableMethods.contains(.swiftUIRender) {
                cases.removeAll(where: { $0 == .swiftUIRenderSettings })
            }

            // Hide SwiftUI render tracking if beta features are not enabled
            if !FeatureHandling.enabledBetaFeatures.contains(.swiftUIRenderTracking) {
                cases.removeAll(where: { $0 == .swiftUIRenderSettings })
            }

            return cases
        }
    }
}
