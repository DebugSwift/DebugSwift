//
//  NetworkBreakpointRuleCell.swift
//  DebugSwift
//
//  Created by Adjie Satryo Pamungkas on 18/12/26.
//

import UIKit

final class NetworkBreakpointRuleCell: UITableViewCell {
    static let reuseIdentifier = "NetworkBreakpointRuleCell"

    private let ribbonButton = UIButton(type: .custom)
    private let patternLabel = UILabel()
    private let metadataLabel = UILabel()
    private let hitsLabel = UILabel()
    private var onToggle: (() -> Void)?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setup()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        onToggle = nil
        patternLabel.attributedText = nil
        metadataLabel.attributedText = nil
        hitsLabel.text = nil
    }

    func configure(rule: NetworkBreakpointRule, isGlobalEnabled: Bool, onToggle: @escaping () -> Void) {
        self.onToggle = onToggle
        let ribbonState: BreakpointRibbonState = !isGlobalEnabled
            ? .muted
            : (rule.isEnabled ? .active : .disabled)
        ribbonButton.setImage(ribbonState.iconImage(), for: .normal)
        ribbonButton.accessibilityValue = rule.isEnabled ? "Enabled" : "Disabled"

        patternLabel.attributedText = formattedPattern(
            rule.urlPattern,
            isActive: isGlobalEnabled && rule.isEnabled
        )
        metadataLabel.attributedText = formattedMetadata(rule: rule)
        hitsLabel.text = rule.hitCount > 0 ? "\(rule.hitCount) hits" : nil
    }

    private func setup() {
        backgroundColor = .black
        contentView.backgroundColor = .black
        selectionStyle = .none
        accessoryType = .disclosureIndicator

        ribbonButton.translatesAutoresizingMaskIntoConstraints = false
        ribbonButton.accessibilityLabel = "Toggle Breakpoint Rule"
        ribbonButton.addTarget(self, action: #selector(handleToggle), for: .touchUpInside)

        patternLabel.translatesAutoresizingMaskIntoConstraints = false
        patternLabel.font = UIFontMetrics(forTextStyle: .subheadline).scaledFont(
            for: .monospacedSystemFont(ofSize: 13, weight: .medium)
        )
        patternLabel.adjustsFontForContentSizeCategory = true
        patternLabel.numberOfLines = 2
        patternLabel.lineBreakMode = .byTruncatingMiddle

        metadataLabel.translatesAutoresizingMaskIntoConstraints = false
        metadataLabel.font = UIFontMetrics(forTextStyle: .caption1).scaledFont(
            for: .monospacedSystemFont(ofSize: 11, weight: .semibold)
        )
        metadataLabel.adjustsFontForContentSizeCategory = true
        metadataLabel.numberOfLines = 1

        hitsLabel.translatesAutoresizingMaskIntoConstraints = false
        hitsLabel.font = UIFontMetrics(forTextStyle: .caption2).scaledFont(
            for: .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        )
        hitsLabel.adjustsFontForContentSizeCategory = true
        hitsLabel.textColor = DebugSwiftTheme.Colors.secondaryText
        hitsLabel.setContentHuggingPriority(.required, for: .horizontal)
        hitsLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

        [ribbonButton, patternLabel, metadataLabel, hitsLabel].forEach { contentView.addSubview($0) }

        NSLayoutConstraint.activate([
            ribbonButton.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 6),
            ribbonButton.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            ribbonButton.widthAnchor.constraint(equalToConstant: 44),
            ribbonButton.heightAnchor.constraint(equalToConstant: 44),

            patternLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 10),
            patternLabel.leadingAnchor.constraint(equalTo: ribbonButton.trailingAnchor, constant: 4),
            patternLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -8),

            metadataLabel.topAnchor.constraint(equalTo: patternLabel.bottomAnchor, constant: 4),
            metadataLabel.leadingAnchor.constraint(equalTo: patternLabel.leadingAnchor),
            metadataLabel.trailingAnchor.constraint(lessThanOrEqualTo: hitsLabel.leadingAnchor, constant: -8),
            metadataLabel.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -10),

            hitsLabel.centerYAnchor.constraint(equalTo: metadataLabel.centerYAnchor),
            hitsLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -8)
        ])
    }

    private func formattedPattern(_ pattern: String, isActive: Bool) -> NSAttributedString {
        let baseColor = isActive ? DebugSwiftTheme.Colors.primaryText : DebugSwiftTheme.Colors.secondaryText
        let result = NSMutableAttributedString(
            string: pattern,
            attributes: [
                .foregroundColor: baseColor,
                .strikethroughStyle: isActive ? 0 : NSUnderlineStyle.single.rawValue
            ]
        )

        if isActive {
            for (index, char) in pattern.enumerated() where char == "*" || char == "?" {
                result.addAttribute(
                    .foregroundColor,
                    value: DebugSwiftTheme.Colors.cyan,
                    range: NSRange(location: index, length: 1)
                )
            }
        }
        return result
    }

    private func formattedMetadata(rule: NetworkBreakpointRule) -> NSAttributedString {
        let result = NSMutableAttributedString()
        let separator = NSAttributedString(
            string: " · ",
            attributes: [.foregroundColor: DebugSwiftTheme.Colors.tertiaryText]
        )

        let methodText = rule.httpMethod?.rawValue ?? "ANY"
        result.append(NSAttributedString(
            string: methodText,
            attributes: [.foregroundColor: DebugSwiftTheme.Colors.accent]
        ))

        if rule.breakOnRequest {
            result.append(separator)
            result.append(NSAttributedString(
                string: "REQ",
                attributes: [.foregroundColor: DebugSwiftTheme.Colors.warning]
            ))
        }

        if rule.breakOnResponse {
            result.append(separator)
            result.append(NSAttributedString(
                string: "RES",
                attributes: [.foregroundColor: DebugSwiftTheme.Colors.cyan]
            ))
        }

        return result
    }

    @objc private func handleToggle() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        onToggle?()
    }
}
