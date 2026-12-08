//
//  UITableViewCell+.swift
//  DebugSwift
//
//  Created by Matheus Gois on 15/12/23.
//  Copyright © 2023 apple. All rights reserved.
//

import UIKit

extension UITableViewCell {
    func setup(
        title: String,
        subtitle: String? = nil,
        description: String? = nil,
        image: UIImage? = .named("chevron.right", default: "→"),
        scale: CGFloat = 1
    ) {
        // Remove subviews with tag 111
        subviews.filter { $0.tag == 111 }.forEach { $0.removeFromSuperview() }

        // Clean accessoryView
        accessoryView = nil

        // Configure textLabel
        textLabel?.text = title
        textLabel?.textColor = DebugSwiftTheme.Colors.primaryText
        textLabel?.numberOfLines = 0
        textLabel?.font = UIFontMetrics(forTextStyle: .body).scaledFont(
            for: .systemFont(ofSize: 16 * scale, weight: .regular)
        )
        textLabel?.adjustsFontForContentSizeCategory = true

        // Set attributed text if subtitle is provided
        if let subtitle, !subtitle.isEmpty {
            textLabel?.setAttributedText(title: title, subtitle: subtitle, scale: scale)
        }

        // Configure cell appearance
        backgroundColor = .clear
        selectionStyle = .none

        // Configure accessoryView
        if let image {
            let disclosureIndicator = UIImageView(image: image)
            disclosureIndicator.tintColor = DebugSwiftTheme.Colors.tertiaryText
            disclosureIndicator.isAccessibilityElement = false
            accessoryView = disclosureIndicator
        } else if let description {
            let label = UILabel()
            label.text = description
            label.textColor = DebugSwiftTheme.Colors.secondaryText
            label.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(
                for: .systemFont(ofSize: 13)
            )
            label.adjustsFontForContentSizeCategory = true
            label.numberOfLines = 2
            label.textAlignment = .right
            label.lineBreakMode = .byTruncatingTail
            label.widthAnchor.constraint(
                lessThanOrEqualToConstant: min(UIScreen.main.bounds.width * 0.38, 160)
            ).isActive = true
            label.accessibilityElementsHidden = true
            accessoryView = label
        } else {
            accessoryView = nil
        }

        accessibilityLabel = [title, subtitle, description]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: ", ")
        accessibilityTraits = image == nil && description != nil ? .staticText : .button
    }
}
