import UIKit

final class CrashDetailValueCell: UITableViewCell {
    static let identifier = "CrashDetailValueCell"

    private let cardView = UIView()
    private let titleLabel = UILabel()
    private let valueLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupViews()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(title: String, value: String, accessibilityIdentifier: String) {
        titleLabel.text = title
        valueLabel.text = value.isEmpty ? "Not available" : value
        valueLabel.textColor = value.isEmpty
            ? DebugSwiftTheme.Colors.tertiaryText
            : DebugSwiftTheme.Colors.primaryText
        self.accessibilityIdentifier = accessibilityIdentifier
        accessibilityLabel = "\(title), \(valueLabel.text ?? "")"
        accessibilityTraits = .staticText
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

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = UIFontMetrics(forTextStyle: .caption1).scaledFont(
            for: .systemFont(ofSize: 12, weight: .semibold)
        )
        titleLabel.textColor = DebugSwiftTheme.Colors.secondaryText
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.numberOfLines = 1

        valueLabel.translatesAutoresizingMaskIntoConstraints = false
        valueLabel.font = UIFontMetrics(forTextStyle: .body).scaledFont(
            for: .systemFont(ofSize: 16, weight: .medium)
        )
        valueLabel.textColor = DebugSwiftTheme.Colors.primaryText
        valueLabel.adjustsFontForContentSizeCategory = true
        valueLabel.numberOfLines = 0
        valueLabel.lineBreakMode = .byWordWrapping

        contentView.addSubview(cardView)
        cardView.addSubview(titleLabel)
        cardView.addSubview(valueLabel)

        NSLayoutConstraint.activate([
            cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            cardView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 4),
            cardView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -4),

            titleLabel.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 14),
            titleLabel.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -14),
            titleLabel.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 12),

            valueLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            valueLabel.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor),
            valueLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 4),
            valueLabel.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -12)
        ])
    }
}

final class CrashStackFrameCell: UITableViewCell {
    static let identifier = "CrashStackFrameCell"

    private let cardView = UIView()
    private let frameBadge = CrashFrameBadgeLabel()
    private let symbolLabel = UILabel()
    private let detailLabel = UILabel()
    private lazy var contentStack = UIStackView(arrangedSubviews: [frameBadge, symbolLabel, detailLabel])

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupViews()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(
        frameNumber: Int,
        totalFrames: Int,
        symbol: String,
        detail: String,
        accessibilityIdentifier: String
    ) {
        frameBadge.text = "FRAME \(frameNumber) / \(totalFrames)"
        symbolLabel.text = symbol
            .replacingOccurrences(of: ".", with: ".\u{200B}")
            .replacingOccurrences(of: ",", with: ",\u{200B}")
        detailLabel.text = detail
        detailLabel.isHidden = detail.isEmpty
        self.accessibilityIdentifier = accessibilityIdentifier
        accessibilityLabel = ["Frame \(frameNumber) of \(totalFrames)", symbol, detail]
            .filter { !$0.isEmpty }
            .joined(separator: ", ")
        accessibilityTraits = .staticText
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

        frameBadge.translatesAutoresizingMaskIntoConstraints = false
        frameBadge.font = UIFontMetrics(forTextStyle: .caption2).scaledFont(
            for: .monospacedSystemFont(ofSize: 10, weight: .semibold)
        )
        frameBadge.adjustsFontForContentSizeCategory = true
        frameBadge.textColor = DebugSwiftTheme.Colors.accent
        frameBadge.backgroundColor = DebugSwiftTheme.Colors.interactiveSurface
        frameBadge.layer.cornerRadius = DebugSwiftTheme.Radius.small
        frameBadge.layer.masksToBounds = true
        frameBadge.textAlignment = .center
        frameBadge.setContentHuggingPriority(.required, for: .horizontal)

        symbolLabel.font = UIFontMetrics(forTextStyle: .body).scaledFont(
            for: .monospacedSystemFont(ofSize: 13, weight: .medium)
        )
        symbolLabel.textColor = DebugSwiftTheme.Colors.primaryText
        symbolLabel.adjustsFontForContentSizeCategory = true
        symbolLabel.numberOfLines = 0
        symbolLabel.lineBreakMode = .byWordWrapping

        detailLabel.font = UIFontMetrics(forTextStyle: .caption1).scaledFont(
            for: .monospacedSystemFont(ofSize: 11, weight: .regular)
        )
        detailLabel.textColor = DebugSwiftTheme.Colors.secondaryText
        detailLabel.adjustsFontForContentSizeCategory = true
        detailLabel.numberOfLines = 0
        detailLabel.lineBreakMode = .byCharWrapping

        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.axis = .vertical
        contentStack.alignment = .leading
        contentStack.spacing = 8
        contentStack.setCustomSpacing(10, after: frameBadge)

        contentView.addSubview(cardView)
        cardView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            cardView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 4),
            cardView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -4),

            contentStack.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 14),
            contentStack.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -14),
            contentStack.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 12),
            contentStack.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -12),

            frameBadge.heightAnchor.constraint(greaterThanOrEqualToConstant: 22)
        ])
    }
}

private final class CrashFrameBadgeLabel: UILabel {
    private let insets = UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)

    override func drawText(in rect: CGRect) {
        super.drawText(in: rect.inset(by: insets))
    }

    override var intrinsicContentSize: CGSize {
        let size = super.intrinsicContentSize
        return CGSize(width: size.width + insets.left + insets.right, height: size.height + insets.top + insets.bottom)
    }
}

final class CrashDetailSectionHeaderView: UITableViewHeaderFooterView {
    static let identifier = "CrashDetailSectionHeaderView"

    private let titleLabel = UILabel()
    private let countLabel = UILabel()

    override init(reuseIdentifier: String?) {
        super.init(reuseIdentifier: reuseIdentifier)
        setupViews()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(title: String, count: Int) {
        titleLabel.text = title
        countLabel.text = "\(count)"
        countLabel.isHidden = count == 0
    }

    private func setupViews() {
        contentView.backgroundColor = DebugSwiftTheme.Colors.canvas

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = UIFontMetrics(forTextStyle: .headline).scaledFont(
            for: .systemFont(ofSize: 15, weight: .semibold)
        )
        titleLabel.textColor = DebugSwiftTheme.Colors.secondaryText
        titleLabel.adjustsFontForContentSizeCategory = true

        countLabel.translatesAutoresizingMaskIntoConstraints = false
        countLabel.font = UIFontMetrics(forTextStyle: .caption2).scaledFont(
            for: .systemFont(ofSize: 11, weight: .semibold)
        )
        countLabel.textColor = DebugSwiftTheme.Colors.secondaryText
        countLabel.adjustsFontForContentSizeCategory = true
        countLabel.backgroundColor = DebugSwiftTheme.Colors.surface
        countLabel.textAlignment = .center
        countLabel.layer.cornerRadius = 10
        countLabel.layer.masksToBounds = true
        countLabel.setContentHuggingPriority(.required, for: .horizontal)

        contentView.addSubview(titleLabel)
        contentView.addSubview(countLabel)

        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: countLabel.leadingAnchor, constant: -8),
            titleLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 16),
            titleLabel.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8),

            countLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            countLabel.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
            countLabel.heightAnchor.constraint(equalToConstant: 20),
            countLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 24)
        ])
    }
}
