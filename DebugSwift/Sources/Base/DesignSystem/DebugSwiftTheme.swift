//
//  DebugSwiftTheme.swift
//  DebugSwift
//

import UIKit

@MainActor
enum DebugSwiftTheme {
    enum Colors {
        static let canvas = UIColor.black
        static let primaryText = UIColor.label
        static let secondaryText = UIColor.secondaryLabel
        static let tertiaryText = UIColor.tertiaryLabel
        static let accent = UIColor.systemBlue
        static var cyan: UIColor {
            if #available(iOS 15.0, *) {
                return .systemCyan
            }
            return .systemTeal
        }
        static let success = UIColor.systemGreen
        static let warning = UIColor.systemOrange
        static let danger = UIColor.systemRed
        static let interactiveSurface = UIColor.systemBlue.withAlphaComponent(0.14)

        static let surface = UIColor { traits in
            UIColor(white: traits.accessibilityContrast == .high ? 0.13 : 0.08, alpha: 1)
        }

        static let elevatedSurface = UIColor { traits in
            UIColor(white: traits.accessibilityContrast == .high ? 0.18 : 0.12, alpha: 1)
        }

        static let separator = UIColor { traits in
            UIColor.white.withAlphaComponent(traits.accessibilityContrast == .high ? 0.36 : 0.14)
        }
    }

    enum Spacing {
        static let xSmall: CGFloat = 4
        static let small: CGFloat = 8
        static let medium: CGFloat = 12
        static let large: CGFloat = 16
        static let xLarge: CGFloat = 24
        static let xxLarge: CGFloat = 32
    }

    enum Radius {
        static let small: CGFloat = 8
        static let medium: CGFloat = 12
        static let large: CGFloat = 16
        static let pill: CGFloat = 22
    }

    enum Typography {
        static var title: UIFont { UIFont.preferredFont(forTextStyle: .title2) }
        static var headline: UIFont { UIFont.preferredFont(forTextStyle: .headline) }
        static var body: UIFont { UIFont.preferredFont(forTextStyle: .body) }
        static var callout: UIFont { UIFont.preferredFont(forTextStyle: .callout) }
        static var caption: UIFont { UIFont.preferredFont(forTextStyle: .caption1) }
        static var footnote: UIFont { UIFont.preferredFont(forTextStyle: .footnote) }
    }

    static func apply(to tabBar: UITabBar, backgroundColor: UIColor = Colors.surface) {
        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = backgroundColor
        appearance.shadowColor = .clear

        let normalAttributes: [NSAttributedString.Key: Any] = [
            .foregroundColor: Colors.secondaryText
        ]
        let selectedAttributes: [NSAttributedString.Key: Any] = [
            .foregroundColor: Colors.primaryText
        ]

        [
            appearance.stackedLayoutAppearance,
            appearance.inlineLayoutAppearance,
            appearance.compactInlineLayoutAppearance
        ].forEach { itemAppearance in
            itemAppearance.normal.iconColor = Colors.secondaryText
            itemAppearance.normal.titleTextAttributes = normalAttributes
            itemAppearance.selected.iconColor = Colors.primaryText
            itemAppearance.selected.titleTextAttributes = selectedAttributes
        }

        tabBar.standardAppearance = appearance
        tabBar.isTranslucent = false
        if #available(iOS 15.0, *) {
            tabBar.scrollEdgeAppearance = appearance
        }
        tabBar.tintColor = Colors.primaryText
        tabBar.unselectedItemTintColor = Colors.secondaryText
    }

    static func apply(to navigationBar: UINavigationBar, backgroundColor: UIColor = Colors.canvas) {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = backgroundColor
        appearance.shadowColor = .clear
        appearance.titleTextAttributes = [.foregroundColor: Colors.primaryText]
        appearance.largeTitleTextAttributes = [.foregroundColor: Colors.primaryText]

        navigationBar.standardAppearance = appearance
        navigationBar.scrollEdgeAppearance = appearance
        navigationBar.compactAppearance = appearance
        if #available(iOS 15.0, *) {
            navigationBar.compactScrollEdgeAppearance = appearance
        }
        navigationBar.shadowImage = UIImage()
        navigationBar.tintColor = Colors.accent
    }

    static func apply(to tableView: UITableView) {
        tableView.backgroundColor = Colors.canvas
        tableView.separatorColor = Colors.separator
        tableView.separatorInset = UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 16)
        tableView.sectionIndexColor = Colors.accent
        tableView.keyboardDismissMode = .interactive
        tableView.showsVerticalScrollIndicator = false
        if #available(iOS 15.0, *) {
            tableView.sectionHeaderTopPadding = Spacing.small
        }
    }

    static func apply(to segmentedControl: UISegmentedControl) {
        segmentedControl.backgroundColor = Colors.surface
        segmentedControl.selectedSegmentTintColor = Colors.accent
        segmentedControl.setTitleTextAttributes(
            [.foregroundColor: Colors.secondaryText],
            for: .normal
        )
        segmentedControl.setTitleTextAttributes(
            [.foregroundColor: Colors.primaryText],
            for: .selected
        )
    }

    static func apply(
        to label: UILabel,
        textStyle: UIFont.TextStyle,
        color: UIColor = Colors.primaryText
    ) {
        label.font = UIFont.preferredFont(forTextStyle: textStyle)
        label.adjustsFontForContentSizeCategory = true
        label.textColor = color
    }
}
