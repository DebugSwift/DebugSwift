//
//  EventDetailViewController.swift
//  DebugSwift
//
//  Created by DebugSwift on 2026.
//

import UIKit

// MARK: - Event Timeline

/// Shows one `DebugEvent`: source / domain / time tags and the payload as
/// pretty-printed, syntax-coloured JSON with a copy button.
final class EventDetailViewController: BaseController {

    // MARK: - Properties

    private let event: DebugEvent
    private let json: String

    private lazy var textView: UITextView = {
        let view = UITextView()
        view.isEditable = false
        view.backgroundColor = .black
        view.textContainerInset = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        view.alwaysBounceVertical = true
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()

    private lazy var tagsStack: UIStackView = {
        let stack = UIStackView()
        stack.axis = .horizontal
        stack.spacing = 8
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        return stack
    }()

    // MARK: - Init

    init(event: DebugEvent) {
        self.event = event
        self.json = JSONHighlighter.prettyJSON(for: event)
        super.init()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        title = event.title ?? "Event"
        view.backgroundColor = .black
        setupLayout()
        setupTags()
        textView.attributedText = JSONHighlighter.attributedString(
            from: json,
            font: .monospacedSystemFont(ofSize: 12, weight: .regular)
        )
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "Copy",
            style: .plain,
            target: self,
            action: #selector(copyJSON)
        )
    }

    // MARK: - Setup

    private func setupLayout() {
        view.addSubview(tagsStack)
        view.addSubview(textView)
        NSLayoutConstraint.activate([
            tagsStack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            tagsStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            tagsStack.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -16),
            textView.topAnchor.constraint(equalTo: tagsStack.bottomAnchor, constant: 12),
            textView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            textView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            textView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    private func setupTags() {
        if let source = event.source { tagsStack.addArrangedSubview(makeTag(source, color: .systemGray)) }
        tagsStack.addArrangedSubview(makeTag(event.domain.rawValue.capitalized, color: .systemPink))
        tagsStack.addArrangedSubview(makeTag(Self.timeFormatter.string(from: event.timestamp), color: .systemTeal))
    }

    private func makeTag(_ text: String, color: UIColor) -> UIView {
        let label = PaddedLabel()
        label.text = text
        label.font = .systemFont(ofSize: 11, weight: .semibold)
        label.textColor = .white
        label.backgroundColor = color.withAlphaComponent(0.25)
        label.layer.cornerRadius = 4
        label.layer.masksToBounds = true
        return label
    }

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss.SSS"
        return formatter
    }()

    // MARK: - Actions

    @objc private func copyJSON() {
        UIPasteboard.general.string = json
        navigationItem.rightBarButtonItem?.title = "Copied"
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            self?.navigationItem.rightBarButtonItem?.title = "Copy"
        }
    }
}

// MARK: - PaddedLabel

private final class PaddedLabel: UILabel {
    override var intrinsicContentSize: CGSize {
        let size = super.intrinsicContentSize
        return CGSize(width: size.width + 16, height: size.height + 6)
    }

    override func drawText(in rect: CGRect) {
        super.drawText(in: rect.insetBy(dx: 8, dy: 3))
    }
}
