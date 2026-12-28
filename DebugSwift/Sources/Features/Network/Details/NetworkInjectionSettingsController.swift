//
//  NetworkInjectionSettingsController.swift
//  DebugSwift
//
//  Created by DebugSwift on 2026.
//

import UIKit
final class NetworkInjectionSettingsController: BaseTableController {
    
    // MARK: - Sections
    
    private enum Section: Int, CaseIterable {
        case delay
        case failure
        case rewrite
        case breakpoints
        
        var title: String {
            switch self {
            case .delay: return "REQUEST DELAY INJECTION"
            case .failure: return "NETWORK FAILURE INJECTION"
            case .rewrite: return "RESPONSE MODIFIER"
            case .breakpoints: return "BREAKPOINTS"
            }
        }
    }
    
    // MARK: - Properties
    
    private var delayConfig: RequestDelayConfig
    private var failureConfig: NetworkFailureConfig
    private var rewriteConfig: ResponseBodyRewriteConfig {
        NetworkInjectionManager.shared.getRewriteConfig()
    }
    private var visibleSections: [Section] {
        NetworkBreakpointListState.shared.isBetaEnabled
            ? Section.allCases
            : Section.allCases.filter { $0 != .breakpoints }
    }
    
    // MARK: - Initialization
    
    override init() {
        self.delayConfig = NetworkInjectionManager.shared.getDelayConfig()
        self.failureConfig = NetworkInjectionManager.shared.getFailureConfig()
        super.init()
    }
    
    // MARK: - Lifecycle
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        tableView.reloadData()
    }
    
    private func setupUI() {
        title = "Network Injection"
        view.backgroundColor = .black
        tableView.backgroundColor = .black
        tableView.separatorColor = .darkGray
    }
    
    // MARK: - UITableViewDataSource
    
    override func numberOfSections(in tableView: UITableView) -> Int {
        return visibleSections.count
    }
    
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        guard section < visibleSections.count else { return 0 }
        let sectionType = visibleSections[section]
        
        switch sectionType {
        case .delay:
            return delayConfig.isEnabled ? 5 : 1
        case .failure:
            return failureConfig.isEnabled ? (failureConfig.failureType.isHTTPError ? 6 : 5) : 1
        case .rewrite:
            return 1
        case .breakpoints:
            return 1
        }
    }
    
    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        guard section < visibleSections.count else { return nil }
        return visibleSections[section].title
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        guard section < visibleSections.count else { return nil }
        switch visibleSections[section] {
        case .rewrite:
            return "Warning: Broad wildcard patterns (such as *) and many rewrite rules can reduce network matching performance."
        case .breakpoints:
            return "When enabled, a breakpoint gutter appears on HTTP requests in the Network list. Matching breakpoints take precedence over overlapping delay, failure, and rewrite rules."
        case .delay, .failure:
            return nil
        }
    }
    
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard indexPath.section < visibleSections.count else {
            return UITableViewCell()
        }
        
        switch visibleSections[indexPath.section] {
        case .delay:
            return delayCell(for: indexPath.row)
        case .failure:
            return failureCell(for: indexPath.row)
        case .rewrite:
            return rewriteCell(for: indexPath.row)
        case .breakpoints:
            return breakpointCell(for: indexPath.row)
        }
    }
    
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        
        guard indexPath.section < visibleSections.count else { return }
        
        switch visibleSections[indexPath.section] {
        case .delay:
            handleDelaySelection(row: indexPath.row)
        case .failure:
            handleFailureSelection(row: indexPath.row)
        case .rewrite:
            handleRewriteSelection(row: indexPath.row)
        case .breakpoints:
            let controller = NetworkDebugSettingsController()
            navigationController?.pushViewController(controller, animated: true)
        }
    }
    
    // MARK: - Delay Cells
    
    private func delayCell(for row: Int) -> UITableViewCell {
        let cell = UITableViewCell(style: .value1, reuseIdentifier: "Cell")
        cell.backgroundColor = .black
        cell.textLabel?.textColor = .white
        cell.detailTextLabel?.textColor = .lightGray
        
        switch row {
        case 0:
            cell.textLabel?.text = "Enable Delay"
            let toggle = UISwitch()
            toggle.isOn = delayConfig.isEnabled
            toggle.addTarget(self, action: #selector(delayToggled(_:)), for: .valueChanged)
            cell.accessoryView = toggle
        case 1:
            cell.textLabel?.text = "Delay Type"
            cell.detailTextLabel?.text = delayConfig.fixedDelay != nil ? "Fixed" : "Random"
            cell.accessoryType = .disclosureIndicator
        case 2:
            cell.textLabel?.text = "Delay Value"
            if let fixed = delayConfig.fixedDelay {
                cell.detailTextLabel?.text = String(format: "%.1fs", fixed)
            } else {
                cell.detailTextLabel?.text = String(format: "%.1f-%.1fs", delayConfig.minDelay, delayConfig.maxDelay)
            }
            cell.accessoryType = .disclosureIndicator
        case 3:
            cell.textLabel?.text = "URL Patterns"
            cell.detailTextLabel?.text = delayConfig.urlPatterns.isEmpty ? "All" : "\(delayConfig.urlPatterns.count)"
            cell.accessoryType = .disclosureIndicator
        case 4:
            cell.textLabel?.text = "HTTP Methods"
            cell.detailTextLabel?.text = delayConfig.httpMethods.isEmpty ? "All" : "\(delayConfig.httpMethods.count)"
            cell.accessoryType = .disclosureIndicator
        default:
            break
        }
        
        return cell
    }
    
    // MARK: - Failure Cells
    
    private func failureCell(for row: Int) -> UITableViewCell {
        let cell = UITableViewCell(style: .value1, reuseIdentifier: "Cell")
        cell.backgroundColor = .black
        cell.textLabel?.textColor = .white
        cell.detailTextLabel?.textColor = .lightGray
        
        switch row {
        case 0:
            cell.textLabel?.text = "Enable Failure"
            let toggle = UISwitch()
            toggle.isOn = failureConfig.isEnabled
            toggle.addTarget(self, action: #selector(failureToggled(_:)), for: .valueChanged)
            cell.accessoryView = toggle
        case 1:
            cell.textLabel?.text = "Failure Rate"
            cell.detailTextLabel?.text = String(format: "%.0f%%", failureConfig.failureRate * 100)
            cell.accessoryType = .disclosureIndicator
        case 2:
            cell.textLabel?.text = "Failure Type"
            cell.detailTextLabel?.text = failureTypeDescription(failureConfig.failureType)
            cell.accessoryType = .disclosureIndicator
        case 3:
            if failureConfig.failureType.isHTTPError {
                cell.textLabel?.text = "HTTP Status Codes"
                cell.detailTextLabel?.text = failureConfig.customStatusCodes.map { String($0) }.joined(separator: ",")
                cell.accessoryType = .disclosureIndicator
            } else {
                cell.textLabel?.text = "URL Patterns"
                cell.detailTextLabel?.text = failureConfig.urlPatterns.isEmpty ? "All" : "\(failureConfig.urlPatterns.count)"
                cell.accessoryType = .disclosureIndicator
            }
        case 4:
            if failureConfig.failureType.isHTTPError {
                cell.textLabel?.text = "URL Patterns"
                cell.detailTextLabel?.text = failureConfig.urlPatterns.isEmpty ? "All" : "\(failureConfig.urlPatterns.count)"
                cell.accessoryType = .disclosureIndicator
            } else {
                cell.textLabel?.text = "HTTP Methods"
                cell.detailTextLabel?.text = failureConfig.httpMethods.isEmpty ? "All" : "\(failureConfig.httpMethods.count)"
                cell.accessoryType = .disclosureIndicator
            }
        case 5:
            cell.textLabel?.text = "HTTP Methods"
            cell.detailTextLabel?.text = failureConfig.httpMethods.isEmpty ? "All" : "\(failureConfig.httpMethods.count)"
            cell.accessoryType = .disclosureIndicator
        default:
            break
        }
        
        return cell
    }
    
    // MARK: - Rewrite Cells
    
    private func rewriteCell(for row: Int) -> UITableViewCell {
        let cell = UITableViewCell(style: .value1, reuseIdentifier: "Cell")
        cell.backgroundColor = .black
        cell.textLabel?.textColor = .white
        cell.detailTextLabel?.textColor = .lightGray
        
        switch row {
        case 0:
            cell.textLabel?.text = "Response Modifier"
            let rules = rewriteConfig.rules
            let enabledRules = rules.filter(\.isEnabled).count
            let state = rewriteConfig.isEnabled ? "On" : "Off"
            cell.detailTextLabel?.text = "\(state) • \(enabledRules)/\(rules.count)"
            cell.accessoryType = .disclosureIndicator
        default:
            break
        }
        
        return cell
    }

    // MARK: - Breakpoint Cells

    private func breakpointCell(for row: Int) -> UITableViewCell {
        let cell = UITableViewCell(style: .value1, reuseIdentifier: "Cell")
        cell.backgroundColor = .black
        cell.textLabel?.textColor = .white
        cell.detailTextLabel?.textColor = .lightGray

        let breakpointState = NetworkBreakpointListState.shared
        let rules = breakpointState.rules
        let enabledRules = rules.filter(\.isEnabled).count
        let status = breakpointState.isGlobalEnabled ? "On" : "Off"
        cell.textLabel?.text = "Network Breakpoints"
        cell.detailTextLabel?.text = "\(status) • \(enabledRules)/\(rules.count)"
        cell.accessoryType = .disclosureIndicator
        return cell
    }
    
    // MARK: - Actions
    
    @objc private func delayToggled(_ sender: UISwitch) {
        delayConfig.isEnabled = sender.isOn
        NetworkInjectionManager.shared.setDelayConfig(delayConfig)
        tableView.reloadSections(IndexSet(integer: Section.delay.rawValue), with: .automatic)
    }
    
    @objc private func failureToggled(_ sender: UISwitch) {
        failureConfig.isEnabled = sender.isOn
        NetworkInjectionManager.shared.setFailureConfig(failureConfig)
        tableView.reloadSections(IndexSet(integer: Section.failure.rawValue), with: .automatic)
    }
    
    private func handleDelaySelection(row: Int) {
        switch row {
        case 1: showDelayTypeOptions()
        case 2: showDelayValueInput()
        case 3: showURLPatternsInput(for: .delay)
        case 4: showHTTPMethodsInput(for: .delay)
        default: break
        }
    }
    
    private func handleFailureSelection(row: Int) {
        if failureConfig.failureType.isHTTPError {
            switch row {
            case 1: showFailureRateInput()
            case 2: showFailureTypeOptions()
            case 3: showHTTPStatusCodesInput()
            case 4: showURLPatternsInput(for: .failure)
            case 5: showHTTPMethodsInput(for: .failure)
            default: break
            }
        } else {
            switch row {
            case 1: showFailureRateInput()
            case 2: showFailureTypeOptions()
            case 3: showURLPatternsInput(for: .failure)
            case 4: showHTTPMethodsInput(for: .failure)
            default: break
            }
        }
    }
    
    private func handleRewriteSelection(row: Int) {
        switch row {
        case 0:
            let vc = ResponseModifierSettingsController()
            navigationController?.pushViewController(vc, animated: true)
        default:
            break
        }
    }
    
    // MARK: - Helper Methods
    
    private func failureTypeDescription(_ type: NetworkFailureConfig.FailureType) -> String {
        switch type {
        case .timeout: return "Timeout"
        case .connectionLost: return "Connection Lost"
        case .notConnectedToInternet: return "No Internet"
        case .cannotFindHost: return "Cannot Find Host"
        case .dnsLookupFailed: return "DNS Lookup Failed"
        case .httpError: return "HTTP Error"
        case .sslError: return "SSL Error"
        case .cancelled: return "Cancelled"
        case .custom: return "Custom Error"
        }
    }
    
    enum InjectionType {
        case delay
        case failure
    }
    
    // MARK: - Input Dialogs
    
    private func showDelayTypeOptions() {
        let alert = UIAlertController(title: "Delay Type", message: nil, preferredStyle: .actionSheet)
        
        alert.addAction(UIAlertAction(title: "Fixed Delay", style: .default) { [weak self] _ in
            guard let self = self else { return }
            self.delayConfig.fixedDelay = 2.0
            NetworkInjectionManager.shared.setDelayConfig(self.delayConfig)
            self.tableView.reloadData()
        })
        
        alert.addAction(UIAlertAction(title: "Random Range", style: .default) { [weak self] _ in
            guard let self = self else { return }
            self.delayConfig.fixedDelay = nil
            self.delayConfig.minDelay = 1.0
            self.delayConfig.maxDelay = 3.0
            NetworkInjectionManager.shared.setDelayConfig(self.delayConfig)
            self.tableView.reloadData()
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(alert, animated: true)
    }
    
    private func showDelayValueInput() {
        let alert = UIAlertController(
            title: delayConfig.fixedDelay != nil ? "Fixed Delay" : "Delay Range",
            message: "Enter delay in seconds",
            preferredStyle: .alert
        )
        
        if delayConfig.fixedDelay != nil {
            alert.addTextField { $0.keyboardType = .decimalPad; $0.placeholder = "2.0" }
        } else {
            alert.addTextField { $0.keyboardType = .decimalPad; $0.placeholder = "Min (1.0)" }
            alert.addTextField { $0.keyboardType = .decimalPad; $0.placeholder = "Max (3.0)" }
        }
        
        alert.addAction(UIAlertAction(title: "Save", style: .default) { [weak self] _ in
            guard let self = self else { return }
            
            if self.delayConfig.fixedDelay != nil {
                if let text = alert.textFields?.first?.text, let value = Double(text) {
                    self.delayConfig.fixedDelay = max(value, 0)
                }
            } else {
                if let minText = alert.textFields?[0].text,
                   let maxText = alert.textFields?[1].text,
                   let min = Double(minText),
                   let maxVal = Double(maxText) {
                    self.delayConfig.minDelay = max(min, 0)
                    self.delayConfig.maxDelay = max(maxVal, self.delayConfig.minDelay)
                }
            }
            NetworkInjectionManager.shared.setDelayConfig(self.delayConfig)
            self.tableView.reloadData()
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(alert, animated: true)
    }
    
    private func showFailureRateInput() {
        let alert = UIAlertController(title: "Failure Rate", message: "Enter percentage (0-100)", preferredStyle: .alert)
        alert.addTextField { $0.keyboardType = .numberPad; $0.placeholder = "50" }
        
        alert.addAction(UIAlertAction(title: "Save", style: .default) { [weak self] _ in
            guard let self = self else { return }
            if let text = alert.textFields?.first?.text, let value = Double(text) {
                self.failureConfig.failureRate = min(max(value / 100.0, 0), 1)
                NetworkInjectionManager.shared.setFailureConfig(self.failureConfig)
                self.tableView.reloadData()
            }
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(alert, animated: true)
    }
    
    private func showFailureTypeOptions() {
        let alert = UIAlertController(title: "Failure Type", message: nil, preferredStyle: .actionSheet)
        
        let types: [(String, NetworkFailureConfig.FailureType)] = [
            ("Timeout", .timeout),
            ("Connection Lost", .connectionLost),
            ("No Internet", .notConnectedToInternet),
            ("Cannot Find Host", .cannotFindHost),
            ("DNS Lookup Failed", .dnsLookupFailed),
            ("HTTP Error", .httpError(statusCode: nil)),
            ("SSL Error", .sslError),
            ("Cancelled", .cancelled)
        ]
        
        for (title, type) in types {
            alert.addAction(UIAlertAction(title: title, style: .default) { [weak self] _ in
                guard let self = self else { return }
                self.failureConfig.failureType = type
                NetworkInjectionManager.shared.setFailureConfig(self.failureConfig)
                self.tableView.reloadData()
            })
        }
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(alert, animated: true)
    }
    
    private func showHTTPStatusCodesInput() {
        let alert = UIAlertController(title: "HTTP Status Codes", message: "Comma-separated (e.g. 404,500)", preferredStyle: .alert)
        alert.addTextField { $0.keyboardType = .numbersAndPunctuation; $0.placeholder = "404, 500, 503" }
        
        alert.addAction(UIAlertAction(title: "Save", style: .default) { [weak self] _ in
            guard let self = self else { return }
            if let text = alert.textFields?.first?.text {
                let codes = text.split(separator: ",").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }.filter { (100...599).contains($0) }
                if !codes.isEmpty {
                    self.failureConfig.customStatusCodes = codes
                    NetworkInjectionManager.shared.setFailureConfig(self.failureConfig)
                    self.tableView.reloadData()
                }
            }
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(alert, animated: true)
    }
    
    private func showURLPatternsInput(for type: InjectionType) {
        let patterns = type == .delay ? delayConfig.urlPatterns : failureConfig.urlPatterns
        
        let alert = UIAlertController(title: "URL Patterns", message: "Comma-separated patterns", preferredStyle: .alert)
        alert.addTextField { $0.placeholder = "api.example.com, */auth/*"; $0.text = patterns.joined(separator: ", ") }
        
        alert.addAction(UIAlertAction(title: "Save", style: .default) { [weak self] _ in
            guard let self = self else { return }
            let text = alert.textFields?.first?.text ?? ""
            let newPatterns = text.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            
            if type == .delay {
                self.delayConfig.urlPatterns = newPatterns
                NetworkInjectionManager.shared.setDelayConfig(self.delayConfig)
            } else {
                self.failureConfig.urlPatterns = newPatterns
                NetworkInjectionManager.shared.setFailureConfig(self.failureConfig)
            }
            self.tableView.reloadData()
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(alert, animated: true)
    }
    
    private func showHTTPMethodsInput(for type: InjectionType) {
        let methods = type == .delay ? delayConfig.httpMethods : failureConfig.httpMethods
        
        let alert = UIAlertController(title: "HTTP Methods", message: "Select methods", preferredStyle: .actionSheet)
        
        let allMethods = ["GET", "POST", "PUT", "DELETE", "PATCH"]
        for method in allMethods {
            let isSelected = methods.contains(method)
            let title = isSelected ? "✓ \(method)" : method
            
            alert.addAction(UIAlertAction(title: title, style: .default) { [weak self] _ in
                guard let self = self else { return }
                var newMethods = methods
                if let index = newMethods.firstIndex(of: method) {
                    newMethods.remove(at: index)
                } else {
                    newMethods.append(method)
                }
                
                if type == .delay {
                    self.delayConfig.httpMethods = newMethods
                    NetworkInjectionManager.shared.setDelayConfig(self.delayConfig)
                } else {
                    self.failureConfig.httpMethods = newMethods
                    NetworkInjectionManager.shared.setFailureConfig(self.failureConfig)
                }
                self.tableView.reloadData()
                self.showHTTPMethodsInput(for: type)
            })
        }
        
        alert.addAction(UIAlertAction(title: "Done", style: .cancel) { [weak self] _ in
            self?.tableView.reloadData()
        })
        
        present(alert, animated: true)
    }
    
    
}

// MARK: - FailureType Extension

extension NetworkFailureConfig.FailureType {
    var isHTTPError: Bool {
        if case .httpError = self { return true }
        return false
    }
}
