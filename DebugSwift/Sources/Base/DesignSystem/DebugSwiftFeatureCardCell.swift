import UIKit

@MainActor
protocol DebugSwiftFeatureCardCellDelegate: AnyObject {
    func debugSwiftFeatureCardCell(_ cell: DebugSwiftFeatureCardCell, didSetOn isOn: Bool)
}

@MainActor
final class DebugSwiftFeatureCardCell: UITableViewCell {
    static let identifier = "DebugSwiftFeatureCardCell"

    weak var delegate: DebugSwiftFeatureCardCellDelegate?
    private(set) var hasToggle = false

    let titleLabel = UILabel()
    let subtitleLabel = UILabel()
    let valueSwitch = UISwitch()

    private let cardView = UIView()
    private let iconContainerView = UIView()
    private let iconImageView = UIImageView()
    private let accessoryStackView = UIStackView()
    private let disclosureImageView = UIImageView(image: UIImage(systemName: "chevron.right"))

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
        delegate = nil
        accessibilityLabel = nil
        accessibilityValue = nil
        accessibilityHint = nil
        hasToggle = false
    }

    func configure(
        title: String,
        subtitle: String,
        symbolName: String,
        symbolColor: UIColor,
        isOn: Bool?,
        accessibilityIdentifier: String,
        accessibilityHint: String? = nil
    ) {
        hasToggle = isOn != nil
        titleLabel.text = title
        subtitleLabel.text = subtitle
        iconImageView.image = UIImage(systemName: symbolName)
        iconImageView.tintColor = symbolColor
        iconContainerView.backgroundColor = symbolColor.withAlphaComponent(0.14)
        valueSwitch.isHidden = !hasToggle
        disclosureImageView.isHidden = hasToggle
        valueSwitch.isOn = isOn ?? false
        valueSwitch.accessibilityLabel = title
        valueSwitch.accessibilityHint = subtitle
        valueSwitch.accessibilityIdentifier = accessibilityIdentifier

        selectionStyle = .none
        self.accessibilityIdentifier = accessibilityIdentifier
        isAccessibilityElement = !hasToggle
        accessibilityLabel = hasToggle ? nil : title
        accessibilityValue = hasToggle ? nil : subtitle
        if hasToggle {
            self.accessibilityHint = nil
        } else {
            self.accessibilityHint = accessibilityHint ?? "Opens \(title.lowercased())."
        }
        accessibilityTraits = hasToggle ? [] : .button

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

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = UIFontMetrics(forTextStyle: .body).scaledFont(
            for: .systemFont(ofSize: 16, weight: .semibold)
        )
        titleLabel.textColor = DebugSwiftTheme.Colors.primaryText
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.numberOfLines = 0
        titleLabel.lineBreakMode = .byWordWrapping
        titleLabel.isAccessibilityElement = false

        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        subtitleLabel.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(
            for: .systemFont(ofSize: 13)
        )
        subtitleLabel.textColor = DebugSwiftTheme.Colors.secondaryText
        subtitleLabel.adjustsFontForContentSizeCategory = true
        subtitleLabel.numberOfLines = 2
        subtitleLabel.lineBreakMode = .byWordWrapping
        subtitleLabel.isAccessibilityElement = false

        let textStackView = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        textStackView.translatesAutoresizingMaskIntoConstraints = false
        textStackView.axis = .vertical
        textStackView.alignment = .fill
        textStackView.spacing = DebugSwiftTheme.Spacing.xSmall

        valueSwitch.translatesAutoresizingMaskIntoConstraints = false
        valueSwitch.overrideUserInterfaceStyle = .dark
        valueSwitch.thumbTintColor = DebugSwiftTheme.Colors.primaryText
        valueSwitch.isHidden = true
        valueSwitch.addTarget(self, action: #selector(switchValueChanged(_:)), for: .valueChanged)

        disclosureImageView.translatesAutoresizingMaskIntoConstraints = false
        disclosureImageView.tintColor = DebugSwiftTheme.Colors.tertiaryText
        disclosureImageView.contentMode = .scaleAspectFit
        disclosureImageView.isAccessibilityElement = false

        accessoryStackView.translatesAutoresizingMaskIntoConstraints = false
        accessoryStackView.axis = .horizontal
        accessoryStackView.alignment = .center
        accessoryStackView.addArrangedSubview(valueSwitch)
        accessoryStackView.addArrangedSubview(disclosureImageView)

        contentView.addSubview(cardView)
        cardView.addSubview(iconContainerView)
        iconContainerView.addSubview(iconImageView)
        cardView.addSubview(textStackView)
        cardView.addSubview(accessoryStackView)

        NSLayoutConstraint.activate([
            cardView.leadingAnchor.constraint(
                equalTo: contentView.leadingAnchor,
                constant: DebugSwiftTheme.Spacing.large
            ),
            cardView.trailingAnchor.constraint(
                equalTo: contentView.trailingAnchor,
                constant: -DebugSwiftTheme.Spacing.large
            ),
            cardView.topAnchor.constraint(
                equalTo: contentView.topAnchor,
                constant: DebugSwiftTheme.Spacing.xSmall
            ),
            cardView.bottomAnchor.constraint(
                equalTo: contentView.bottomAnchor,
                constant: -DebugSwiftTheme.Spacing.xSmall
            ),
            cardView.heightAnchor.constraint(greaterThanOrEqualToConstant: 72),

            iconContainerView.leadingAnchor.constraint(
                equalTo: cardView.leadingAnchor,
                constant: DebugSwiftTheme.Spacing.medium
            ),
            iconContainerView.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),
            iconContainerView.widthAnchor.constraint(equalToConstant: 40),
            iconContainerView.heightAnchor.constraint(equalToConstant: 40),
            iconImageView.centerXAnchor.constraint(equalTo: iconContainerView.centerXAnchor),
            iconImageView.centerYAnchor.constraint(equalTo: iconContainerView.centerYAnchor),
            iconImageView.widthAnchor.constraint(equalToConstant: 19),
            iconImageView.heightAnchor.constraint(equalToConstant: 19),

            textStackView.leadingAnchor.constraint(
                equalTo: iconContainerView.trailingAnchor,
                constant: DebugSwiftTheme.Spacing.medium
            ),
            textStackView.trailingAnchor.constraint(
                equalTo: accessoryStackView.leadingAnchor,
                constant: -DebugSwiftTheme.Spacing.medium
            ),
            textStackView.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),
            textStackView.topAnchor.constraint(
                equalTo: cardView.topAnchor,
                constant: DebugSwiftTheme.Spacing.medium
            ),
            textStackView.bottomAnchor.constraint(
                equalTo: cardView.bottomAnchor,
                constant: -DebugSwiftTheme.Spacing.medium
            ),

            accessoryStackView.trailingAnchor.constraint(
                equalTo: cardView.trailingAnchor,
                constant: -DebugSwiftTheme.Spacing.medium
            ),
            accessoryStackView.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),
            disclosureImageView.widthAnchor.constraint(equalToConstant: 9),
            disclosureImageView.heightAnchor.constraint(equalToConstant: 15)
        ])
    }

    @objc private func switchValueChanged(_ sender: UISwitch) {
        delegate?.debugSwiftFeatureCardCell(self, didSetOn: sender.isOn)
    }
}
