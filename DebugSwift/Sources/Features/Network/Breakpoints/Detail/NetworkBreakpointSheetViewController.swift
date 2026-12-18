//
//  NetworkBreakpointSheetViewController.swift
//  DebugSwift
//
//  Created by Adjie Satryo Pamungkas on 18/12/26.
//

import UIKit

final class NetworkBreakpointSheetViewController: UITableViewController {
    struct HeaderItem: Equatable, Sendable {
        var key: String
        var value: String
    }

    struct Snapshot: Equatable, Sendable {
        var phase: BreakpointPhase
        var method: String
        var endpoint: String
        var statusCode: Int?
        var headers: [HeaderItem]
        var body: String
        var rawBodyData: Data?
        var isBinaryBody: Bool
        var isBodyModified: Bool
        var remainingSeconds: Int

        init(
            phase: BreakpointPhase,
            method: String,
            endpoint: String,
            statusCode: Int?,
            headers: [HeaderItem],
            body: String,
            rawBodyData: Data? = nil,
            isBinaryBody: Bool = false,
            isBodyModified: Bool = false,
            remainingSeconds: Int
        ) {
            self.phase = phase
            self.method = method
            self.endpoint = endpoint
            self.statusCode = statusCode
            self.headers = headers
            self.body = body
            self.rawBodyData = rawBodyData
            self.isBinaryBody = isBinaryBody
            self.isBodyModified = isBodyModified
            self.remainingSeconds = remainingSeconds
        }

        func hasEdits(comparedTo original: Snapshot) -> Bool {
            statusCode != original.statusCode
                || headers != original.headers
                || isBodyModified
        }
    }

    private enum Section: Int {
        case overview
        case headers
        case body
    }

    var onExecute: ((Snapshot) -> Void)?
    var onCancel: (() -> Void)?
    var onAbort: (() -> Void)?
    var onMinimize: (() -> Void)?

    private var originalSnapshot: Snapshot
    private var snapshot: Snapshot
    private var isModified = false

    var currentSnapshot: Snapshot { snapshot }

    private let statusCodeField = UITextField()
    private let bodyTextView = UITextView()
    private var bodyKeyboardToolbar: UIToolbar?
    private var jsonStatusWorkItem: DispatchWorkItem?
    private weak var overviewDetailLabel: UILabel?
    private let codeFont = UIFontMetrics(forTextStyle: .footnote).scaledFont(
        for: .monospacedSystemFont(ofSize: 13, weight: .regular)
    )

    init(snapshot: Snapshot, originalSnapshot: Snapshot? = nil) {
        let baseline = originalSnapshot ?? snapshot
        self.originalSnapshot = baseline
        self.snapshot = snapshot
        self.isModified = snapshot.hasEdits(comparedTo: baseline)
        super.init(style: .insetGrouped)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    static func makePresentedNavigationController(
        snapshot: Snapshot,
        originalSnapshot: Snapshot? = nil,
        configure: (NetworkBreakpointSheetViewController) -> Void = { _ in }
    ) -> UINavigationController {
        let controller = NetworkBreakpointSheetViewController(
            snapshot: snapshot,
            originalSnapshot: originalSnapshot
        )
        configure(controller)
        let nav = UINavigationController(rootViewController: controller)
        nav.overrideUserInterfaceStyle = .dark
        nav.isToolbarHidden = false
        nav.modalPresentationStyle = .pageSheet
        nav.presentationController?.delegate = controller
        if #available(iOS 15.0, *), let sheet = nav.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
        return nav
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        refreshAllUI()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setToolbarHidden(false, animated: animated)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        jsonStatusWorkItem?.cancel()
        jsonStatusWorkItem = nil
    }

    func applySnapshot(_ newSnapshot: Snapshot, originalSnapshot: Snapshot? = nil) {
        let baseline = originalSnapshot ?? newSnapshot
        self.originalSnapshot = baseline
        self.snapshot = newSnapshot
        self.isModified = newSnapshot.hasEdits(comparedTo: baseline)
        refreshAllUI()
    }

    func updateCountdown(_ remainingSeconds: Int) {
        snapshot.remainingSeconds = remainingSeconds
        if let label = overviewDetailLabel {
            applyOverviewSubtitle(to: label)
        }
    }

    private func applyOverviewSubtitle(to label: UILabel?) {
        let seconds = max(0, snapshot.remainingSeconds)
        let timeText = seconds <= 10 ? "Auto-resume in \(seconds)s" : "\(seconds)s"
        var meta = [snapshot.method.uppercased(), snapshot.phase.rawValue, timeText]
        if isModified { meta.append("Modified") }
        label?.text = meta.joined(separator: " · ")
        if seconds <= 5 {
            label?.textColor = .systemRed
        } else if seconds <= 10 {
            label?.textColor = .systemOrange
        } else {
            label?.textColor = isModified ? .systemYellow : .secondaryLabel
        }
    }

    // MARK: - Setup

    private func setupUI() {
        view.backgroundColor = .systemGroupedBackground
        tableView.backgroundColor = .systemGroupedBackground
        tableView.keyboardDismissMode = .interactive

        let minimizeButton = UIBarButtonItem(
            image: UIImage(systemName: "chevron.down"),
            style: .plain,
            target: self,
            action: #selector(minimizeTapped)
        )
        minimizeButton.accessibilityLabel = "Minimize"
        navigationItem.leftBarButtonItem = minimizeButton

        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "Execute",
            style: .done,
            target: self,
            action: #selector(executeTapped)
        )

        let cancelItem = UIBarButtonItem(
            title: "Cancel",
            style: .plain,
            target: self,
            action: #selector(cancelTapped)
        )
        let abortItem = UIBarButtonItem(
            title: "Abort",
            style: .plain,
            target: self,
            action: #selector(abortTapped)
        )
        abortItem.tintColor = .systemRed
        toolbarItems = [
            cancelItem,
            UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil),
            abortItem
        ]

        statusCodeField.keyboardType = .asciiCapableNumberPad
        statusCodeField.textAlignment = .right
        statusCodeField.placeholder = "200"
        statusCodeField.font = UIFontMetrics(forTextStyle: .body).scaledFont(
            for: .monospacedDigitSystemFont(ofSize: 15, weight: .semibold)
        )
        statusCodeField.adjustsFontForContentSizeCategory = true
        statusCodeField.addTarget(self, action: #selector(statusCodeChanged), for: .editingChanged)
        statusCodeField.translatesAutoresizingMaskIntoConstraints = false
        statusCodeField.widthAnchor.constraint(equalToConstant: 80).isActive = true

        let statusToolbar = UIToolbar()
        statusToolbar.sizeToFit()
        statusToolbar.items = [
            UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil),
            UIBarButtonItem(title: "Done", style: .done, target: self, action: #selector(dismissKeyboard))
        ]
        statusCodeField.inputAccessoryView = statusToolbar

        bodyTextView.backgroundColor = .clear
        bodyTextView.textColor = .label
        bodyTextView.font = codeFont
        bodyTextView.adjustsFontForContentSizeCategory = true
        bodyTextView.autocapitalizationType = .none
        bodyTextView.autocorrectionType = .no
        bodyTextView.smartQuotesType = .no
        bodyTextView.smartDashesType = .no
        bodyTextView.delegate = self
        bodyTextView.translatesAutoresizingMaskIntoConstraints = false
        bodyTextView.heightAnchor.constraint(greaterThanOrEqualToConstant: 220).isActive = true

        let kbToolbar = UIToolbar()
        kbToolbar.sizeToFit()
        kbToolbar.items = [
            UIBarButtonItem(title: "Format JSON", style: .plain, target: self, action: #selector(formatJSONTapped)),
            UIBarButtonItem(title: "Copy", style: .plain, target: self, action: #selector(copyBodyTapped)),
            UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil),
            UIBarButtonItem(title: "Done", style: .done, target: self, action: #selector(dismissKeyboard))
        ]
        bodyKeyboardToolbar = kbToolbar
        bodyTextView.inputAccessoryView = kbToolbar
    }

    // MARK: - Refresh

    private func refreshAllUI() {
        jsonStatusWorkItem?.cancel()
        jsonStatusWorkItem = nil
        title = snapshot.phase == .request ? "Edit Request" : "Edit Response"
        navigationItem.rightBarButtonItem?.isEnabled = true
        bodyTextView.isEditable = !snapshot.isBinaryBody
        bodyTextView.inputAccessoryView = snapshot.isBinaryBody ? nil : bodyKeyboardToolbar
        applyHighlightedBody(snapshot.body)
        tableView.reloadData()
    }

    private func reloadAfterHeaderChange() {
        isModified = snapshot.hasEdits(comparedTo: originalSnapshot)
        navigationItem.rightBarButtonItem?.isEnabled = true
        tableView.reloadData()
    }

    private func applyHighlightedBody(_ text: String) {
        if snapshot.isBinaryBody {
            bodyTextView.attributedText = NSAttributedString(
                string: text,
                attributes: [.font: codeFont, .foregroundColor: UIColor.secondaryLabel]
            )
            return
        }
        if !text.isEmpty,
           let data = text.data(using: .utf8),
           (try? JSONSerialization.jsonObject(with: data)) != nil {
            bodyTextView.attributedText = JSONHighlighter.attributedString(from: text, font: codeFont)
        } else {
            bodyTextView.attributedText = NSAttributedString(
                string: text,
                attributes: [.font: codeFont, .foregroundColor: UIColor.label]
            )
        }
    }

    private func jsonStatusDescription(for current: Snapshot) -> String {
        if current.isBinaryBody {
            return "Binary payload (read-only — raw bytes preserved on Execute)"
        }
        let trimmed = current.body.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "Empty body" }
        if let data = trimmed.data(using: .utf8), (try? JSONSerialization.jsonObject(with: data)) != nil {
            return "Valid JSON"
        }
        return "Plain text / non-JSON"
    }

    private func makeResetButton() -> UIButton {
        let resetButton = UIButton(type: .system)
        resetButton.setTitle("Reset", for: .normal)
        resetButton.sizeToFit()
        resetButton.addTarget(self, action: #selector(resetEditsTapped), for: .touchUpInside)
        return resetButton
    }

    private func syncModificationStateUI(updateBodyFooter: Bool = false) {
        isModified = snapshot.hasEdits(comparedTo: originalSnapshot)
        applyOverviewSubtitle(to: overviewDetailLabel)

        if let overviewCell = tableView.cellForRow(at: IndexPath(row: 0, section: Section.overview.rawValue)) {
            if isModified, overviewCell.accessoryView == nil {
                overviewCell.accessoryView = makeResetButton()
            } else if !isModified, overviewCell.accessoryView != nil {
                overviewCell.accessoryView = nil
            }
        }

        guard updateBodyFooter else { return }
        jsonStatusWorkItem?.cancel()
        let currentSnapshot = snapshot
        let workItem = DispatchWorkItem { [weak self] in
            guard let self,
                  let footer = self.tableView.footerView(forSection: Section.body.rawValue) else { return }
            footer.textLabel?.text = self.jsonStatusDescription(for: currentSnapshot)
            footer.setNeedsLayout()
        }
        jsonStatusWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: workItem)
    }

    // MARK: - Actions

    @objc private func minimizeTapped() {
        onMinimize?()
    }

    @objc private func executeTapped() {
        view.endEditing(true)
        onExecute?(snapshot)
    }

    @objc private func cancelTapped() {
        view.endEditing(true)
        onCancel?()
    }

    @objc private func abortTapped() {
        guard isModified else {
            onAbort?()
            return
        }
        let sheet = UIAlertController(
            title: "Abort Request?",
            message: "Unsaved changes will be discarded.",
            preferredStyle: .actionSheet
        )
        sheet.addAction(UIAlertAction(title: "Abort Request", style: .destructive) { [weak self] _ in
            self?.onAbort?()
        })
        sheet.addAction(UIAlertAction(title: "Keep Editing", style: .cancel))
        present(sheet, animated: true)
    }

    @objc private func formatJSONTapped() {
        guard !snapshot.isBinaryBody else { return }
        let source = bodyTextView.text ?? ""
        guard let data = source.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data),
              let pretty = try? JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys]),
              let formatted = String(data: pretty, encoding: .utf8) else {
            return
        }
        snapshot.body = formatted
        snapshot.isBodyModified = formatted != originalSnapshot.body
        bodyTextView.attributedText = JSONHighlighter.attributedString(from: formatted, font: codeFont)
        syncModificationStateUI(updateBodyFooter: true)
    }

    @objc private func copyBodyTapped() {
        UIPasteboard.general.string = bodyTextView.text
    }

    @objc private func resetEditsTapped() {
        view.endEditing(true)
        let currentRemaining = snapshot.remainingSeconds
        snapshot = originalSnapshot
        snapshot.remainingSeconds = currentRemaining
        isModified = false
        refreshAllUI()
    }

    @objc private func statusCodeChanged() {
        let digits = (statusCodeField.text ?? "").filter(\.isNumber)
        let limited = String(digits.prefix(3))
        if statusCodeField.text != limited {
            statusCodeField.text = limited
        }
        if let code = Int(limited), (100...599).contains(code) {
            snapshot.statusCode = code
            statusCodeField.textColor = statusCodeColor(code)
            navigationItem.rightBarButtonItem?.isEnabled = true
            syncModificationStateUI()
        } else {
            statusCodeField.textColor = .label
            navigationItem.rightBarButtonItem?.isEnabled = false
        }
    }

    @objc private func dismissKeyboard() {
        view.endEditing(true)
    }

    // MARK: - UITableViewDataSource

    override func numberOfSections(in tableView: UITableView) -> Int {
        3
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch Section(rawValue: section) {
        case .overview:
            return snapshot.phase == .response ? 2 : 1
        case .headers:
            return snapshot.headers.count + 1
        case .body:
            return 1
        case .none:
            return 0
        }
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch Section(rawValue: section) {
        case .headers: return "Headers"
        case .body: return "Body"
        default: return nil
        }
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        guard Section(rawValue: section) == .body else { return nil }
        return jsonStatusDescription(for: snapshot)
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        switch Section(rawValue: indexPath.section) {
        case .overview:
            if indexPath.row == 0 {
                let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
                cell.selectionStyle = .none
                cell.imageView?.image = BreakpointRibbonState.active.iconImage()
                cell.textLabel?.text = snapshot.endpoint
                cell.textLabel?.font = UIFontMetrics(forTextStyle: .subheadline).scaledFont(
                    for: .monospacedSystemFont(ofSize: 13, weight: .semibold)
                )
                cell.textLabel?.adjustsFontForContentSizeCategory = true
                cell.textLabel?.numberOfLines = 2
                cell.textLabel?.lineBreakMode = .byTruncatingHead

                overviewDetailLabel = cell.detailTextLabel
                applyOverviewSubtitle(to: cell.detailTextLabel)

                if isModified {
                    cell.accessoryView = makeResetButton()
                }
                return cell
            } else {
                let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
                cell.selectionStyle = .none
                let code = snapshot.statusCode ?? 200
                cell.textLabel?.text = "HTTP Status Code"
                statusCodeField.text = "\(code)"
                statusCodeField.textColor = statusCodeColor(code)
                cell.contentView.addSubview(statusCodeField)
                NSLayoutConstraint.activate([
                    statusCodeField.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor),
                    statusCodeField.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor, constant: -16)
                ])
                return cell
            }

        case .headers:
            if indexPath.row == snapshot.headers.count {
                let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
                cell.textLabel?.text = "Add Header"
                cell.textLabel?.textColor = .systemBlue
                cell.imageView?.image = UIImage(systemName: "plus.circle.fill")
                cell.imageView?.tintColor = .systemBlue
                return cell
            }
            let item = snapshot.headers[indexPath.row]
            let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
            let line = NSMutableAttributedString(
                string: "\(item.key): ",
                attributes: [.font: codeFont, .foregroundColor: DebugSwiftTheme.Colors.cyan]
            )
            line.append(NSAttributedString(
                string: item.value,
                attributes: [.font: codeFont, .foregroundColor: UIColor.label]
            ))
            cell.textLabel?.attributedText = line
            cell.textLabel?.numberOfLines = 0
            cell.accessoryType = .disclosureIndicator
            return cell

        case .body:
            let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
            cell.selectionStyle = .none
            cell.contentView.addSubview(bodyTextView)
            NSLayoutConstraint.activate([
                bodyTextView.topAnchor.constraint(equalTo: cell.contentView.topAnchor, constant: 8),
                bodyTextView.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor, constant: -8),
                bodyTextView.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor, constant: 12),
                bodyTextView.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor, constant: -12)
            ])
            return cell

        case .none:
            return UITableViewCell()
        }
    }

    private func statusCodeColor(_ code: Int) -> UIColor {
        switch code {
        case 200..<300: return .systemGreen
        case 300..<400: return .systemBlue
        case 400..<500: return .systemOrange
        default: return .systemRed
        }
    }

    // MARK: - UITableViewDelegate

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)

        switch Section(rawValue: indexPath.section) {
        case .overview where indexPath.row == 1:
            statusCodeField.becomeFirstResponder()

        case .headers:
            if indexPath.row == snapshot.headers.count {
                let editor = BreakpointFieldEditViewController(
                    title: "Add Header",
                    key: "",
                    value: "",
                    isKeyEditable: true
                ) { [weak self] key, value in
                    guard let self, !key.isEmpty else { return }
                    self.snapshot.headers.append(HeaderItem(key: key, value: value))
                    self.reloadAfterHeaderChange()
                }
                navigationController?.pushViewController(editor, animated: true)
            } else {
                guard indexPath.row < snapshot.headers.count else { return }
                let item = snapshot.headers[indexPath.row]
                let editor = BreakpointFieldEditViewController(
                    title: "Edit Header",
                    key: item.key,
                    value: item.value,
                    isKeyEditable: true
                ) { [weak self] key, value in
                    guard let self, !key.isEmpty, indexPath.row < self.snapshot.headers.count else { return }
                    self.snapshot.headers[indexPath.row] = HeaderItem(key: key, value: value)
                    self.reloadAfterHeaderChange()
                }
                navigationController?.pushViewController(editor, animated: true)
            }

        default:
            break
        }
    }

    override func tableView(_ tableView: UITableView, canEditRowAt indexPath: IndexPath) -> Bool {
        Section(rawValue: indexPath.section) == .headers && indexPath.row < snapshot.headers.count
    }

    override func tableView(
        _ tableView: UITableView,
        commit editingStyle: UITableViewCell.EditingStyle,
        forRowAt indexPath: IndexPath
    ) {
        guard editingStyle == .delete, indexPath.row < snapshot.headers.count else { return }
        snapshot.headers.remove(at: indexPath.row)
        reloadAfterHeaderChange()
    }
}

extension NetworkBreakpointSheetViewController: UITextViewDelegate, UIAdaptivePresentationControllerDelegate {
    func textViewDidBeginEditing(_ textView: UITextView) {
        navigationController?.setToolbarHidden(true, animated: true)
    }

    func textViewDidEndEditing(_ textView: UITextView) {
        navigationController?.setToolbarHidden(false, animated: true)
    }

    func textViewDidChange(_ textView: UITextView) {
        guard !snapshot.isBinaryBody else { return }
        let updatedText = textView.text ?? ""
        snapshot.body = updatedText
        snapshot.isBodyModified = updatedText != originalSnapshot.body
        syncModificationStateUI(updateBodyFooter: true)
    }

    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        onMinimize?()
    }
}

// MARK: - Push-Based Field Editor

private final class BreakpointFieldEditViewController: UITableViewController {
    private let keyField = UITextField()
    private let valueTextView = UITextView()
    private let isKeyEditable: Bool
    private let onSave: (String, String) -> Void

    init(
        title: String,
        key: String,
        value: String,
        isKeyEditable: Bool,
        keyboardType: UIKeyboardType = .default,
        onSave: @escaping (String, String) -> Void
    ) {
        self.isKeyEditable = isKeyEditable
        self.onSave = onSave
        super.init(style: .insetGrouped)
        self.title = title
        keyField.text = key
        valueTextView.text = value
        valueTextView.keyboardType = keyboardType
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemGroupedBackground
        tableView.backgroundColor = .systemGroupedBackground

        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "Apply",
            style: .done,
            target: self,
            action: #selector(applyTapped)
        )

        keyField.placeholder = "Key"
        keyField.textColor = .label
        keyField.isEnabled = isKeyEditable
        keyField.autocapitalizationType = .none
        keyField.autocorrectionType = .no

        valueTextView.backgroundColor = .clear
        valueTextView.textColor = .label
        valueTextView.font = UIFontMetrics(forTextStyle: .body).scaledFont(
            for: .monospacedSystemFont(ofSize: 14, weight: .regular)
        )
        valueTextView.adjustsFontForContentSizeCategory = true
        valueTextView.autocapitalizationType = .none
        valueTextView.autocorrectionType = .no
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setToolbarHidden(true, animated: animated)
    }

    @objc private func applyTapped() {
        let key = keyField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        onSave(key, valueTextView.text ?? "")
        navigationController?.popViewController(animated: true)
    }

    override func numberOfSections(in tableView: UITableView) -> Int { 2 }
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { 1 }
    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        section == 0 ? "Key" : "Value"
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
        cell.selectionStyle = .none
        let target: UIView = indexPath.section == 0 ? keyField : valueTextView
        target.translatesAutoresizingMaskIntoConstraints = false
        cell.contentView.addSubview(target)
        NSLayoutConstraint.activate([
            target.topAnchor.constraint(equalTo: cell.contentView.topAnchor, constant: 10),
            target.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor, constant: -10),
            target.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor, constant: 16),
            target.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor, constant: -16),
            target.heightAnchor.constraint(greaterThanOrEqualToConstant: indexPath.section == 0 ? 28 : 110)
        ])
        return cell
    }
}
