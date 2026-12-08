//
//  SuperCallViolationDetailViewController.swift
//  DebugSwift
//

import UIKit

private final class SuperCallViolationDetailCell: UITableViewCell {
    override init(style _: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: .subtitle, reuseIdentifier: reuseIdentifier)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

final class SuperCallViolationDetailViewController: BaseTableController {
    private let violation: SuperCallViolation

    private enum Section: Int, CaseIterable {
        case summary
        case detectionDetails
        case explanation
        case fix
    }

    init(violation: SuperCallViolation) {
        self.violation = violation
        super.init(style: .insetGrouped)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Violation Details"
        view.backgroundColor = DebugSwiftTheme.Colors.canvas
        tableView.backgroundColor = DebugSwiftTheme.Colors.canvas
        tableView.separatorColor = DebugSwiftTheme.Colors.separator
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 72
        tableView.register(
            SuperCallViolationDetailCell.self,
            forCellReuseIdentifier: "SuperCallViolationDetail"
        )

        let copyButton = UIBarButtonItem(
            image: UIImage(systemName: "doc.on.doc"),
            style: .plain,
            target: self,
            action: #selector(copyViolationDetails)
        )
        copyButton.accessibilityLabel = "Copy violation details"
        copyButton.accessibilityHint = "Copies the violation and suggested fix"
        navigationItem.rightBarButtonItem = copyButton
    }

    override func numberOfSections(in _: UITableView) -> Int {
        Section.allCases.count
    }

    override func tableView(_: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch Section(rawValue: section)! {
        case .summary, .explanation, .fix:
            return 1
        case .detectionDetails:
            return 4
        }
    }

    override func tableView(_: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch Section(rawValue: section)! {
        case .summary: return "Violation"
        case .detectionDetails: return "Detection Details"
        case .explanation: return "Why It Was Detected"
        case .fix: return "Suggested Fix"
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(
            withIdentifier: "SuperCallViolationDetail",
            for: indexPath
        )
        cell.backgroundColor = DebugSwiftTheme.Colors.surface
        cell.contentView.backgroundColor = DebugSwiftTheme.Colors.surface
        cell.selectionStyle = .none
        cell.textLabel?.font = UIFontMetrics(forTextStyle: .headline).scaledFont(
            for: .systemFont(ofSize: 16, weight: .semibold)
        )
        cell.textLabel?.textColor = DebugSwiftTheme.Colors.primaryText
        cell.textLabel?.adjustsFontForContentSizeCategory = true
        cell.textLabel?.numberOfLines = 0
        cell.detailTextLabel?.font = UIFontMetrics(forTextStyle: .body).scaledFont(
            for: .systemFont(ofSize: 15)
        )
        cell.detailTextLabel?.textColor = DebugSwiftTheme.Colors.secondaryText
        cell.detailTextLabel?.adjustsFontForContentSizeCategory = true
        cell.detailTextLabel?.numberOfLines = 0

        switch Section(rawValue: indexPath.section)! {
        case .summary:
            cell.textLabel?.text = "Missing superclass lifecycle call"
            cell.detailTextLabel?.text = "\(violation.className).\(violation.methodName)()"
        case .detectionDetails:
            let details = [
                ("Class", violation.className),
                ("Override", "\(violation.methodName)()"),
                ("Revealed by", "\(violation.revealedBy)()"),
                ("Detected", DateFormatter.localizedString(
                    from: violation.timestamp,
                    dateStyle: .medium,
                    timeStyle: .medium
                ))
            ]
            cell.textLabel?.text = details[indexPath.row].0
            cell.detailTextLabel?.text = details[indexPath.row].1
        case .explanation:
            cell.textLabel?.text = "The later \(violation.revealedBy)() callback ran without a recorded superclass call to \(violation.methodName)() for this controller instance."
            cell.textLabel?.font = UIFontMetrics(forTextStyle: .body).scaledFont(
                for: .systemFont(ofSize: 15)
            )
            cell.detailTextLabel?.text = nil
        case .fix:
            cell.textLabel?.text = "Add this call to the \(violation.className) override:"
            cell.detailTextLabel?.text = suggestedSuperCall
            cell.detailTextLabel?.font = UIFontMetrics(forTextStyle: .callout).scaledFont(
                for: .monospacedSystemFont(ofSize: 15, weight: .medium)
            )
            cell.detailTextLabel?.textColor = DebugSwiftTheme.Colors.accent
        }

        cell.accessibilityLabel = [cell.textLabel?.text, cell.detailTextLabel?.text]
            .compactMap { $0 }
            .joined(separator: ", ")
        return cell
    }

    private var suggestedSuperCall: String {
        switch violation.methodName {
        case "viewDidLoad": return "super.viewDidLoad()"
        case "viewWillAppear": return "super.viewWillAppear(animated)"
        case "viewDidAppear": return "super.viewDidAppear(animated)"
        case "viewWillDisappear": return "super.viewWillDisappear(animated)"
        case "viewDidDisappear": return "super.viewDidDisappear(animated)"
        default: return "super.\(violation.methodName)(...)"
        }
    }

    private var reportText: String {
        "\(violation.message)\nDetected: \(DateFormatter.localizedString(from: violation.timestamp, dateStyle: .medium, timeStyle: .medium))\nSuggested fix: \(suggestedSuperCall)"
    }

    @objc private func copyViolationDetails() {
        UIPasteboard.general.string = reportText
        let alert = UIAlertController(
            title: "Copied",
            message: "Violation details and the suggested fix were copied.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}
