import UIKit

@MainActor
final class LocationSectionHeaderView: UIView {
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(title: String, subtitle: String) {
        titleLabel.text = title
        subtitleLabel.text = subtitle
    }

    private func setup() {
        backgroundColor = DebugSwiftTheme.Colors.canvas

        titleLabel.font = UIFontMetrics(forTextStyle: .headline).scaledFont(
            for: .systemFont(ofSize: 17, weight: .semibold)
        )
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = DebugSwiftTheme.Colors.primaryText

        subtitleLabel.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(
            for: .systemFont(ofSize: 13)
        )
        subtitleLabel.adjustsFontForContentSizeCategory = true
        subtitleLabel.textColor = DebugSwiftTheme.Colors.secondaryText
        subtitleLabel.numberOfLines = 2

        let stack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.spacing = DebugSwiftTheme.Spacing.xSmall
        addSubview(stack)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: DebugSwiftTheme.Spacing.large),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -DebugSwiftTheme.Spacing.large),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: DebugSwiftTheme.Spacing.medium),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -DebugSwiftTheme.Spacing.small)
        ])
    }
}
