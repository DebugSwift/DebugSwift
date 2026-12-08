//
//  LogsViewController.swift
//  DebugSwift
//

import UIKit

final class LogsViewController: BaseController {
    private let logText: String
    private let screenTitle: String

    private let textView: UITextView = {
        let textView = UITextView()
        textView.translatesAutoresizingMaskIntoConstraints = false
        textView.backgroundColor = DebugSwiftTheme.Colors.surface
        textView.textColor = DebugSwiftTheme.Colors.primaryText
        textView.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(
            for: .monospacedSystemFont(ofSize: 12, weight: .regular)
        )
        textView.adjustsFontForContentSizeCategory = true
        textView.isEditable = false
        textView.isSelectable = true
        textView.textContainerInset = UIEdgeInsets(top: 16, left: 14, bottom: 16, right: 14)
        textView.textContainer.lineFragmentPadding = 0
        textView.layer.cornerRadius = DebugSwiftTheme.Radius.medium
        textView.layer.cornerCurve = .continuous
        textView.layer.borderWidth = 1
        textView.layer.borderColor = DebugSwiftTheme.Colors.separator
            .resolvedColor(with: textView.traitCollection)
            .cgColor
        textView.accessibilityIdentifier = "DebugSwift.crash.log.text"
        return textView
    }()

    private let emptyStateLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = "No log output was captured for this crash."
        label.textColor = DebugSwiftTheme.Colors.secondaryText
        label.font = .preferredFont(forTextStyle: .body)
        label.textAlignment = .center
        label.numberOfLines = 0
        label.isHidden = true
        return label
    }()

    private var shareButton: UIBarButtonItem?

    init(text: String, title: String = "Logs") {
        logText = text
        screenTitle = title
        super.init()
        self.title = title
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupNavigationItems()
    }

    private func setupUI() {
        view.backgroundColor = DebugSwiftTheme.Colors.canvas

        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.lineSpacing = 3
        textView.attributedText = NSAttributedString(
            string: logText,
            attributes: [
                .font: textView.font ?? UIFont.monospacedSystemFont(ofSize: 12, weight: .regular),
                .foregroundColor: DebugSwiftTheme.Colors.primaryText,
                .paragraphStyle: paragraphStyle
            ]
        )

        textView.isHidden = logText.isEmpty
        emptyStateLabel.isHidden = !logText.isEmpty

        view.addSubview(textView)
        view.addSubview(emptyStateLabel)

        NSLayoutConstraint.activate([
            textView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            textView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            textView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            textView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12),

            emptyStateLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 32),
            emptyStateLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -32),
            emptyStateLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }

    private func setupNavigationItems() {
        let copyButton = UIBarButtonItem(
            image: UIImage(systemName: "doc.on.doc"),
            style: .plain,
            target: self,
            action: #selector(copyLog)
        )
        copyButton.accessibilityLabel = "Copy \(screenTitle)"
        copyButton.isEnabled = !logText.isEmpty

        let share = UIBarButtonItem(
            barButtonSystemItem: .action,
            target: self,
            action: #selector(shareLog)
        )
        share.accessibilityLabel = "Share \(screenTitle)"
        share.isEnabled = !logText.isEmpty
        shareButton = share
        navigationItem.rightBarButtonItems = [share, copyButton]
    }

    @objc private func copyLog() {
        guard !logText.isEmpty else { return }
        UIPasteboard.general.string = logText
        showAlert(with: "Crash log copied to clipboard.", title: "Copied")
    }

    @objc private func shareLog() {
        guard !logText.isEmpty else { return }
        let activity = UIActivityViewController(activityItems: [logText], applicationActivities: nil)
        if let popover = activity.popoverPresentationController {
            popover.barButtonItem = shareButton
        }
        present(activity, animated: true)
    }
}
