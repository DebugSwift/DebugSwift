import UIKit

@MainActor
final class ColorSwatchCell: UITableViewCell {
    static let identifier = "ColorSwatchCell"

    private let cardView = UIView()
    private let swatchView = UIView()
    private let hexLabel = UILabel()
    private let detailLabel = UILabel()
    private let usageBadge = UIView()
    private let usageLabel = UILabel()
    private let chevronView = UIImageView(image: UIImage(systemName: "chevron.right"))

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupViews()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(with color: ColorInfo, groupName: String) {
        swatchView.backgroundColor = color.color
        hexLabel.text = color.hex
        let familyName = groupName.replacingOccurrences(of: " \(color.hex)", with: "")
        let isTranslucent = color.alpha < 0.995
        let opacity = isTranslucent ? " · \(Int((color.alpha * 100).rounded()))% opacity" : ""
        detailLabel.text = isTranslucent
            ? "\(familyName)\(opacity)"
            : "\(familyName) · \(color.rgbString)"
        usageLabel.text = "\(color.usageCount) use\(color.usageCount == 1 ? "" : "s")"
        accessibilityIdentifier = "DebugSwift.palette.color.\(color.hex)"
        accessibilityLabel = "\(color.hex), \(familyName)\(opacity), \(color.rgbString)"
        accessibilityValue = "\(color.usageCount) use\(color.usageCount == 1 ? "" : "s")"
    }

    private func setupViews() {
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        selectionStyle = .none
        isAccessibilityElement = true
        accessibilityTraits = .button

        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.backgroundColor = DebugSwiftTheme.Colors.surface
        cardView.layer.cornerRadius = DebugSwiftTheme.Radius.medium
        cardView.layer.cornerCurve = .continuous
        cardView.layer.borderWidth = 1
        cardView.layer.borderColor = DebugSwiftTheme.Colors.separator
            .resolvedColor(with: traitCollection)
            .cgColor

        swatchView.translatesAutoresizingMaskIntoConstraints = false
        swatchView.layer.cornerRadius = DebugSwiftTheme.Radius.small
        swatchView.layer.cornerCurve = .continuous
        swatchView.layer.borderWidth = 1
        swatchView.layer.borderColor = DebugSwiftTheme.Colors.separator
            .resolvedColor(with: traitCollection)
            .cgColor

        hexLabel.font = UIFontMetrics(forTextStyle: .body).scaledFont(
            for: .monospacedSystemFont(ofSize: 15, weight: .semibold)
        )
        hexLabel.textColor = DebugSwiftTheme.Colors.primaryText
        hexLabel.adjustsFontForContentSizeCategory = true
        hexLabel.isAccessibilityElement = false

        detailLabel.font = UIFontMetrics(forTextStyle: .caption1).scaledFont(
            for: .systemFont(ofSize: 12)
        )
        detailLabel.textColor = DebugSwiftTheme.Colors.secondaryText
        detailLabel.adjustsFontForContentSizeCategory = true
        detailLabel.lineBreakMode = .byTruncatingTail
        detailLabel.isAccessibilityElement = false

        let detailsStack = UIStackView(arrangedSubviews: [hexLabel, detailLabel])
        detailsStack.axis = .vertical
        detailsStack.spacing = DebugSwiftTheme.Spacing.xSmall
        detailsStack.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        detailsStack.isAccessibilityElement = false

        usageBadge.translatesAutoresizingMaskIntoConstraints = false
        usageBadge.backgroundColor = DebugSwiftTheme.Colors.elevatedSurface
        usageBadge.layer.cornerRadius = 9
        usageBadge.layer.cornerCurve = .continuous
        usageBadge.isAccessibilityElement = false

        usageLabel.translatesAutoresizingMaskIntoConstraints = false
        usageLabel.font = UIFontMetrics(forTextStyle: .caption1).scaledFont(
            for: .systemFont(ofSize: 11, weight: .medium)
        )
        usageLabel.textColor = DebugSwiftTheme.Colors.secondaryText
        usageLabel.adjustsFontForContentSizeCategory = true
        usageLabel.isAccessibilityElement = false
        usageBadge.addSubview(usageLabel)

        chevronView.translatesAutoresizingMaskIntoConstraints = false
        chevronView.tintColor = DebugSwiftTheme.Colors.tertiaryText
        chevronView.contentMode = .scaleAspectFit
        chevronView.isAccessibilityElement = false

        let accessoryStack = UIStackView(arrangedSubviews: [usageBadge, chevronView])
        accessoryStack.axis = .horizontal
        accessoryStack.alignment = .center
        accessoryStack.spacing = DebugSwiftTheme.Spacing.small
        accessoryStack.setContentHuggingPriority(.required, for: .horizontal)
        accessoryStack.setContentCompressionResistancePriority(.required, for: .horizontal)
        accessoryStack.translatesAutoresizingMaskIntoConstraints = false
        accessoryStack.isAccessibilityElement = false

        let rowStack = UIStackView(arrangedSubviews: [swatchView, detailsStack, accessoryStack])
        rowStack.axis = .horizontal
        rowStack.alignment = .center
        rowStack.spacing = DebugSwiftTheme.Spacing.medium
        rowStack.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(cardView)
        cardView.addSubview(rowStack)
        NSLayoutConstraint.activate([
            cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: DebugSwiftTheme.Spacing.large),
            cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -DebugSwiftTheme.Spacing.large),
            cardView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: DebugSwiftTheme.Spacing.xSmall),
            cardView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -DebugSwiftTheme.Spacing.xSmall),
            cardView.heightAnchor.constraint(greaterThanOrEqualToConstant: 68),

            rowStack.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: DebugSwiftTheme.Spacing.medium),
            rowStack.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -DebugSwiftTheme.Spacing.medium),
            rowStack.topAnchor.constraint(equalTo: cardView.topAnchor, constant: DebugSwiftTheme.Spacing.small),
            rowStack.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -DebugSwiftTheme.Spacing.small),

            swatchView.widthAnchor.constraint(equalToConstant: 42),
            swatchView.heightAnchor.constraint(equalToConstant: 42),

            usageLabel.leadingAnchor.constraint(equalTo: usageBadge.leadingAnchor, constant: DebugSwiftTheme.Spacing.small),
            usageLabel.trailingAnchor.constraint(equalTo: usageBadge.trailingAnchor, constant: -DebugSwiftTheme.Spacing.small),
            usageLabel.topAnchor.constraint(equalTo: usageBadge.topAnchor, constant: DebugSwiftTheme.Spacing.xSmall),
            usageLabel.bottomAnchor.constraint(equalTo: usageBadge.bottomAnchor, constant: -DebugSwiftTheme.Spacing.xSmall),

            chevronView.widthAnchor.constraint(equalToConstant: 8),
            chevronView.heightAnchor.constraint(equalToConstant: 13)
        ])
    }
}
