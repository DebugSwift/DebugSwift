import UIKit

@MainActor
final class PushNotificationSummaryCell: UITableViewCell {
    static let identifier = "PushNotificationSummaryCell"

    private let cardView = UIView()
    private let iconContainerView = UIView()
    private let iconImageView = UIImageView(image: UIImage(systemName: "bell.badge.fill"))
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let statusPill = UIView()
    private let statusDot = UIView()
    private let statusLabel = UILabel()
    private let separatorView = UIView()
    private let metricDividerView = UIView()
    private let metricsStackView = UIStackView()
    private let templatesValueLabel = UILabel()
    private let historyValueLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupViews()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(isEnabled: Bool, templateCount: Int, historyCount: Int) {
        let stateColor = isEnabled
            ? DebugSwiftTheme.Colors.success
            : DebugSwiftTheme.Colors.tertiaryText

        iconImageView.tintColor = DebugSwiftTheme.Colors.accent
        statusDot.backgroundColor = stateColor
        statusLabel.text = isEnabled ? "ACTIVE" : "PAUSED"
        statusLabel.textColor = stateColor
        statusPill.backgroundColor = stateColor.withAlphaComponent(0.12)
        templatesValueLabel.text = "\(templateCount)"
        historyValueLabel.text = "\(historyCount)"

        isAccessibilityElement = true
        accessibilityLabel = "Push notification testing"
        accessibilityValue = "\(isEnabled ? "Active" : "Paused"). \(templateCount) templates. \(historyCount) recent notifications."
        accessibilityHint = "Overview of local notification simulation."
    }

    private func setupViews() {
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        selectionStyle = .none

        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.backgroundColor = DebugSwiftTheme.Colors.surface
        cardView.layer.cornerRadius = DebugSwiftTheme.Radius.large
        cardView.layer.cornerCurve = .continuous
        cardView.layer.borderWidth = 1
        cardView.layer.borderColor = DebugSwiftTheme.Colors.separator
            .resolvedColor(with: traitCollection)
            .cgColor

        iconContainerView.translatesAutoresizingMaskIntoConstraints = false
        iconContainerView.backgroundColor = DebugSwiftTheme.Colors.interactiveSurface
        iconContainerView.layer.cornerRadius = DebugSwiftTheme.Radius.medium
        iconContainerView.layer.cornerCurve = .continuous
        iconContainerView.isAccessibilityElement = false

        iconImageView.translatesAutoresizingMaskIntoConstraints = false
        iconImageView.contentMode = .scaleAspectFit
        iconImageView.isAccessibilityElement = false

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = "Push Notification Lab"
        titleLabel.font = UIFontMetrics(forTextStyle: .headline).scaledFont(
            for: .systemFont(ofSize: 17, weight: .semibold)
        )
        titleLabel.textColor = DebugSwiftTheme.Colors.primaryText
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.numberOfLines = 2
        titleLabel.isAccessibilityElement = false

        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        subtitleLabel.text = "Create local alerts, test delivery flows, and inspect interactions."
        subtitleLabel.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(
            for: .systemFont(ofSize: 13)
        )
        subtitleLabel.textColor = DebugSwiftTheme.Colors.secondaryText
        subtitleLabel.adjustsFontForContentSizeCategory = true
        subtitleLabel.numberOfLines = 2
        subtitleLabel.isAccessibilityElement = false

        let descriptionStack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        descriptionStack.translatesAutoresizingMaskIntoConstraints = false
        descriptionStack.axis = .vertical
        descriptionStack.spacing = DebugSwiftTheme.Spacing.xSmall
        descriptionStack.alignment = .leading

        let statusStack = UIStackView(arrangedSubviews: [statusDot, statusLabel])
        statusStack.translatesAutoresizingMaskIntoConstraints = false
        statusStack.axis = .horizontal
        statusStack.alignment = .center
        statusStack.spacing = DebugSwiftTheme.Spacing.xSmall

        statusDot.translatesAutoresizingMaskIntoConstraints = false
        statusDot.layer.cornerRadius = 4

        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.font = UIFontMetrics(forTextStyle: .caption2).scaledFont(
            for: .systemFont(ofSize: 10, weight: .bold)
        )
        statusLabel.adjustsFontForContentSizeCategory = true

        statusPill.translatesAutoresizingMaskIntoConstraints = false
        statusPill.layer.cornerRadius = DebugSwiftTheme.Radius.pill
        statusPill.layer.cornerCurve = .continuous
        statusPill.addSubview(statusStack)

        let headerStack = UIStackView(arrangedSubviews: [iconContainerView, descriptionStack, statusPill])
        headerStack.translatesAutoresizingMaskIntoConstraints = false
        headerStack.axis = .horizontal
        headerStack.alignment = .center
        headerStack.spacing = DebugSwiftTheme.Spacing.medium

        let templatesMetric = makeMetric(
            valueLabel: templatesValueLabel,
            caption: "Templates"
        )
        let historyMetric = makeMetric(
            valueLabel: historyValueLabel,
            caption: "Recent"
        )

        metricsStackView.translatesAutoresizingMaskIntoConstraints = false
        metricsStackView.axis = .horizontal
        metricsStackView.alignment = .center
        metricsStackView.distribution = .fill
        metricsStackView.addArrangedSubview(templatesMetric)
        metricsStackView.addArrangedSubview(metricDividerView)
        metricsStackView.addArrangedSubview(historyMetric)
        templatesMetric.widthAnchor.constraint(equalTo: historyMetric.widthAnchor).isActive = true

        separatorView.translatesAutoresizingMaskIntoConstraints = false
        separatorView.backgroundColor = DebugSwiftTheme.Colors.separator
        metricDividerView.translatesAutoresizingMaskIntoConstraints = false
        metricDividerView.backgroundColor = DebugSwiftTheme.Colors.separator

        let contentStack = UIStackView(arrangedSubviews: [headerStack, separatorView, metricsStackView])
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.axis = .vertical
        contentStack.alignment = .fill
        contentStack.spacing = DebugSwiftTheme.Spacing.medium

        cardView.addSubview(contentStack)
        iconContainerView.addSubview(iconImageView)
        contentView.addSubview(cardView)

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
                constant: DebugSwiftTheme.Spacing.small
            ),
            cardView.bottomAnchor.constraint(
                equalTo: contentView.bottomAnchor,
                constant: -DebugSwiftTheme.Spacing.small
            ),

            contentStack.leadingAnchor.constraint(
                equalTo: cardView.leadingAnchor,
                constant: DebugSwiftTheme.Spacing.large
            ),
            contentStack.trailingAnchor.constraint(
                equalTo: cardView.trailingAnchor,
                constant: -DebugSwiftTheme.Spacing.large
            ),
            contentStack.topAnchor.constraint(
                equalTo: cardView.topAnchor,
                constant: DebugSwiftTheme.Spacing.large
            ),
            contentStack.bottomAnchor.constraint(
                equalTo: cardView.bottomAnchor,
                constant: -DebugSwiftTheme.Spacing.large
            ),

            iconContainerView.widthAnchor.constraint(equalToConstant: 44),
            iconContainerView.heightAnchor.constraint(equalToConstant: 44),
            iconImageView.centerXAnchor.constraint(equalTo: iconContainerView.centerXAnchor),
            iconImageView.centerYAnchor.constraint(equalTo: iconContainerView.centerYAnchor),
            iconImageView.widthAnchor.constraint(equalToConstant: 21),
            iconImageView.heightAnchor.constraint(equalToConstant: 21),

            statusStack.leadingAnchor.constraint(
                equalTo: statusPill.leadingAnchor,
                constant: DebugSwiftTheme.Spacing.small
            ),
            statusStack.trailingAnchor.constraint(
                equalTo: statusPill.trailingAnchor,
                constant: -DebugSwiftTheme.Spacing.small
            ),
            statusStack.topAnchor.constraint(equalTo: statusPill.topAnchor, constant: 6),
            statusStack.bottomAnchor.constraint(equalTo: statusPill.bottomAnchor, constant: -6),
            statusDot.widthAnchor.constraint(equalToConstant: 8),
            statusDot.heightAnchor.constraint(equalToConstant: 8),

            separatorView.heightAnchor.constraint(equalToConstant: 1 / UIScreen.main.scale),
            metricDividerView.widthAnchor.constraint(equalToConstant: 1 / UIScreen.main.scale),
            metricDividerView.heightAnchor.constraint(equalToConstant: 28)
        ])
    }

    private func makeMetric(valueLabel: UILabel, caption: String) -> UIStackView {
        valueLabel.translatesAutoresizingMaskIntoConstraints = false
        valueLabel.font = UIFontMetrics(forTextStyle: .headline).scaledFont(
            for: .systemFont(ofSize: 17, weight: .semibold)
        )
        valueLabel.textColor = DebugSwiftTheme.Colors.primaryText
        valueLabel.adjustsFontForContentSizeCategory = true
        valueLabel.textAlignment = .center
        valueLabel.isAccessibilityElement = false

        let captionLabel = UILabel()
        captionLabel.translatesAutoresizingMaskIntoConstraints = false
        captionLabel.text = caption
        captionLabel.font = UIFontMetrics(forTextStyle: .caption1).scaledFont(
            for: .systemFont(ofSize: 11)
        )
        captionLabel.textColor = DebugSwiftTheme.Colors.secondaryText
        captionLabel.adjustsFontForContentSizeCategory = true
        captionLabel.textAlignment = .center
        captionLabel.isAccessibilityElement = false

        let stack = UIStackView(arrangedSubviews: [valueLabel, captionLabel])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = DebugSwiftTheme.Spacing.xSmall
        stack.isAccessibilityElement = false
        return stack
    }

}
