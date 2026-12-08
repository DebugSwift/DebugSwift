import UIKit

@MainActor
final class PaletteIssueCell: UITableViewCell {
    static let identifier = "PaletteIssueCell"

    private let cardView = UIView()
    private let iconContainer = UIView()
    private let iconView = UIImageView()
    private let titleLabel = UILabel()
    private let detailLabel = UILabel()
    private let countBadge = UILabel()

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
        detail: String,
        symbolName: String,
        tintColor: UIColor,
        occurrenceCount: Int
    ) {
        titleLabel.text = title
        detailLabel.text = detail
        iconView.image = UIImage(systemName: symbolName)
        iconView.tintColor = tintColor
        iconContainer.backgroundColor = tintColor.withAlphaComponent(0.14)
        countBadge.text = occurrenceCount > 1 ? "×\(occurrenceCount)" : nil
        countBadge.isHidden = occurrenceCount <= 1
        accessibilityLabel = title
        accessibilityValue = occurrenceCount > 1
            ? "\(detail), \(occurrenceCount) matching findings"
            : detail
        accessibilityIdentifier = "DebugSwift.palette.issue.\(title.lowercased().replacingOccurrences(of: " ", with: "-"))"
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

        titleLabel.font = UIFontMetrics(forTextStyle: .subheadline).scaledFont(
            for: .systemFont(ofSize: 14, weight: .semibold)
        )
        titleLabel.textColor = DebugSwiftTheme.Colors.primaryText
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.numberOfLines = 0
        titleLabel.isAccessibilityElement = false

        detailLabel.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(
            for: .systemFont(ofSize: 12)
        )
        detailLabel.textColor = DebugSwiftTheme.Colors.secondaryText
        detailLabel.adjustsFontForContentSizeCategory = true
        detailLabel.numberOfLines = 2
        detailLabel.lineBreakMode = .byTruncatingTail
        detailLabel.isAccessibilityElement = false

        let labelsStack = UIStackView(arrangedSubviews: [titleLabel, detailLabel])
        labelsStack.axis = .vertical
        labelsStack.spacing = DebugSwiftTheme.Spacing.xSmall
        labelsStack.setContentHuggingPriority(.defaultLow, for: .horizontal)
        labelsStack.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        labelsStack.isAccessibilityElement = false

        countBadge.font = UIFontMetrics(forTextStyle: .caption1).scaledFont(
            for: .systemFont(ofSize: 11, weight: .semibold)
        )
        countBadge.textColor = DebugSwiftTheme.Colors.warning
        countBadge.backgroundColor = DebugSwiftTheme.Colors.warning.withAlphaComponent(0.12)
        countBadge.textAlignment = .center
        countBadge.layer.cornerRadius = 9
        countBadge.layer.cornerCurve = .continuous
        countBadge.clipsToBounds = true
        countBadge.isHidden = true
        countBadge.isAccessibilityElement = false
        countBadge.setContentHuggingPriority(.required, for: .horizontal)
        countBadge.setContentCompressionResistancePriority(.required, for: .horizontal)

        let rowStack = UIStackView(arrangedSubviews: [iconContainer, labelsStack, countBadge])
        rowStack.axis = .horizontal
        rowStack.alignment = .center
        rowStack.spacing = DebugSwiftTheme.Spacing.medium
        rowStack.translatesAutoresizingMaskIntoConstraints = false
        rowStack.isAccessibilityElement = false

        contentView.addSubview(cardView)
        cardView.addSubview(rowStack)
        iconContainer.addSubview(iconView)

        NSLayoutConstraint.activate([
            cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: DebugSwiftTheme.Spacing.large),
            cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -DebugSwiftTheme.Spacing.large),
            cardView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: DebugSwiftTheme.Spacing.xSmall),
            cardView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -DebugSwiftTheme.Spacing.xSmall),
            cardView.heightAnchor.constraint(greaterThanOrEqualToConstant: 68),

            rowStack.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: DebugSwiftTheme.Spacing.medium),
            rowStack.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -DebugSwiftTheme.Spacing.medium),
            rowStack.topAnchor.constraint(equalTo: cardView.topAnchor, constant: DebugSwiftTheme.Spacing.medium),
            rowStack.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -DebugSwiftTheme.Spacing.medium),

            iconContainer.widthAnchor.constraint(equalToConstant: 34),
            iconContainer.heightAnchor.constraint(equalToConstant: 34),
            iconView.centerXAnchor.constraint(equalTo: iconContainer.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: iconContainer.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 16),
            iconView.heightAnchor.constraint(equalToConstant: 16),

            countBadge.widthAnchor.constraint(greaterThanOrEqualToConstant: 28),
            countBadge.heightAnchor.constraint(equalToConstant: 22)
        ])
    }
}
