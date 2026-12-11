//
//  DebugSwiftMessageStateView.swift
//  DebugSwift
//

import UIKit

final class DebugSwiftMessageStateView: UIView {
    private let iconView = UIImageView()
    private let titleLabel = UILabel()
    private let messageLabel = UILabel()
    private let stackView = UIStackView()

    init(symbol: String, title: String, message: String) {
        super.init(frame: .zero)
        configure(symbol: symbol, title: title, message: message)
        setupLayout()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(symbol: String, title: String, message: String) {
        iconView.image = UIImage(
            systemName: symbol,
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 30, weight: .regular)
        )
        titleLabel.text = title
        messageLabel.text = message
        accessibilityLabel = [title, message].filter { !$0.isEmpty }.joined(separator: ". ")
    }

    private func setupLayout() {
        backgroundColor = .clear
        autoresizingMask = [.flexibleWidth, .flexibleHeight]

        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.tintColor = DebugSwiftTheme.Colors.secondaryText
        iconView.contentMode = .scaleAspectFit
        iconView.isAccessibilityElement = false

        DebugSwiftTheme.apply(to: titleLabel, textStyle: .headline)
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 0
        titleLabel.isAccessibilityElement = false

        DebugSwiftTheme.apply(
            to: messageLabel,
            textStyle: .subheadline,
            color: DebugSwiftTheme.Colors.secondaryText
        )
        messageLabel.textAlignment = .center
        messageLabel.numberOfLines = 0
        messageLabel.isAccessibilityElement = false

        stackView.translatesAutoresizingMaskIntoConstraints = false
        stackView.axis = .vertical
        stackView.alignment = .center
        stackView.spacing = DebugSwiftTheme.Spacing.medium
        stackView.addArrangedSubview(iconView)
        stackView.addArrangedSubview(titleLabel)
        stackView.addArrangedSubview(messageLabel)

        addSubview(stackView)
        let centerYConstraint = stackView.centerYAnchor.constraint(
            equalTo: safeAreaLayoutGuide.centerYAnchor
        )
        centerYConstraint.priority = .defaultHigh

        let trailingConstraint = stackView.trailingAnchor.constraint(
            equalTo: safeAreaLayoutGuide.trailingAnchor,
            constant: -DebugSwiftTheme.Spacing.xLarge
        )
        trailingConstraint.priority = UILayoutPriority(999)

        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 36),
            iconView.heightAnchor.constraint(equalToConstant: 36),
            titleLabel.widthAnchor.constraint(equalTo: stackView.widthAnchor),
            messageLabel.widthAnchor.constraint(equalTo: stackView.widthAnchor),
            centerYConstraint,
            stackView.topAnchor.constraint(
                greaterThanOrEqualTo: safeAreaLayoutGuide.topAnchor,
                constant: DebugSwiftTheme.Spacing.large
            ),
            stackView.bottomAnchor.constraint(
                lessThanOrEqualTo: safeAreaLayoutGuide.bottomAnchor,
                constant: -DebugSwiftTheme.Spacing.large
            ),
            stackView.leadingAnchor.constraint(
                equalTo: safeAreaLayoutGuide.leadingAnchor,
                constant: DebugSwiftTheme.Spacing.xLarge
            ),
            trailingConstraint
        ])

        isAccessibilityElement = true
        accessibilityTraits = .staticText
        accessibilityIdentifier = "DebugSwift.messageState"
    }
}
