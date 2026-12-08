import UIKit

@MainActor
final class LocationOptionCell: UITableViewCell {
    static let identifier = "LocationOptionCell"

    private let cardView = UIView()
    private let iconContainerView = UIView()
    private let iconImageView = UIImageView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let selectionImageView = UIImageView()
    private let disclosureImageView = UIImageView(image: UIImage(systemName: "chevron.right"))
    private let accessoryStack = UIStackView()
    private let textStack = UIStackView()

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
        accessibilityValue = nil
        accessibilityHint = nil
    }

    func configure(
        title: String,
        subtitle: String,
        symbolName: String,
        symbolColor: UIColor,
        isSelected: Bool,
        showsDisclosure: Bool,
        accessibilityIdentifier: String
    ) {
        titleLabel.text = title
        subtitleLabel.text = subtitle
        iconImageView.image = UIImage(systemName: symbolName)
        iconImageView.tintColor = symbolColor
        iconContainerView.backgroundColor = symbolColor.withAlphaComponent(0.14)
        cardView.backgroundColor = isSelected
            ? DebugSwiftTheme.Colors.interactiveSurface
            : DebugSwiftTheme.Colors.surface
        cardView.layer.borderColor = (isSelected
            ? DebugSwiftTheme.Colors.accent.withAlphaComponent(0.7)
            : DebugSwiftTheme.Colors.separator)
            .resolvedColor(with: traitCollection)
            .cgColor
        selectionImageView.image = UIImage(systemName: isSelected ? "checkmark.circle.fill" : "circle")
        selectionImageView.tintColor = isSelected ? DebugSwiftTheme.Colors.accent : DebugSwiftTheme.Colors.tertiaryText
        disclosureImageView.isHidden = !showsDisclosure

        accessibilityLabel = "\(title), \(subtitle)"
        accessibilityValue = isSelected ? "Selected" : nil
        accessibilityHint = showsDisclosure
            ? "Opens the map to choose a custom location."
            : "Selects this simulated location."
        accessibilityTraits = .button
        self.accessibilityIdentifier = accessibilityIdentifier
    }

    private func setupViews() {
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        selectionStyle = .none

        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.layer.cornerRadius = DebugSwiftTheme.Radius.medium
        cardView.layer.cornerCurve = .continuous
        cardView.layer.borderWidth = 1

        iconContainerView.translatesAutoresizingMaskIntoConstraints = false
        iconContainerView.layer.cornerRadius = DebugSwiftTheme.Radius.small
        iconContainerView.layer.cornerCurve = .continuous
        iconContainerView.isAccessibilityElement = false

        iconImageView.translatesAutoresizingMaskIntoConstraints = false
        iconImageView.contentMode = .scaleAspectFit
        iconImageView.isAccessibilityElement = false

        titleLabel.font = UIFontMetrics(forTextStyle: .body).scaledFont(
            for: .systemFont(ofSize: 16, weight: .semibold)
        )
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = DebugSwiftTheme.Colors.primaryText
        titleLabel.numberOfLines = 0
        titleLabel.isAccessibilityElement = false

        subtitleLabel.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(
            for: .systemFont(ofSize: 13)
        )
        subtitleLabel.adjustsFontForContentSizeCategory = true
        subtitleLabel.textColor = DebugSwiftTheme.Colors.secondaryText
        subtitleLabel.numberOfLines = 2
        subtitleLabel.isAccessibilityElement = false

        textStack.translatesAutoresizingMaskIntoConstraints = false
        textStack.axis = .vertical
        textStack.alignment = .fill
        textStack.spacing = DebugSwiftTheme.Spacing.xSmall
        textStack.addArrangedSubview(titleLabel)
        textStack.addArrangedSubview(subtitleLabel)

        selectionImageView.translatesAutoresizingMaskIntoConstraints = false
        selectionImageView.contentMode = .scaleAspectFit
        selectionImageView.isAccessibilityElement = false

        disclosureImageView.translatesAutoresizingMaskIntoConstraints = false
        disclosureImageView.tintColor = DebugSwiftTheme.Colors.tertiaryText
        disclosureImageView.contentMode = .scaleAspectFit
        disclosureImageView.isAccessibilityElement = false

        accessoryStack.translatesAutoresizingMaskIntoConstraints = false
        accessoryStack.axis = .horizontal
        accessoryStack.alignment = .center
        accessoryStack.spacing = DebugSwiftTheme.Spacing.small
        accessoryStack.addArrangedSubview(selectionImageView)
        accessoryStack.addArrangedSubview(disclosureImageView)

        contentView.addSubview(cardView)
        cardView.addSubview(iconContainerView)
        iconContainerView.addSubview(iconImageView)
        cardView.addSubview(textStack)
        cardView.addSubview(accessoryStack)

        NSLayoutConstraint.activate([
            cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: DebugSwiftTheme.Spacing.large),
            cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -DebugSwiftTheme.Spacing.large),
            cardView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: DebugSwiftTheme.Spacing.xSmall),
            cardView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -DebugSwiftTheme.Spacing.xSmall),
            cardView.heightAnchor.constraint(greaterThanOrEqualToConstant: 80),

            iconContainerView.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: DebugSwiftTheme.Spacing.medium),
            iconContainerView.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),
            iconContainerView.widthAnchor.constraint(equalToConstant: 40),
            iconContainerView.heightAnchor.constraint(equalToConstant: 40),
            iconImageView.centerXAnchor.constraint(equalTo: iconContainerView.centerXAnchor),
            iconImageView.centerYAnchor.constraint(equalTo: iconContainerView.centerYAnchor),
            iconImageView.widthAnchor.constraint(equalToConstant: 19),
            iconImageView.heightAnchor.constraint(equalToConstant: 19),

            textStack.leadingAnchor.constraint(equalTo: iconContainerView.trailingAnchor, constant: DebugSwiftTheme.Spacing.medium),
            textStack.trailingAnchor.constraint(equalTo: accessoryStack.leadingAnchor, constant: -DebugSwiftTheme.Spacing.medium),
            textStack.topAnchor.constraint(equalTo: cardView.topAnchor, constant: DebugSwiftTheme.Spacing.medium),
            textStack.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -DebugSwiftTheme.Spacing.medium),

            accessoryStack.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -DebugSwiftTheme.Spacing.medium),
            accessoryStack.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),
            selectionImageView.widthAnchor.constraint(equalToConstant: 19),
            selectionImageView.heightAnchor.constraint(equalToConstant: 19),
            disclosureImageView.widthAnchor.constraint(equalToConstant: 9),
            disclosureImageView.heightAnchor.constraint(equalToConstant: 15)
        ])
    }
}
