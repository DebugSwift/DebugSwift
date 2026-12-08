//
//  UILabel+.swift
//  DebugSwift
//
//  Created by Matheus Gois on 15/12/23.
//  Copyright © 2023 apple. All rights reserved.
//

import UIKit

extension UILabel {
    func setAttributedText(title: String, subtitle: String, scale: CGFloat) {
        let metrics = UIFontMetrics(forTextStyle: .body)
        let captionMetrics = UIFontMetrics(forTextStyle: .footnote)
        let titleAttributes: [NSAttributedString.Key: Any] = [
            .font: metrics.scaledFont(for: .systemFont(ofSize: 16 * scale))
        ]

        let subtitleAttributes: [NSAttributedString.Key: Any] = [
            .font: captionMetrics.scaledFont(for: .systemFont(ofSize: 12 * scale)),
            .foregroundColor: DebugSwiftTheme.Colors.secondaryText
        ]

        let attributedString = NSMutableAttributedString()

        // Title
        let titleAttributedString = NSAttributedString(string: title, attributes: titleAttributes)
        attributedString.append(titleAttributedString)

        // Line break
        attributedString.append(NSAttributedString(string: "\n"))

        // Subtitle
        let subtitleAttributedString = NSAttributedString(
            string: subtitle, attributes: subtitleAttributes
        )
        attributedString.append(subtitleAttributedString)

        attributedText = attributedString
        numberOfLines = 0
        adjustsFontForContentSizeCategory = true
    }
}
