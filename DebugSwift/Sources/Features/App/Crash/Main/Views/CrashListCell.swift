import UIKit

final class CrashListCell: UITableViewCell {
    static let identifier = "CrashListCell"

    private let cardView = UIView()
    private let iconContainerView = UIView()
    private let iconImageView = UIImageView()
    private let typeBadge = CrashTypeBadgeLabel()
    private let dateLabel = UILabel()
    private let nameLabel = UILabel()
    private let reasonLabel = UILabel()
    private let disclosureImageView = UIImageView(image: UIImage(systemName: "chevron.right"))

    private lazy var metadataStack = UIStackView(arrangedSubviews: [typeBadge, dateLabel])
    private lazy var textStack = UIStackView(arrangedSubviews: [metadataStack, nameLabel, reasonLabel])
    private lazy var contentStack = UIStackView(arrangedSubviews: [iconContainerView, textStack, disclosureImageView])

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupViews()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        accessibilityLabel = nil
        accessibilityHint = nil
    }

    func configure(with item: CrashViewModel.ListItem) {
        let isSignal = item.type == .signal
        let accentColor = isSignal ? DebugSwiftTheme.Colors.warning : DebugSwiftTheme.Colors.danger

        typeBadge.text = isSignal ? "SIGNAL" : "EXCEPTION"
        typeBadge.textColor = accentColor
        typeBadge.backgroundColor = accentColor.withAlphaComponent(0.14)
        dateLabel.text = item.date
        nameLabel.text = item.name
        reasonLabel.text = item.reason.isEmpty ? "No reason provided" : item.reason
        reasonLabel.textColor = item.reason.isEmpty
            ? DebugSwiftTheme.Colors.tertiaryText
            : DebugSwiftTheme.Colors.secondaryText
        iconImageView.image = UIImage(systemName: isSignal ? "bolt.fill" : "exclamationmark.triangle.fill")
        iconImageView.tintColor = accentColor
        iconContainerView.backgroundColor = accentColor.withAlphaComponent(0.14)

        accessibilityLabel = [typeBadge.text, item.name, item.reason, item.date]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: ", ")
        accessibilityHint = "Opens full crash details."
        accessibilityTraits = .button
        accessibilityIdentifier = "DebugSwift.crash.list.item"
    }

    private func setupViews() {
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        selectionStyle = .none

        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.backgroundColor = DebugSwiftTheme.Colors.surface
        cardView.layer.cornerRadius = DebugSwiftTheme.Radius.medium
        cardView.layer.cornerCurve = .continuous
        cardView.layer.borderWidth = 1
        cardView.layer.borderColor = DebugSwiftTheme.Colors.separator
            .resolvedColor(with: traitCollection)
            .cgColor

        iconContainerView.translatesAutoresizingMaskIntoConstraints = false
        iconContainerView.layer.cornerRadius = DebugSwiftTheme.Radius.small
        iconContainerView.layer.cornerCurve = .continuous
        iconContainerView.isAccessibilityElement = false

        iconImageView.translatesAutoresizingMaskIntoConstraints = false
        iconImageView.contentMode = .scaleAspectFit
        iconImageView.isAccessibilityElement = false

        typeBadge.font = UIFontMetrics(forTextStyle: .caption2).scaledFont(
            for: .systemFont(ofSize: 10, weight: .semibold)
        )
        typeBadge.adjustsFontForContentSizeCategory = true
        typeBadge.textAlignment = .center
        typeBadge.layer.cornerRadius = DebugSwiftTheme.Radius.small
        typeBadge.layer.cornerCurve = .continuous
        typeBadge.layer.masksToBounds = true
        typeBadge.setContentHuggingPriority(.required, for: .horizontal)

        dateLabel.font = UIFontMetrics(forTextStyle: .caption1).scaledFont(
            for: .systemFont(ofSize: 11, weight: .regular)
        )
        dateLabel.adjustsFontForContentSizeCategory = true
        dateLabel.textColor = DebugSwiftTheme.Colors.tertiaryText
        dateLabel.textAlignment = .right
        dateLabel.numberOfLines = 1
        dateLabel.lineBreakMode = .byTruncatingTail
        dateLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        nameLabel.font = UIFontMetrics(forTextStyle: .body).scaledFont(
            for: .systemFont(ofSize: 16, weight: .semibold)
        )
        nameLabel.adjustsFontForContentSizeCategory = true
        nameLabel.textColor = DebugSwiftTheme.Colors.primaryText
        nameLabel.numberOfLines = 2
        nameLabel.lineBreakMode = .byTruncatingTail

        reasonLabel.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(
            for: .systemFont(ofSize: 13, weight: .regular)
        )
        reasonLabel.adjustsFontForContentSizeCategory = true
        reasonLabel.numberOfLines = 2
        reasonLabel.lineBreakMode = .byTruncatingTail

        disclosureImageView.translatesAutoresizingMaskIntoConstraints = false
        disclosureImageView.tintColor = DebugSwiftTheme.Colors.tertiaryText
        disclosureImageView.contentMode = .scaleAspectFit
        disclosureImageView.isAccessibilityElement = false

        metadataStack.translatesAutoresizingMaskIntoConstraints = false
        metadataStack.axis = .horizontal
        metadataStack.alignment = .center
        metadataStack.spacing = DebugSwiftTheme.Spacing.small

        textStack.translatesAutoresizingMaskIntoConstraints = false
        textStack.axis = .vertical
        textStack.alignment = .fill
        textStack.spacing = DebugSwiftTheme.Spacing.xSmall

        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.axis = .horizontal
        contentStack.alignment = .center
        contentStack.spacing = DebugSwiftTheme.Spacing.medium

        contentView.addSubview(cardView)
        iconContainerView.addSubview(iconImageView)
        cardView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: DebugSwiftTheme.Spacing.large),
            cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -DebugSwiftTheme.Spacing.large),
            cardView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: DebugSwiftTheme.Spacing.xSmall),
            cardView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -DebugSwiftTheme.Spacing.xSmall),

            iconContainerView.widthAnchor.constraint(equalToConstant: 40),
            iconContainerView.heightAnchor.constraint(equalToConstant: 40),
            iconImageView.centerXAnchor.constraint(equalTo: iconContainerView.centerXAnchor),
            iconImageView.centerYAnchor.constraint(equalTo: iconContainerView.centerYAnchor),
            iconImageView.widthAnchor.constraint(equalToConstant: 18),
            iconImageView.heightAnchor.constraint(equalToConstant: 18),

            contentStack.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: DebugSwiftTheme.Spacing.medium),
            contentStack.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -DebugSwiftTheme.Spacing.medium),
            contentStack.topAnchor.constraint(equalTo: cardView.topAnchor, constant: DebugSwiftTheme.Spacing.medium),
            contentStack.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -DebugSwiftTheme.Spacing.medium),

            disclosureImageView.widthAnchor.constraint(equalToConstant: 9),
            disclosureImageView.heightAnchor.constraint(equalToConstant: 15)
        ])
    }
}

private final class CrashTypeBadgeLabel: UILabel {
    private let insets = UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)

    override func drawText(in rect: CGRect) {
        super.drawText(in: rect.inset(by: insets))
    }

    override var intrinsicContentSize: CGSize {
        let size = super.intrinsicContentSize
        return CGSize(width: size.width + insets.left + insets.right, height: size.height + insets.top + insets.bottom)
    }
}
