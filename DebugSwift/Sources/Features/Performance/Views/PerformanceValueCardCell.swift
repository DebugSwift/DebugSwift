import UIKit

@MainActor
final class PerformanceValueCardCell: UITableViewCell {
    static let identifier = "PerformanceValueCardCell"

    private let cardView = UIView()
    private let iconContainer = UIView()
    private let iconView = UIImageView()
    private let titleLabel = UILabel()
    private let valueLabel = UILabel()
    private let disclosureView = UIImageView()
    private let trailingStack = UIStackView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupViews()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(
        title: String,
        value: String,
        symbolName: String,
        tintColor: UIColor,
        valueColor: UIColor = DebugSwiftTheme.Colors.secondaryText,
        accessibilityIdentifier: String,
        disclosureSymbolName: String? = nil,
        accessibilityHint: String? = nil
    ) {
        titleLabel.text = title
        valueLabel.text = value
        valueLabel.textColor = valueColor
        iconView.image = UIImage(systemName: symbolName)
        iconView.tintColor = tintColor
        iconContainer.backgroundColor = tintColor.withAlphaComponent(0.14)
        disclosureView.image = disclosureSymbolName.flatMap { UIImage(systemName: $0) }
        disclosureView.isHidden = disclosureSymbolName == nil
        self.accessibilityIdentifier = accessibilityIdentifier
        accessibilityLabel = title
        accessibilityValue = value
        self.accessibilityHint = accessibilityHint
    }

    private func setupViews() {
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        selectionStyle = .none
        isAccessibilityElement = true

        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.backgroundColor = DebugSwiftTheme.Colors.surface
        cardView.layer.cornerRadius = DebugSwiftTheme.Radius.medium
        cardView.layer.cornerCurve = .continuous
        cardView.layer.borderWidth = 1
        cardView.layer.borderColor = DebugSwiftTheme.Colors.separator
            .resolvedColor(with: traitCollection)
            .cgColor

        iconContainer.translatesAutoresizingMaskIntoConstraints = false
        iconContainer.layer.cornerRadius = DebugSwiftTheme.Radius.small
        iconContainer.layer.cornerCurve = .continuous
        iconContainer.isAccessibilityElement = false

        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.contentMode = .scaleAspectFit
        iconView.isAccessibilityElement = false

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = UIFontMetrics(forTextStyle: .body).scaledFont(
            for: .systemFont(ofSize: 15, weight: .medium)
        )
        titleLabel.textColor = DebugSwiftTheme.Colors.primaryText
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.numberOfLines = 0
        titleLabel.isAccessibilityElement = false

        valueLabel.translatesAutoresizingMaskIntoConstraints = false
        valueLabel.font = UIFontMetrics(forTextStyle: .body).scaledFont(
            for: .monospacedDigitSystemFont(ofSize: 15, weight: .medium)
        )
        valueLabel.textAlignment = .right
        valueLabel.adjustsFontForContentSizeCategory = true
        valueLabel.numberOfLines = 1
        valueLabel.setContentHuggingPriority(.required, for: .horizontal)
        valueLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        valueLabel.isAccessibilityElement = false

        disclosureView.translatesAutoresizingMaskIntoConstraints = false
        disclosureView.contentMode = .scaleAspectFit
        disclosureView.tintColor = DebugSwiftTheme.Colors.secondaryText
        disclosureView.isAccessibilityElement = false

        trailingStack.translatesAutoresizingMaskIntoConstraints = false
        trailingStack.axis = .horizontal
        trailingStack.alignment = .center
        trailingStack.spacing = DebugSwiftTheme.Spacing.small
        trailingStack.addArrangedSubview(valueLabel)
        trailingStack.addArrangedSubview(disclosureView)
        trailingStack.setContentHuggingPriority(.required, for: .horizontal)
        trailingStack.setContentCompressionResistancePriority(.required, for: .horizontal)

        contentView.addSubview(cardView)
        cardView.addSubview(iconContainer)
        iconContainer.addSubview(iconView)
        cardView.addSubview(titleLabel)
        cardView.addSubview(trailingStack)

        NSLayoutConstraint.activate([
            cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            cardView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 3),
            cardView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -3),
            cardView.heightAnchor.constraint(greaterThanOrEqualToConstant: 62),

            iconContainer.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 12),
            iconContainer.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),
            iconContainer.widthAnchor.constraint(equalToConstant: 34),
            iconContainer.heightAnchor.constraint(equalToConstant: 34),
            iconView.centerXAnchor.constraint(equalTo: iconContainer.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: iconContainer.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 17),
            iconView.heightAnchor.constraint(equalToConstant: 17),

            titleLabel.leadingAnchor.constraint(equalTo: iconContainer.trailingAnchor, constant: 12),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingStack.leadingAnchor, constant: -8),
            titleLabel.topAnchor.constraint(greaterThanOrEqualTo: cardView.topAnchor, constant: 12),
            titleLabel.bottomAnchor.constraint(lessThanOrEqualTo: cardView.bottomAnchor, constant: -12),
            titleLabel.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),

            trailingStack.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -12),
            trailingStack.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),
            disclosureView.widthAnchor.constraint(equalToConstant: 12),
            disclosureView.heightAnchor.constraint(equalToConstant: 12)
        ])
    }
}
