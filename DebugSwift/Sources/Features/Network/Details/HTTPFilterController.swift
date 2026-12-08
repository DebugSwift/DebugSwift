//
//  HTTPFilterController.swift
//  DebugSwift
//
//  Created by DebugSwift on 2024.
//

import UIKit

final class HTTPFilterController: BaseTableController {
    
    // MARK: - Properties
    
    private var filter: HTTPRequestFilter
    private let onFilterChanged: (HTTPRequestFilter) -> Void
    
    private enum Section: Int, CaseIterable {
        case methods
        case statusCodes
        case contentTypes
        case responseTime
        case size
        case errorSuccess
        case hosts
        case timeRange
        
        var title: String {
            switch self {
            case .methods: return "HTTP METHODS"
            case .statusCodes: return "STATUS CODES"
            case .contentTypes: return "CONTENT TYPES"
            case .responseTime: return "RESPONSE TIME"
            case .size: return "RESPONSE SIZE"
            case .errorSuccess: return "SUCCESS/ERROR"
            case .hosts: return "HOSTS"
            case .timeRange: return "TIME RANGE"
            }
        }
    }
    
    private let httpMethods = ["GET", "POST", "PUT", "DELETE", "PATCH", "HEAD", "OPTIONS"]
    private let contentTypeOptions = ["json", "xml", "html", "image", "text", "video", "audio", "pdf"]
    
    // MARK: - Initialization
    
    init(currentFilter: HTTPRequestFilter, onFilterChanged: @escaping (HTTPRequestFilter) -> Void) {
        self.filter = currentFilter
        self.onFilterChanged = onFilterChanged
        super.init()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    // MARK: - Lifecycle
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
    }

    override func tableView(_ tableView: UITableView, willDisplayHeaderView view: UIView, forSection section: Int) {
        guard let header = view as? UITableViewHeaderFooterView else { return }
        header.textLabel?.textColor = DebugSwiftTheme.Colors.secondaryText
        header.textLabel?.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(
            for: .systemFont(ofSize: 13, weight: .semibold)
        )
        header.textLabel?.adjustsFontForContentSizeCategory = true
    }
    
    // MARK: - Setup
    
    private func setupUI() {
        title = "Filter Requests"
        tableView.estimatedRowHeight = 56
        tableView.rowHeight = UITableView.automaticDimension
        tableView.sectionHeaderHeight = UITableView.automaticDimension
        tableView.estimatedSectionHeaderHeight = 36
        tableView.sectionFooterHeight = 0
        
        setupNavigationBar()
        registerCells()
    }
    
    private func setupNavigationBar() {
        navigationItem.largeTitleDisplayMode = .never
        navigationItem.leftBarButtonItem = makeNavigationButton(
            image: "xmark",
            label: "Cancel filtering",
            hint: "Discard filter changes",
            identifier: "DebugSwift.filter.cancel",
            action: #selector(cancelTapped)
        )

        let applyButton = UIBarButtonItem(
            image: UIImage(systemName: "checkmark"),
            style: .done,
            target: self,
            action: #selector(applyTapped)
        )
        applyButton.tintColor = DebugSwiftTheme.Colors.accent
        applyButton.accessibilityLabel = "Apply request filters"
        applyButton.accessibilityHint = "Show requests that match the selected filters"
        applyButton.accessibilityIdentifier = "DebugSwift.filter.apply"

        let clearButton = UIBarButtonItem(
            title: "Clear",
            style: .plain,
            target: self,
            action: #selector(clearAllTapped)
        )
        clearButton.tintColor = DebugSwiftTheme.Colors.danger
        clearButton.accessibilityLabel = "Clear all request filters"
        clearButton.accessibilityHint = "Remove every selected filter"
        clearButton.accessibilityIdentifier = "DebugSwift.filter.clear"

        navigationItem.rightBarButtonItems = [
            applyButton,
            clearButton
        ]
    }

    private func makeNavigationButton(
        title: String? = nil,
        image: String? = nil,
        label: String,
        hint: String,
        identifier: String,
        action: Selector
    ) -> UIBarButtonItem {
        let button = UIButton(type: .system)
        button.frame = CGRect(x: 0, y: 0, width: title == nil ? 44 : 64, height: 44)
        button.setTitle(title, for: .normal)
        button.setImage(image.flatMap(UIImage.init(systemName:)), for: .normal)
        button.titleLabel?.font = UIFontMetrics(forTextStyle: .body).scaledFont(
            for: .systemFont(ofSize: 17, weight: .medium)
        )
        button.titleLabel?.adjustsFontForContentSizeCategory = true
        button.tintColor = DebugSwiftTheme.Colors.accent
        button.isAccessibilityElement = true
        button.accessibilityLabel = label
        button.accessibilityHint = hint
        button.accessibilityIdentifier = identifier
        button.addTarget(self, action: action, for: .touchUpInside)

        let item = UIBarButtonItem(customView: button)
        item.accessibilityLabel = label
        item.accessibilityHint = hint
        item.accessibilityIdentifier = identifier
        return item
    }
    
    private func registerCells() {
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "BasicCell")
        tableView.register(SwitchTableViewCell.self, forCellReuseIdentifier: "SwitchCell")
        tableView.register(TextFieldTableViewCell.self, forCellReuseIdentifier: "TextFieldCell")
    }
    
    // MARK: - Actions
    
    @objc private func cancelTapped() {
        dismiss(animated: true)
    }
    
    @objc private func applyTapped() {
        onFilterChanged(filter)
        dismiss(animated: true)
    }
    
    @objc private func clearAllTapped() {
        filter = HTTPRequestFilter()
        tableView.reloadData()
    }
    
    // MARK: - UITableViewDataSource
    
    override func numberOfSections(in tableView: UITableView) -> Int {
        return Section.allCases.count
    }
    
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        guard let section = Section(rawValue: section) else { return 0 }
        
        switch section {
        case .methods:
            return httpMethods.count
        case .statusCodes:
            return StatusCodeRange.allRanges.count
        case .contentTypes:
            return contentTypeOptions.count
        case .responseTime:
            return 2 // Min and Max
        case .size:
            return 2 // Min and Max
        case .errorSuccess:
            return 2 // Show errors only, Show success only
        case .hosts:
            return 1 // Text field for host filtering
        case .timeRange:
            return 2 // Last hour or last day
        }
    }
    
    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        return Section(rawValue: section)?.title
    }
    
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let section = Section(rawValue: indexPath.section) else {
            return UITableViewCell()
        }
        
        switch section {
        case .methods:
            return methodCell(for: indexPath)
        case .statusCodes:
            return statusCodeCell(for: indexPath)
        case .contentTypes:
            return contentTypeCell(for: indexPath)
        case .responseTime:
            return responseTimeCell(for: indexPath)
        case .size:
            return sizeCell(for: indexPath)
        case .errorSuccess:
            return errorSuccessCell(for: indexPath)
        case .hosts:
            return hostCell(for: indexPath)
        case .timeRange:
            return timeRangeCell(for: indexPath)
        }
    }
    
    // MARK: - Cell Creation Methods
    
    private func methodCell(for indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "BasicCell", for: indexPath)
        let method = httpMethods[indexPath.row]
        
        cell.textLabel?.text = method
        cell.textLabel?.textColor = DebugSwiftTheme.Colors.primaryText
        cell.textLabel?.font = DebugSwiftTheme.Typography.body
        cell.textLabel?.adjustsFontForContentSizeCategory = true
        cell.backgroundColor = DebugSwiftTheme.Colors.canvas
        let isSelected = filter.methods.contains(method)
        cell.accessoryType = isSelected ? .checkmark : .none
        cell.selectionStyle = .none
        cell.accessibilityValue = isSelected ? "Selected" : "Not selected"
        cell.accessibilityTraits = [.button, isSelected ? .selected : []]
        
        return cell
    }
    
    private func statusCodeCell(for indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "BasicCell", for: indexPath)
        let range = StatusCodeRange.allRanges[indexPath.row]
        
        cell.textLabel?.text = range.name
        cell.textLabel?.textColor = DebugSwiftTheme.Colors.primaryText
        cell.textLabel?.font = DebugSwiftTheme.Typography.body
        cell.textLabel?.adjustsFontForContentSizeCategory = true
        cell.backgroundColor = DebugSwiftTheme.Colors.canvas
        let isSelected = filter.statusCodeRanges.contains(where: { $0.min == range.min && $0.max == range.max })
        cell.accessoryType = isSelected ? .checkmark : .none
        cell.selectionStyle = .none
        cell.accessibilityValue = isSelected ? "Selected" : "Not selected"
        cell.accessibilityTraits = [.button, isSelected ? .selected : []]
        
        return cell
    }
    
    private func contentTypeCell(for indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "BasicCell", for: indexPath)
        let contentType = contentTypeOptions[indexPath.row]
        
        cell.textLabel?.text = contentType.uppercased()
        cell.textLabel?.textColor = DebugSwiftTheme.Colors.primaryText
        cell.textLabel?.font = DebugSwiftTheme.Typography.body
        cell.textLabel?.adjustsFontForContentSizeCategory = true
        cell.backgroundColor = DebugSwiftTheme.Colors.canvas
        let isSelected = filter.contentTypes.contains(contentType)
        cell.accessoryType = isSelected ? .checkmark : .none
        cell.selectionStyle = .none
        cell.accessibilityValue = isSelected ? "Selected" : "Not selected"
        cell.accessibilityTraits = [.button, isSelected ? .selected : []]
        
        return cell
    }
    
    private func responseTimeCell(for indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "TextFieldCell", for: indexPath) as! TextFieldTableViewCell
        
        if indexPath.row == 0 {
            cell.configure(
                title: "Min Response Time (s)",
                placeholder: "0.0",
                keyboardType: .decimalPad,
                currentValue: filter.minResponseTime?.description
            ) { [weak self] value in
                self?.filter.minResponseTime = Double(value)
            }
        } else {
            cell.configure(
                title: "Max Response Time (s)",
                placeholder: "10.0",
                keyboardType: .decimalPad,
                currentValue: filter.maxResponseTime?.description
            ) { [weak self] value in
                self?.filter.maxResponseTime = Double(value)
            }
        }
        
        return cell
    }
    
    private func sizeCell(for indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "TextFieldCell", for: indexPath) as! TextFieldTableViewCell
        
        if indexPath.row == 0 {
            cell.configure(
                title: "Min Size (bytes)",
                placeholder: "0",
                keyboardType: .numberPad,
                currentValue: filter.minSize?.description
            ) { [weak self] value in
                self?.filter.minSize = Int(value)
            }
        } else {
            cell.configure(
                title: "Max Size (bytes)",
                placeholder: "1000000",
                keyboardType: .numberPad,
                currentValue: filter.maxSize?.description
            ) { [weak self] value in
                self?.filter.maxSize = Int(value)
            }
        }
        
        return cell
    }
    
    private func errorSuccessCell(for indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "SwitchCell", for: indexPath) as! SwitchTableViewCell
        
        if indexPath.row == 0 {
            cell.configure(
                title: "Show Only Errors",
                isOn: filter.showOnlyErrors
            ) { [weak self] isOn in
                self?.filter.showOnlyErrors = isOn
                if isOn {
                    self?.filter.showOnlySuccessful = false
                    self?.tableView.reloadRows(at: [IndexPath(row: 1, section: indexPath.section)], with: .none)
                }
            }
        } else {
            cell.configure(
                title: "Show Only Successful",
                isOn: filter.showOnlySuccessful
            ) { [weak self] isOn in
                self?.filter.showOnlySuccessful = isOn
                if isOn {
                    self?.filter.showOnlyErrors = false
                    self?.tableView.reloadRows(at: [IndexPath(row: 0, section: indexPath.section)], with: .none)
                }
            }
        }
        
        return cell
    }
    
    private func hostCell(for indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "TextFieldCell", for: indexPath) as! TextFieldTableViewCell
        
        cell.configure(
            title: "Host Filter",
            placeholder: "api.example.com",
            keyboardType: .default,
            currentValue: filter.hostFilters.first
        ) { [weak self] value in
            self?.filter.hostFilters = value.isEmpty ? [] : [value]
        }
        
        return cell
    }
    
    private func timeRangeCell(for indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "BasicCell", for: indexPath)
        cell.backgroundColor = DebugSwiftTheme.Colors.canvas
        cell.textLabel?.textColor = DebugSwiftTheme.Colors.primaryText
        cell.textLabel?.font = DebugSwiftTheme.Typography.body
        cell.textLabel?.adjustsFontForContentSizeCategory = true
        cell.selectionStyle = .none
        
        let isSelected: Bool
        switch indexPath.row {
        case 0:
            cell.textLabel?.text = "Last Hour"
            isSelected = filter.timeRange?.displayName == "Last Hour"
        case 1:
            cell.textLabel?.text = "Last Day"
            isSelected = filter.timeRange?.displayName == "Last Day"
        default:
            cell.textLabel?.text = ""
            isSelected = false
        }
        
        cell.accessoryType = isSelected ? .checkmark : .none
        cell.accessibilityValue = isSelected ? "Selected" : "Not selected"
        cell.accessibilityTraits = [.button, isSelected ? .selected : []]
        
        return cell
    }
    
    // MARK: - UITableViewDelegate
    
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        
        guard let section = Section(rawValue: indexPath.section) else { return }
        
        switch section {
        case .methods:
            let method = httpMethods[indexPath.row]
            if filter.methods.contains(method) {
                filter.methods.remove(method)
            } else {
                filter.methods.insert(method)
            }
            tableView.reloadRows(at: [indexPath], with: .none)
            
        case .statusCodes:
            let range = StatusCodeRange.allRanges[indexPath.row]
            if let existingIndex = filter.statusCodeRanges.firstIndex(where: { $0.min == range.min && $0.max == range.max }) {
                filter.statusCodeRanges.remove(at: existingIndex)
            } else {
                filter.statusCodeRanges.append(range)
            }
            tableView.reloadRows(at: [indexPath], with: .none)
            
        case .contentTypes:
            let contentType = contentTypeOptions[indexPath.row]
            if filter.contentTypes.contains(contentType) {
                filter.contentTypes.remove(contentType)
            } else {
                filter.contentTypes.insert(contentType)
            }
            tableView.reloadRows(at: [indexPath], with: .none)
            
        case .timeRange:
            switch indexPath.row {
            case 0:
                filter.timeRange = .lastHour
            case 1:
                filter.timeRange = .lastDay
            default:
                break
            }
            tableView.reloadSections(IndexSet(integer: indexPath.section), with: .none)
            
        default:
            break
        }
    }
    
    // MARK: - Helper Methods
    
}

// MARK: - Supporting Cell Classes

final class SwitchTableViewCell: UITableViewCell {
    private let titleLabel = UILabel()
    private let switchControl = UISwitch()
    private var onValueChanged: ((Bool) -> Void)?
    
    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupCell()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private func setupCell() {
        backgroundColor = DebugSwiftTheme.Colors.canvas
        contentView.backgroundColor = DebugSwiftTheme.Colors.canvas
        selectionStyle = .none
        
        DebugSwiftTheme.apply(to: titleLabel, textStyle: .body)
        titleLabel.numberOfLines = 0
        titleLabel.isAccessibilityElement = false
        
        switchControl.addTarget(self, action: #selector(switchValueChanged), for: .valueChanged)
        switchControl.accessibilityIdentifier = "DebugSwift.filterSwitch"
        
        [titleLabel, switchControl].forEach {
            contentView.addSubview($0)
            $0.translatesAutoresizingMaskIntoConstraints = false
        }
        
        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            titleLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            
            switchControl.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
            switchControl.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: switchControl.leadingAnchor, constant: -12),
            contentView.heightAnchor.constraint(greaterThanOrEqualToConstant: 56)
        ])
    }
    
    func configure(title: String, isOn: Bool, onValueChanged: @escaping (Bool) -> Void) {
        titleLabel.text = title
        switchControl.isOn = isOn
        switchControl.accessibilityLabel = title
        switchControl.accessibilityValue = isOn ? "On" : "Off"
        self.onValueChanged = onValueChanged
    }
    
    @objc private func switchValueChanged() {
        switchControl.accessibilityValue = switchControl.isOn ? "On" : "Off"
        onValueChanged?(switchControl.isOn)
    }
}

final class TextFieldTableViewCell: UITableViewCell {
    private let titleLabel = UILabel()
    private let textField = UITextField()
    private var onTextChanged: ((String) -> Void)?
    
    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupCell()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private func setupCell() {
        backgroundColor = DebugSwiftTheme.Colors.canvas
        contentView.backgroundColor = DebugSwiftTheme.Colors.canvas
        selectionStyle = .none
        
        DebugSwiftTheme.apply(to: titleLabel, textStyle: .body)
        titleLabel.isAccessibilityElement = false
        
        textField.textColor = DebugSwiftTheme.Colors.primaryText
        textField.backgroundColor = DebugSwiftTheme.Colors.elevatedSurface
        textField.font = DebugSwiftTheme.Typography.body
        textField.adjustsFontForContentSizeCategory = true
        textField.layer.cornerRadius = DebugSwiftTheme.Radius.small
        textField.accessibilityIdentifier = "DebugSwift.filterValue"
        textField.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 0))
        textField.leftViewMode = .always
        textField.addTarget(self, action: #selector(textFieldChanged), for: .editingChanged)
        
        [titleLabel, textField].forEach {
            contentView.addSubview($0)
            $0.translatesAutoresizingMaskIntoConstraints = false
        }
        
        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            titleLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            titleLabel.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
            
            textField.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            textField.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 4),
            textField.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
            textField.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8),
            textField.heightAnchor.constraint(greaterThanOrEqualToConstant: 44)
        ])
    }
    
    func configure(title: String, placeholder: String, keyboardType: UIKeyboardType, currentValue: String?, onTextChanged: @escaping (String) -> Void) {
        titleLabel.text = title
        textField.placeholder = placeholder
        textField.accessibilityLabel = title
        textField.accessibilityHint = "Enter a value to filter requests"
        textField.keyboardType = keyboardType
        textField.text = currentValue
        self.onTextChanged = onTextChanged
    }
    
    @objc private func textFieldChanged() {
        onTextChanged?(textField.text ?? "")
    }
}
