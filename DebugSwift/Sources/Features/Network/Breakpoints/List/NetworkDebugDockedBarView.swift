//
//  NetworkDebugDockedBarView.swift
//  DebugSwift
//
//  Created by Adjie Satryo Pamungkas on 18/12/26.
//

import UIKit

final class NetworkDebugDockedBarView: UIView {
    var onInspectTapped: (() -> Void)?

    private let topSeparator = UIView()
    private let dotView = UIView()
    private let titleLabel = UILabel()
    private let inspectButton = UIButton(type: .system)

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(pausedCount: Int, activePath: String) {
        let base = "\(pausedCount) Paused"
        titleLabel.text = activePath.isEmpty ? base : "\(base) · \(activePath)"
    }

    private func setup() {
        backgroundColor = DebugSwiftTheme.Colors.elevatedSurface
        accessibilityIdentifier = "DebugSwift.networkBreakpointDockedBar"

        topSeparator.translatesAutoresizingMaskIntoConstraints = false
        topSeparator.backgroundColor = DebugSwiftTheme.Colors.success.withAlphaComponent(0.45)

        dotView.translatesAutoresizingMaskIntoConstraints = false
        dotView.backgroundColor = DebugSwiftTheme.Colors.success
        dotView.layer.cornerRadius = 4

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(
            for: .monospacedSystemFont(ofSize: 12, weight: .semibold)
        )
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = DebugSwiftTheme.Colors.primaryText
        titleLabel.lineBreakMode = .byTruncatingMiddle

        inspectButton.translatesAutoresizingMaskIntoConstraints = false
        inspectButton.setTitle("Inspect", for: .normal)
        inspectButton.setTitleColor(.white, for: .normal)
        inspectButton.titleLabel?.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(
            for: .systemFont(ofSize: 13, weight: .semibold)
        )
        inspectButton.titleLabel?.adjustsFontForContentSizeCategory = true
        inspectButton.backgroundColor = DebugSwiftTheme.Colors.accent
        inspectButton.layer.cornerRadius = DebugSwiftTheme.Radius.small
        inspectButton.contentEdgeInsets = UIEdgeInsets(top: 8, left: 14, bottom: 8, right: 14)
        inspectButton.setContentHuggingPriority(.required, for: .horizontal)
        inspectButton.setContentCompressionResistancePriority(.required, for: .horizontal)
        inspectButton.addTarget(self, action: #selector(handleInspect), for: .touchUpInside)

        [topSeparator, dotView, titleLabel, inspectButton].forEach { addSubview($0) }

        NSLayoutConstraint.activate([
            heightAnchor.constraint(greaterThanOrEqualToConstant: 52),

            topSeparator.topAnchor.constraint(equalTo: topAnchor),
            topSeparator.leadingAnchor.constraint(equalTo: leadingAnchor),
            topSeparator.trailingAnchor.constraint(equalTo: trailingAnchor),
            topSeparator.heightAnchor.constraint(equalToConstant: 1),

            dotView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            dotView.centerYAnchor.constraint(equalTo: centerYAnchor),
            dotView.widthAnchor.constraint(equalToConstant: 8),
            dotView.heightAnchor.constraint(equalToConstant: 8),

            titleLabel.leadingAnchor.constraint(equalTo: dotView.trailingAnchor, constant: 10),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: inspectButton.leadingAnchor, constant: -12),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),

            inspectButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            inspectButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            inspectButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44)
        ])
    }

    @objc private func handleInspect() {
        onInspectTapped?()
    }
}
