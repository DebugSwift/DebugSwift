import UIKit

@MainActor
final class PaletteOverviewCell: UITableViewCell {
    static let identifier = "PaletteOverviewCell"

    private let cardView = UIView()
    private let titleLabel = UILabel()
    private let sourceNameLabel = UILabel()
    private let metricsStack = UIStackView()
    private let mostUsedRow = UIStackView()
    private let mostUsedSwatch = UIView()
    private let mostUsedValueLabel = UILabel()
    private let mostUsedCountLabel = UILabel()

    private let colorMetric = PaletteMetricView(title: "Colors")
    private let groupMetric = PaletteMetricView(title: "Groups")
    private let usageMetric = PaletteMetricView(title: "Usages")

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupViews()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(with palette: ColorPaletteSnapshot) {
        sourceNameLabel.text = palette.screenName ?? "Current screen"
        colorMetric.setValue(palette.statistics.totalColors)
        groupMetric.setValue(palette.statistics.totalGroups)
        usageMetric.setValue(palette.statistics.totalUsages)

        if let mostUsed = palette.statistics.mostUsed {
            mostUsedSwatch.backgroundColor = mostUsed.color
            mostUsedValueLabel.text = mostUsed.hex
            mostUsedCountLabel.text = "\(mostUsed.usageCount) use\(mostUsed.usageCount == 1 ? "" : "s")"
            mostUsedRow.isHidden = false
        } else {
            mostUsedRow.isHidden = true
        }

        accessibilityLabel = "Palette overview"
        accessibilityValue = "\(palette.statistics.totalColors) colors, \(palette.statistics.totalGroups) groups, \(palette.statistics.totalUsages) uses"
        accessibilityIdentifier = "DebugSwift.palette.overview"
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

        titleLabel.text = "Palette overview"
        titleLabel.font = UIFontMetrics(forTextStyle: .headline).scaledFont(
            for: .systemFont(ofSize: 16, weight: .semibold)
        )
        titleLabel.textColor = DebugSwiftTheme.Colors.primaryText
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.isAccessibilityElement = false

        sourceNameLabel.font = UIFontMetrics(forTextStyle: .caption1).scaledFont(
            for: .monospacedSystemFont(ofSize: 12, weight: .regular)
        )
        sourceNameLabel.textColor = DebugSwiftTheme.Colors.secondaryText
        sourceNameLabel.adjustsFontForContentSizeCategory = true
        sourceNameLabel.lineBreakMode = .byTruncatingMiddle
        sourceNameLabel.isAccessibilityElement = false

        metricsStack.axis = .horizontal
        metricsStack.spacing = DebugSwiftTheme.Spacing.small
        metricsStack.distribution = .fillEqually
        metricsStack.addArrangedSubview(colorMetric)
        metricsStack.addArrangedSubview(groupMetric)
        metricsStack.addArrangedSubview(usageMetric)

        mostUsedRow.axis = .horizontal
        mostUsedRow.alignment = .center
        mostUsedRow.spacing = DebugSwiftTheme.Spacing.small
        mostUsedRow.isAccessibilityElement = false

        mostUsedSwatch.translatesAutoresizingMaskIntoConstraints = false
        mostUsedSwatch.layer.cornerRadius = 5
        mostUsedSwatch.layer.borderWidth = 1
        mostUsedSwatch.layer.borderColor = DebugSwiftTheme.Colors.separator
            .resolvedColor(with: traitCollection)
            .cgColor
        mostUsedSwatch.isAccessibilityElement = false

        let mostUsedTitleLabel = UILabel()
        mostUsedTitleLabel.text = "Most used"
        mostUsedTitleLabel.font = UIFontMetrics(forTextStyle: .caption1).scaledFont(
            for: .systemFont(ofSize: 12, weight: .medium)
        )
        mostUsedTitleLabel.textColor = DebugSwiftTheme.Colors.secondaryText
        mostUsedTitleLabel.adjustsFontForContentSizeCategory = true
        mostUsedTitleLabel.isAccessibilityElement = false

        mostUsedValueLabel.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(
            for: .monospacedSystemFont(ofSize: 12, weight: .semibold)
        )
        mostUsedValueLabel.textColor = DebugSwiftTheme.Colors.primaryText
        mostUsedValueLabel.adjustsFontForContentSizeCategory = true
        mostUsedValueLabel.isAccessibilityElement = false

        mostUsedCountLabel.font = UIFontMetrics(forTextStyle: .caption1).scaledFont(
            for: .systemFont(ofSize: 12, weight: .regular)
        )
        mostUsedCountLabel.textColor = DebugSwiftTheme.Colors.secondaryText
        mostUsedCountLabel.adjustsFontForContentSizeCategory = true
        mostUsedCountLabel.setContentHuggingPriority(.required, for: .horizontal)
        mostUsedCountLabel.isAccessibilityElement = false

        mostUsedRow.addArrangedSubview(mostUsedSwatch)
        mostUsedRow.addArrangedSubview(mostUsedTitleLabel)
        mostUsedRow.addArrangedSubview(mostUsedValueLabel)
        mostUsedRow.addArrangedSubview(mostUsedCountLabel)

        let contentStack = UIStackView(arrangedSubviews: [titleLabel, sourceNameLabel, metricsStack, mostUsedRow])
        contentStack.axis = .vertical
        contentStack.spacing = DebugSwiftTheme.Spacing.small
        contentStack.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(cardView)
        cardView.addSubview(contentStack)
        NSLayoutConstraint.activate([
            cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: DebugSwiftTheme.Spacing.large),
            cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -DebugSwiftTheme.Spacing.large),
            cardView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: DebugSwiftTheme.Spacing.xSmall),
            cardView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -DebugSwiftTheme.Spacing.xSmall),

            contentStack.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: DebugSwiftTheme.Spacing.medium),
            contentStack.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -DebugSwiftTheme.Spacing.medium),
            contentStack.topAnchor.constraint(equalTo: cardView.topAnchor, constant: DebugSwiftTheme.Spacing.medium),
            contentStack.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -DebugSwiftTheme.Spacing.medium),

            metricsStack.heightAnchor.constraint(greaterThanOrEqualToConstant: 54),
            mostUsedSwatch.widthAnchor.constraint(equalToConstant: 18),
            mostUsedSwatch.heightAnchor.constraint(equalToConstant: 18)
        ])
    }
}

@MainActor
private final class PaletteMetricView: UIView {
    private let valueLabel = UILabel()
    private let titleLabel = UILabel()

    init(title: String) {
        super.init(frame: .zero)
        setup(title: title)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setValue(_ value: Int) {
        valueLabel.text = "\(value)"
    }

    private func setup(title: String) {
        backgroundColor = DebugSwiftTheme.Colors.elevatedSurface
        layer.cornerRadius = DebugSwiftTheme.Radius.small
        layer.cornerCurve = .continuous
        isAccessibilityElement = false

        valueLabel.font = UIFontMetrics(forTextStyle: .headline).scaledFont(
            for: .systemFont(ofSize: 16, weight: .semibold)
        )
        valueLabel.textColor = DebugSwiftTheme.Colors.primaryText
        valueLabel.textAlignment = .center
        valueLabel.adjustsFontForContentSizeCategory = true
        valueLabel.isAccessibilityElement = false

        titleLabel.text = title
        titleLabel.font = UIFontMetrics(forTextStyle: .caption2).scaledFont(
            for: .systemFont(ofSize: 11, weight: .medium)
        )
        titleLabel.textColor = DebugSwiftTheme.Colors.secondaryText
        titleLabel.textAlignment = .center
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.isAccessibilityElement = false

        let stack = UIStackView(arrangedSubviews: [valueLabel, titleLabel])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = DebugSwiftTheme.Spacing.xSmall
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: DebugSwiftTheme.Spacing.xSmall),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -DebugSwiftTheme.Spacing.xSmall),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }
}
