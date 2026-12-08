import UIKit

@MainActor
final class OpenFileDescriptorCell: UITableViewCell {
    static let identifier = "OpenFileDescriptorCell"

    private let cardView = UIView()
    private let descriptorLabel = UILabel()
    private let pathLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupViews()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(with file: OpenFileDescriptor) {
        descriptorLabel.text = "fd \(file.descriptor) [\(file.fileType.rawValue)]"
        descriptorLabel.textColor = color(for: file.fileType)
        pathLabel.text = file.path
        accessibilityIdentifier = "DebugSwift.performance.openFile.\(file.descriptor)"
        accessibilityLabel = "File descriptor \(file.descriptor), \(file.fileType.rawValue)"
        accessibilityValue = file.path
    }

    private func setupViews() {
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        selectionStyle = .none
        isAccessibilityElement = true
        separatorInset = UIEdgeInsets(top: 0, left: 10_000, bottom: 0, right: 0)

        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.backgroundColor = DebugSwiftTheme.Colors.surface
        cardView.layer.cornerRadius = DebugSwiftTheme.Radius.medium
        cardView.layer.cornerCurve = .continuous

        descriptorLabel.translatesAutoresizingMaskIntoConstraints = false
        descriptorLabel.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(
            for: .monospacedSystemFont(ofSize: 13, weight: .medium)
        )
        descriptorLabel.adjustsFontForContentSizeCategory = true
        descriptorLabel.numberOfLines = 1
        descriptorLabel.isAccessibilityElement = false

        pathLabel.translatesAutoresizingMaskIntoConstraints = false
        pathLabel.font = UIFontMetrics(forTextStyle: .caption1).scaledFont(
            for: .monospacedSystemFont(ofSize: 11, weight: .regular)
        )
        pathLabel.textColor = DebugSwiftTheme.Colors.secondaryText
        pathLabel.adjustsFontForContentSizeCategory = true
        pathLabel.numberOfLines = 1
        pathLabel.lineBreakMode = .byTruncatingMiddle
        pathLabel.isAccessibilityElement = false

        let contentStack = UIStackView(arrangedSubviews: [descriptorLabel, pathLabel])
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.axis = .vertical
        contentStack.spacing = DebugSwiftTheme.Spacing.xSmall

        contentView.addSubview(cardView)
        cardView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            cardView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 3),
            cardView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -3),

            contentStack.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 12),
            contentStack.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -12),
            contentStack.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 10),
            contentStack.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -10)
        ])
    }

    private func color(for type: OpenFileDescriptor.FileType) -> UIColor {
        switch type {
        case .readOnly: return .systemGreen
        case .writeOnly: return .systemRed
        case .readWrite: return .systemYellow
        }
    }
}
