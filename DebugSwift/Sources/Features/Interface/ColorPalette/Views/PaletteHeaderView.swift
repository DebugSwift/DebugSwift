import UIKit

@MainActor
final class PaletteHeaderView: UITableViewHeaderFooterView {
    static let identifier = "PaletteHeaderView"

    private let titleLabel = UILabel()
    private let detailLabel = UILabel()

    override init(reuseIdentifier: String?) {
        super.init(reuseIdentifier: reuseIdentifier)
        setupViews()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        titleLabel.text = nil
        detailLabel.text = nil
    }

    func configure(title: String, detail: String) {
        titleLabel.text = title
        detailLabel.text = detail
        accessibilityLabel = title
        accessibilityValue = detail
    }

    private func setupViews() {
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        backgroundView = UIView()
        backgroundView?.backgroundColor = .clear

        titleLabel.font = UIFontMetrics(forTextStyle: .subheadline).scaledFont(
            for: .systemFont(ofSize: 14, weight: .semibold)
        )
        titleLabel.textColor = DebugSwiftTheme.Colors.primaryText
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.numberOfLines = 0
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        detailLabel.font = UIFontMetrics(forTextStyle: .caption1).scaledFont(
            for: .systemFont(ofSize: 11, weight: .medium)
        )
        detailLabel.textColor = DebugSwiftTheme.Colors.secondaryText
        detailLabel.adjustsFontForContentSizeCategory = true
        detailLabel.textAlignment = .right
        detailLabel.numberOfLines = 1
        detailLabel.setContentHuggingPriority(.required, for: .horizontal)
        detailLabel.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(titleLabel)
        contentView.addSubview(detailLabel)
        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: DebugSwiftTheme.Spacing.large),
            titleLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: DebugSwiftTheme.Spacing.medium),
            titleLabel.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -DebugSwiftTheme.Spacing.small),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: detailLabel.leadingAnchor, constant: -DebugSwiftTheme.Spacing.small),

            detailLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -DebugSwiftTheme.Spacing.large),
            detailLabel.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor)
        ])
    }
}
