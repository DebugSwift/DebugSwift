//
//  NetworkBreakpointRuleEditViewController.swift
//  DebugSwift
//
//  Created by Adjie Satryo Pamungkas on 18/12/26.
//

import UIKit

final class NetworkBreakpointRuleEditViewController: BaseTableController {
    private enum Section: Int, CaseIterable {
        case target
        case phases
        case delete
    }

    private let existingRule: NetworkBreakpointRule?
    private let onSave: (NetworkBreakpointRule) -> Void
    private let onDelete: ((UUID) -> Void)?

    private var urlPattern: String
    private var httpMethod: HTTPMethod?
    private var breakOnRequest: Bool
    private var breakOnResponse: Bool

    private let urlField = UITextField()
    private let requestSwitch = UISwitch()
    private let responseSwitch = UISwitch()

    private var isFormValid: Bool {
        !urlPattern.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && (breakOnRequest || breakOnResponse)
    }

    private var hasUnsavedChanges: Bool {
        guard let existingRule else {
            return !urlPattern.isEmpty || httpMethod != nil
        }
        return urlPattern != existingRule.urlPattern
            || httpMethod != existingRule.httpMethod
            || breakOnRequest != existingRule.breakOnRequest
            || breakOnResponse != existingRule.breakOnResponse
    }

    init(
        rule: NetworkBreakpointRule?,
        onSave: @escaping (NetworkBreakpointRule) -> Void,
        onDelete: ((UUID) -> Void)? = nil
    ) {
        self.existingRule = rule
        self.onSave = onSave
        self.onDelete = onDelete
        self.urlPattern = rule?.urlPattern ?? ""
        self.httpMethod = rule?.httpMethod
        self.breakOnRequest = rule?.breakOnRequest ?? true
        self.breakOnResponse = rule?.breakOnResponse ?? true
        super.init(style: .insetGrouped)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        updateSaveButtonState()
    }

    private func setupUI() {
        title = existingRule == nil ? "New Breakpoint" : "Edit Breakpoint"
        view.backgroundColor = .black
        tableView.backgroundColor = .black
        tableView.separatorColor = DebugSwiftTheme.Colors.separator
        tableView.keyboardDismissMode = .interactive

        navigationItem.leftBarButtonItem = UIBarButtonItem(
            title: "Cancel",
            style: .plain,
            target: self,
            action: #selector(cancelTapped)
        )
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "Save",
            style: .done,
            target: self,
            action: #selector(saveTapped)
        )

        urlField.placeholder = "https://api.example.com/v1/*"
        urlField.text = urlPattern
        urlField.textColor = DebugSwiftTheme.Colors.primaryText
        urlField.font = UIFontMetrics(forTextStyle: .body).scaledFont(
            for: .monospacedSystemFont(ofSize: 14, weight: .regular)
        )
        urlField.adjustsFontForContentSizeCategory = true
        urlField.keyboardType = .URL
        urlField.autocapitalizationType = .none
        urlField.autocorrectionType = .no
        urlField.clearButtonMode = .whileEditing
        urlField.addTarget(self, action: #selector(urlPatternChanged), for: .editingChanged)

        requestSwitch.isOn = breakOnRequest
        requestSwitch.addTarget(self, action: #selector(phaseSwitchChanged), for: .valueChanged)

        responseSwitch.isOn = breakOnResponse
        responseSwitch.addTarget(self, action: #selector(phaseSwitchChanged), for: .valueChanged)
    }

    private func updateSaveButtonState() {
        navigationItem.rightBarButtonItem?.isEnabled = isFormValid
        isModalInPresentation = hasUnsavedChanges
    }

    @objc private func urlPatternChanged() {
        urlPattern = urlField.text ?? ""
        updateSaveButtonState()
    }

    @objc private func phaseSwitchChanged() {
        breakOnRequest = requestSwitch.isOn
        breakOnResponse = responseSwitch.isOn
        updateSaveButtonState()
    }

    @objc private func cancelTapped() {
        guard hasUnsavedChanges else {
            dismiss(animated: true)
            return
        }
        let sheet = UIAlertController(title: nil, message: nil, preferredStyle: .actionSheet)
        sheet.addAction(UIAlertAction(title: "Discard Changes", style: .destructive) { [weak self] _ in
            self?.dismiss(animated: true)
        })
        sheet.addAction(UIAlertAction(title: "Keep Editing", style: .cancel))
        present(sheet, animated: true)
    }

    @objc private func saveTapped() {
        guard isFormValid else { return }
        let rule = NetworkBreakpointRule(
            id: existingRule?.id ?? UUID(),
            urlPattern: urlPattern.trimmingCharacters(in: .whitespacesAndNewlines),
            httpMethod: httpMethod,
            isEnabled: existingRule?.isEnabled ?? true,
            breakOnRequest: breakOnRequest,
            breakOnResponse: breakOnResponse,
            hitCount: existingRule?.hitCount ?? 0
        )
        onSave(rule)
        dismiss(animated: true)
    }

    private func showMethodPicker() {
        let sheet = UIAlertController(title: "HTTP Method", message: nil, preferredStyle: .actionSheet)
        sheet.addAction(UIAlertAction(title: "ANY", style: .default) { [weak self] _ in
            self?.httpMethod = nil
            self?.updateSaveButtonState()
            self?.tableView.reloadRows(at: [IndexPath(row: 1, section: Section.target.rawValue)], with: .none)
        })
        for method in HTTPMethod.allCases {
            sheet.addAction(UIAlertAction(title: method.rawValue, style: .default) { [weak self] _ in
                self?.httpMethod = method
                self?.updateSaveButtonState()
                self?.tableView.reloadRows(at: [IndexPath(row: 1, section: Section.target.rawValue)], with: .none)
            })
        }
        sheet.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(sheet, animated: true)
    }

    private func confirmDelete() {
        guard let existingRule else { return }
        let sheet = UIAlertController(
            title: "Delete Breakpoint?",
            message: existingRule.urlPattern,
            preferredStyle: .actionSheet
        )
        sheet.addAction(UIAlertAction(title: "Delete Breakpoint", style: .destructive) { [weak self] _ in
            self?.onDelete?(existingRule.id)
            self?.dismiss(animated: true)
        })
        sheet.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(sheet, animated: true)
    }

    // MARK: - UITableViewDataSource & Delegate

    override func numberOfSections(in tableView: UITableView) -> Int {
        existingRule == nil ? 2 : 3
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch Section(rawValue: section) {
        case .target: return 2
        case .phases: return 2
        case .delete: return 1
        case .none: return 0
        }
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch Section(rawValue: section) {
        case .target: return "Match Target"
        case .phases: return "Break On"
        case .delete, .none: return nil
        }
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        switch Section(rawValue: section) {
        case .target: return "Supports wildcards * (any sequence) and ? (single character)."
        case .phases: return "Select at least one phase to pause traffic."
        default: return nil
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .value1, reuseIdentifier: nil)
        cell.backgroundColor = DebugSwiftTheme.Colors.surface
        cell.textLabel?.textColor = DebugSwiftTheme.Colors.primaryText
        cell.detailTextLabel?.textColor = DebugSwiftTheme.Colors.secondaryText
        cell.selectionStyle = .none

        switch Section(rawValue: indexPath.section) {
        case .target:
            if indexPath.row == 0 {
                embedTextField(urlField, in: cell)
            } else {
                cell.textLabel?.text = "HTTP Method"
                cell.detailTextLabel?.text = httpMethod?.rawValue ?? "ANY"
                cell.accessoryType = .disclosureIndicator
                cell.selectionStyle = .default
            }

        case .phases:
            if indexPath.row == 0 {
                cell.textLabel?.text = "Request"
                cell.accessoryView = requestSwitch
            } else {
                cell.textLabel?.text = "Response"
                cell.accessoryView = responseSwitch
            }

        case .delete:
            cell.textLabel?.text = "Delete Breakpoint"
            cell.textLabel?.textColor = DebugSwiftTheme.Colors.danger
            cell.textLabel?.textAlignment = .center
            cell.selectionStyle = .default

        case .none:
            break
        }
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        switch Section(rawValue: indexPath.section) {
        case .target where indexPath.row == 1:
            showMethodPicker()
        case .delete:
            confirmDelete()
        default:
            break
        }
    }

    private func embedTextField(_ textField: UITextField, in cell: UITableViewCell) {
        textField.translatesAutoresizingMaskIntoConstraints = false
        cell.contentView.addSubview(textField)
        NSLayoutConstraint.activate([
            textField.topAnchor.constraint(equalTo: cell.contentView.topAnchor, constant: 10),
            textField.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor, constant: -10),
            textField.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor, constant: 16),
            textField.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor, constant: -16)
        ])
    }
}
