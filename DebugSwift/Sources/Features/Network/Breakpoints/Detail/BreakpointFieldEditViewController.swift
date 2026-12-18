//
//  BreakpointFieldEditViewController.swift
//  DebugSwift
//
//  Created by Adjie Satryo Pamungkas on 18/12/26.
//

import UIKit

final class BreakpointFieldEditViewController: UITableViewController {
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
