import UIKit

@MainActor
protocol DeviceInfoCellDelegate: AnyObject {
    func deviceInfoCell(_ cell: DeviceInfoCell, didRequestCopy value: String)
}

@MainActor
final class DeviceInfoCell: UITableViewCell {
    static let identifier = "DeviceInfoCell"

    weak var delegate: DeviceInfoCellDelegate?
    private(set) var info: UserInfo.Info?

    let titleLabel = UILabel()
    let valueLabel = UILabel()
    private let copyButton = UIButton(type: .system)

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
        info = nil
        copyButton.accessibilityLabel = nil
    }

    func configure(with info: UserInfo.Info) {
        self.info = info
        titleLabel.text = info.title.trimmingCharacters(in: CharacterSet(charactersIn: ":"))
        valueLabel.text = info.detail
        valueLabel.font = usesMonospacedValue(for: info)
            ? UIFontMetrics(forTextStyle: .footnote).scaledFont(
                for: .monospacedSystemFont(ofSize: 13, weight: .regular)
            )
            : UIFontMetrics(forTextStyle: .body).scaledFont(
                for: .systemFont(ofSize: 16, weight: .medium)
            )
        copyButton.accessibilityLabel = "Copy \(titleLabel.text ?? "device information")"
        accessibilityIdentifier = "DebugSwift.deviceInfo.\(titleLabel.text ?? "value")"
    }

    private func setupViews() {
        backgroundColor = DebugSwiftTheme.Colors.surface
        contentView.backgroundColor = DebugSwiftTheme.Colors.surface
        selectionStyle = .none

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(
            for: .systemFont(ofSize: 13, weight: .semibold)
        )
        titleLabel.textColor = DebugSwiftTheme.Colors.secondaryText
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.numberOfLines = 0
        titleLabel.isAccessibilityElement = true
        titleLabel.accessibilityTraits = .staticText

        valueLabel.translatesAutoresizingMaskIntoConstraints = false
        valueLabel.textColor = DebugSwiftTheme.Colors.primaryText
        valueLabel.adjustsFontForContentSizeCategory = true
        valueLabel.numberOfLines = 0
        valueLabel.lineBreakMode = .byWordWrapping
        valueLabel.isAccessibilityElement = true
        valueLabel.accessibilityTraits = .staticText

        let textStack = UIStackView(arrangedSubviews: [titleLabel, valueLabel])
        textStack.translatesAutoresizingMaskIntoConstraints = false
        textStack.axis = .vertical
        textStack.spacing = DebugSwiftTheme.Spacing.xSmall

        copyButton.translatesAutoresizingMaskIntoConstraints = false
        copyButton.setImage(UIImage(systemName: "doc.on.doc"), for: .normal)
        copyButton.tintColor = DebugSwiftTheme.Colors.accent
        copyButton.accessibilityHint = "Copies this value to the clipboard"
        copyButton.addTarget(self, action: #selector(copyButtonTapped), for: .touchUpInside)

        contentView.addSubview(textStack)
        contentView.addSubview(copyButton)

        NSLayoutConstraint.activate([
            textStack.leadingAnchor.constraint(
                equalTo: contentView.leadingAnchor,
                constant: DebugSwiftTheme.Spacing.medium
            ),
            textStack.trailingAnchor.constraint(
                equalTo: copyButton.leadingAnchor,
                constant: -DebugSwiftTheme.Spacing.medium
            ),
            textStack.topAnchor.constraint(
                equalTo: contentView.topAnchor,
                constant: DebugSwiftTheme.Spacing.medium
            ),
            textStack.bottomAnchor.constraint(
                equalTo: contentView.bottomAnchor,
                constant: -DebugSwiftTheme.Spacing.medium
            ),
            copyButton.trailingAnchor.constraint(
                equalTo: contentView.trailingAnchor,
                constant: -DebugSwiftTheme.Spacing.small
            ),
            copyButton.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            copyButton.widthAnchor.constraint(equalToConstant: 44),
            copyButton.heightAnchor.constraint(equalToConstant: 44)
        ])
    }

    private func usesMonospacedValue(for info: UserInfo.Info) -> Bool {
        ["Bundle ID:", "Hardware Identifier:", "Vendor Identifier (IDFV):", "Push Token:"]
            .contains(info.title)
    }

    @objc private func copyButtonTapped() {
        guard let info else { return }
        delegate?.deviceInfoCell(self, didRequestCopy: info.detail)
    }
}
