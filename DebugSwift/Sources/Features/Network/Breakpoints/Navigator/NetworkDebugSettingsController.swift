//
//  NetworkDebugSettingsController.swift
//  DebugSwift
//
//  Created by Adjie Satryo Pamungkas on 18/12/26.
//

import UIKit

final class NetworkDebugSettingsController: BaseTableController {
    private enum Filter: Int, CaseIterable {
        case all
        case request
        case response
        case active

        var title: String {
            switch self {
            case .all: return "All"
            case .request: return "Request"
            case .response: return "Response"
            case .active: return "Active"
            }
        }
    }

    private let state = NetworkBreakpointListState.shared
    private let searchController = UISearchController(searchResultsController: nil)
    private let filterControl = UISegmentedControl(items: Filter.allCases.map(\.title))
    private let heroHeaderView = HeroHeaderView()
    private var selectedFilter: Filter = .all
    private var searchText = ""

    private var filteredRules: [NetworkBreakpointRule] {
        state.rules.filter { rule in
            let matchesFilter: Bool
            switch selectedFilter {
            case .all: matchesFilter = true
            case .request: matchesFilter = rule.breakOnRequest
            case .response: matchesFilter = rule.breakOnResponse
            case .active: matchesFilter = rule.isEnabled
            }

            guard matchesFilter else { return false }
            guard !searchText.isEmpty else { return true }
            return rule.urlPattern.localizedCaseInsensitiveContains(searchText)
                || (rule.httpMethod?.rawValue.localizedCaseInsensitiveContains(searchText) == true)
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupHeader()
        setupSearch()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refreshUI()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updateHeaderHeight()
    }

    private func setupUI() {
        title = "Breakpoints"
        view.backgroundColor = .black
        tableView.backgroundColor = .black
        tableView.separatorColor = DebugSwiftTheme.Colors.separator
        tableView.register(
            NetworkBreakpointRuleCell.self,
            forCellReuseIdentifier: NetworkBreakpointRuleCell.reuseIdentifier
        )

        let addButton = UIBarButtonItem(
            barButtonSystemItem: .add,
            target: self,
            action: #selector(addRuleTapped)
        )
        let clearButton = UIBarButtonItem(
            image: UIImage(systemName: "trash"),
            style: .plain,
            target: self,
            action: #selector(clearAllTapped)
        )
        clearButton.tintColor = .systemRed
        clearButton.accessibilityLabel = "Clear All Breakpoints"
        navigationItem.rightBarButtonItems = [addButton, clearButton]

        filterControl.selectedSegmentIndex = 0
        filterControl.addTarget(self, action: #selector(filterChanged), for: .valueChanged)
        DebugSwiftTheme.apply(to: filterControl)
    }

    private func setupHeader() {
        heroHeaderView.onMasterToggleChanged = { [weak self] isEnabled in
            self?.state.isGlobalEnabled = isEnabled
            self?.refreshUI()
        }
        tableView.tableHeaderView = heroHeaderView
    }

    private func setupSearch() {
        searchController.searchResultsUpdater = self
        searchController.obscuresBackgroundDuringPresentation = false
        searchController.searchBar.placeholder = "Search Breakpoint Rules..."
        searchController.searchBar.searchTextField.textColor = .white
        searchController.searchBar.barStyle = .black
        navigationItem.searchController = searchController
        navigationItem.hidesSearchBarWhenScrolling = false
        definesPresentationContext = true
    }

    private func refreshUI() {
        let activeCount = state.rules.filter(\.isEnabled).count
        let disabledCount = state.rules.count - activeCount
        let subtitle: String
        if !state.isGlobalEnabled {
            subtitle = "All breakpoints are muted. Toggle on to show gutters in Network list."
        } else if state.rules.isEmpty {
            subtitle = "Pause and inspect HTTP requests or responses before they complete."
        } else {
            subtitle = "\(activeCount) active · \(disabledCount) disabled"
        }

        heroHeaderView.configure(
            isEnabled: state.isGlobalEnabled,
            title: "Network Breakpoints",
            description: subtitle,
            icon: BreakpointRibbonState.active.iconImage().withRenderingMode(.alwaysTemplate),
            accentColor: .systemBlue
        )
        updateHeaderHeight()
        tableView.reloadData()
    }

    private func updateHeaderHeight() {
        guard tableView.tableHeaderView === heroHeaderView, tableView.bounds.width > 0 else { return }
        heroHeaderView.frame.size.width = tableView.bounds.width
        let target = CGSize(width: tableView.bounds.width, height: UIView.layoutFittingCompressedSize.height)
        let size = heroHeaderView.systemLayoutSizeFitting(
            target,
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        )
        if heroHeaderView.frame.size.height != size.height {
            heroHeaderView.frame.size.height = size.height
            tableView.tableHeaderView = heroHeaderView
        }
    }

    private func presentRuleEditor(rule: NetworkBreakpointRule?) {
        let editor = NetworkBreakpointRuleEditViewController(rule: rule) { [weak self] savedRule in
            guard let self else { return }
            self.state.mutateRules { updated in
                if let index = updated.firstIndex(where: { $0.id == savedRule.id }) {
                    var merged = savedRule
                    merged.hitCount = updated[index].hitCount
                    updated[index] = merged
                } else {
                    updated.insert(savedRule, at: 0)
                }
            }
            self.refreshUI()
        } onDelete: { [weak self] ruleID in
            guard let self else { return }
            self.state.mutateRules { updated in
                updated.removeAll { $0.id == ruleID }
            }
            self.refreshUI()
        }

        let nav = UINavigationController(rootViewController: editor)
        let presenter: UIViewController? = WindowManager.rootNavigation?.presentedViewController ?? WindowManager.rootNavigation ?? self
        presenter?.present(nav, animated: true)
    }

    @objc private func addRuleTapped() {
        presentRuleEditor(rule: nil)
    }

    @objc private func filterChanged() {
        selectedFilter = Filter(rawValue: filterControl.selectedSegmentIndex) ?? .all
        tableView.reloadData()
    }

    @objc private func clearAllTapped() {
        guard !state.rules.isEmpty else { return }
        let alert = UIAlertController(
            title: "Clear All Breakpoints?",
            message: "This removes all \(state.rules.count) breakpoint rules.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Clear All", style: .destructive) { [weak self] _ in
            self?.state.rules = []
            self?.refreshUI()
        })
        present(alert, animated: true)
    }

    // MARK: - UITableViewDataSource & Delegate

    override func numberOfSections(in tableView: UITableView) -> Int {
        1
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        max(filteredRules.count, 1)
    }

    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        let container = UIView()
        container.backgroundColor = .black
        filterControl.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(filterControl)
        NSLayoutConstraint.activate([
            filterControl.topAnchor.constraint(equalTo: container.topAnchor, constant: 4),
            filterControl.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -8),
            filterControl.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            filterControl.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16)
        ])
        return container
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard !filteredRules.isEmpty else {
            let cell = UITableViewCell(style: .subtitle, reuseIdentifier: "EmptyBreakpointCell")
            cell.backgroundColor = .black
            cell.selectionStyle = .none
            cell.textLabel?.textColor = DebugSwiftTheme.Colors.secondaryText
            cell.detailTextLabel?.textColor = DebugSwiftTheme.Colors.tertiaryText
            if state.rules.isEmpty {
                cell.textLabel?.text = "No Breakpoints Yet"
                cell.detailTextLabel?.text = "Tap + to add a URL pattern rule."
            } else {
                cell.textLabel?.text = "No Matching Breakpoints"
                cell.detailTextLabel?.text = "Try a different filter or search query."
            }
            return cell
        }

        guard let cell = tableView.dequeueReusableCell(
            withIdentifier: NetworkBreakpointRuleCell.reuseIdentifier,
            for: indexPath
        ) as? NetworkBreakpointRuleCell else {
            return UITableViewCell()
        }
        let rule = filteredRules[indexPath.row]
        let ruleID = rule.id
        cell.configure(rule: rule, isGlobalEnabled: state.isGlobalEnabled) { [weak self] in
            guard let self else { return }
            self.state.mutateRules { updated in
                guard let idx = updated.firstIndex(where: { $0.id == ruleID }) else { return }
                updated[idx].isEnabled.toggle()
            }
            self.refreshUI()
        }
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard !filteredRules.isEmpty else {
            if state.rules.isEmpty { addRuleTapped() }
            return
        }
        presentRuleEditor(rule: filteredRules[indexPath.row])
    }

    override func tableView(
        _ tableView: UITableView,
        commit editingStyle: UITableViewCell.EditingStyle,
        forRowAt indexPath: IndexPath
    ) {
        guard editingStyle == .delete, !filteredRules.isEmpty else { return }
        let ruleID = filteredRules[indexPath.row].id
        state.mutateRules { updated in
            updated.removeAll { $0.id == ruleID }
        }
        refreshUI()
    }
}

extension NetworkDebugSettingsController: UISearchResultsUpdating {
    func updateSearchResults(for searchController: UISearchController) {
        searchText = searchController.searchBar.text ?? ""
        tableView.reloadData()
    }
}
