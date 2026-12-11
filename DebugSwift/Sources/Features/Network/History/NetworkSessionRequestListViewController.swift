//
//  NetworkSessionRequestListViewController.swift
//  DebugSwift
//
//  Created by Adjie Satryo on 16/05/26.
//

import UIKit

@MainActor
final class NetworkSessionRequestListViewController: BaseController {
    private let viewModel: NetworkSessionRequestListViewModel
    private var loadTask: Task<Void, Never>?

    private lazy var searchController: UISearchController = {
        let searchController = UISearchController(searchResultsController: nil)
        searchController.obscuresBackgroundDuringPresentation = false
        searchController.searchResultsUpdater = self
        searchController.searchBar.placeholder = "Search requests"
        searchController.searchBar.accessibilityLabel = "Search saved requests"
        return searchController
    }()

    private lazy var tableView: UITableView = {
        let tableView = UITableView()
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.estimatedRowHeight = 85
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(
            NetworkTableViewCell.self,
            forCellReuseIdentifier: "NetworkSessionRequestCell"
        )
        return tableView
    }()

    private lazy var emptyStateView = DebugSwiftMessageStateView(
        symbol: "tray",
        title: "No requests in this session",
        message: "Requests captured during this session will appear here."
    )

    init(sessionID: UUID, titleText: String) {
        self.viewModel = NetworkSessionRequestListViewModel(sessionID: sessionID)
        super.init()
        title = titleText
    }

    init(viewModel: NetworkSessionRequestListViewModel, titleText: String) {
        self.viewModel = viewModel
        super.init()
        title = titleText
    }

    deinit {
        loadTask?.cancel()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.largeTitleDisplayMode = .never
        setup()
        setupNavigation()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.navigationBar.prefersLargeTitles = false
        updateNavigationButtons()
        reloadRequests()
    }

    private func setup() {
        view.addSubview(tableView)
        DebugSwiftTheme.apply(to: tableView)
        navigationItem.searchController = searchController
        navigationItem.hidesSearchBarWhenScrolling = false
        definesPresentationContext = true
        tableView.allowsMultipleSelectionDuringEditing = true

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
        ])
    }

    private func setupNavigation() {
        updateNavigationButtons()
    }

    private func updateNavigationButtons() {
        if tableView.isEditing {
            let selectedCount = tableView.indexPathsForSelectedRows?.count ?? 0
            let exportTitle = selectedCount > 0 ? "Export (\(selectedCount))" : "Export"
            let exportButton = UIBarButtonItem(
                title: exportTitle,
                style: .done,
                target: self,
                action: #selector(exportHARTapped)
            )
            exportButton.accessibilityLabel = "Export selected requests as HAR"
            exportButton.isEnabled = selectedCount > 0

            let isAllSelected = !viewModel.isEmpty && selectedCount == viewModel.numberOfRequests
            let selectAllImage = UIImage(systemName: isAllSelected ? "checkmark.circle.fill" : "checkmark.circle")
            let toggleSelectAllButton = UIBarButtonItem(
                image: selectAllImage,
                style: .plain,
                target: self,
                action: #selector(toggleSelectAllTapped)
            )
            toggleSelectAllButton.accessibilityLabel = isAllSelected ? "Deselect all requests" : "Select all requests"
            navigationItem.rightBarButtonItems = [exportButton, toggleSelectAllButton]
            navigationItem.leftBarButtonItem = UIBarButtonItem(
                title: "Cancel",
                style: .plain,
                target: self,
                action: #selector(cancelSelectionTapped)
            )
        } else {
            let shareButton = UIBarButtonItem(
                image: UIImage(systemName: "square.and.arrow.up"),
                style: .plain,
                target: self,
                action: #selector(shareTapped)
            )
            shareButton.accessibilityLabel = "Select requests to export"

            let injectionManager = NetworkInjectionManager.shared
            let isInjectionActive = injectionManager.getDelayConfig().isEnabled ||
                                    injectionManager.getFailureConfig().isEnabled ||
                                    injectionManager.getRewriteConfig().isEnabled

            let injectionButton: UIBarButtonItem
            if #available(iOS 14.0, *) {
                injectionButton = UIBarButtonItem(
                    image: injectionSymbolImage(),
                    menu: buildSessionInjectionMenu()
                )
            } else {
                injectionButton = UIBarButtonItem(
                    image: injectionSymbolImage(),
                    style: .plain,
                    target: self,
                    action: #selector(importSessionTapped)
                )
            }
            injectionButton.accessibilityLabel = "Session injection options"
            injectionButton.tintColor = isInjectionActive ? .systemOrange : .systemGray

            navigationItem.rightBarButtonItems = [shareButton, injectionButton]
            navigationItem.leftBarButtonItem = nil
        }
    }

    private func injectionSymbolImage() -> UIImage? {
        if #available(iOS 16.0, *) {
            return UIImage(systemName: "syringe")
        }

        return UIImage(systemName: "pencil")
    }

    private func buildSessionInjectionMenu() -> UIMenu {
        let importAction = UIAction(
            title: "Import to Response Modifier",
            image: UIImage(systemName: "arrow.triangle.2.circlepath")
        ) { [weak self] _ in
            self?.importSessionTapped()
        }

        let advancedAction = UIAction(
            title: "Advanced Settings...",
            image: UIImage(systemName: "gearshape")
        ) { [weak self] _ in
            let settingsController = NetworkInjectionSettingsController()
            self?.navigationController?.pushViewController(settingsController, animated: true)
        }

        return UIMenu(
            title: "Session Injection",
            children: [
                importAction,
                advancedAction
            ]
        )
    }

    @objc private func shareTapped() {
        guard !viewModel.isEmpty else { return }
        tableView.setEditing(true, animated: true)
        for row in 0..<viewModel.numberOfRequests {
            tableView.selectRow(at: IndexPath(row: row, section: 0), animated: false, scrollPosition: .none)
        }
        updateNavigationButtons()
    }

    @objc private func toggleSelectAllTapped() {
        let currentSelectedCount = tableView.indexPathsForSelectedRows?.count ?? 0
        let shouldSelectAll = currentSelectedCount < viewModel.numberOfRequests
        for row in 0..<viewModel.numberOfRequests {
            let indexPath = IndexPath(row: row, section: 0)
            if shouldSelectAll {
                tableView.selectRow(at: indexPath, animated: false, scrollPosition: .none)
            } else {
                tableView.deselectRow(at: indexPath, animated: false)
            }
        }
        updateNavigationButtons()
    }

    @objc private func cancelSelectionTapped() {
        tableView.setEditing(false, animated: true)
        updateNavigationButtons()
    }

    @objc private func exportHARTapped() {
        guard let selectedIndexPaths = tableView.indexPathsForSelectedRows, !selectedIndexPaths.isEmpty else { return }
        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                try await self.viewModel.exportHAR(from: selectedIndexPaths)
                self.cancelSelectionTapped()
            } catch {
                self.showHistoryError(error, title: "Export Failed")
            }
        }
    }

    private func reloadRequests() {
        loadTask?.cancel()
        let query = searchController.searchBar.text ?? ""

        if tableView.isEditing {
            tableView.setEditing(false, animated: false)
            updateNavigationButtons()
        }

        loadTask = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                try await self.viewModel.loadRequests(searchQuery: query)
                guard !Task.isCancelled else { return }
                self.tableView.reloadData()
                self.updateEmptyState()
            } catch {
                guard !Task.isCancelled else { return }
                self.showHistoryError(error, title: "Couldn’t Load Requests")
            }
        }
    }

    private func updateEmptyState() {
        if viewModel.isEmpty {
            let isSearchEmpty = !(searchController.searchBar.text ?? "").isEmpty
                && viewModel.totalRequestsCount > 0
            emptyStateView.configure(
                symbol: isSearchEmpty ? "magnifyingglass" : "tray",
                title: isSearchEmpty ? "No matching requests" : "No requests in this session",
                message: isSearchEmpty
                    ? "Try a different URL or search term."
                    : "Requests captured during this session will appear here."
            )
            tableView.backgroundView = emptyStateView
            tableView.separatorStyle = .none
        } else {
            tableView.backgroundView = nil
            tableView.separatorStyle = .singleLine
        }
    }

    @objc private func importSessionTapped() {
        guard viewModel.totalRequestsCount > 0 else {
            showMessageAlert(
                title: "No Requests",
                message: "This session does not contain any requests to import."
            )
            return
        }

        let alert = UIAlertController(
            title: "Import Session to Response Modifier?",
            message: "This will delete all existing Response Modifier rules and replace them with \(viewModel.totalRequestsCount) rule(s) from this session.\n\nLong sessions can create many rules and may reduce network matching performance.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Import", style: .destructive) { [weak self] _ in
            self?.importSessionRules()
        })
        present(alert, animated: true)
    }

    private func importSessionRules() {
        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let count = try await self.viewModel.importSessionRules()
                guard count > 0 else {
                    self.showMessageAlert(title: "No Rules to Import", message: "This session has no requests that can be used as rules.")
                    return
                }
                self.showMessageAlert(
                    title: "Import Complete",
                    message: "Replaced existing Response Modifier rules with \(count) rule(s) from this session. Response Modifier is now active."
                )
            } catch {
                self.showHistoryError(error, title: "Import Failed")
            }
        }
    }

    private func showHistoryError(_ error: Error, title: String) {
        Debug.print("DebugSwift network session history: \(error)")
        showMessageAlert(title: title, message: "Session history is unavailable. Try again.")
    }

    private func showMessageAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}

extension NetworkSessionRequestListViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        viewModel.numberOfRequests
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let model = viewModel.cellModel(at: indexPath.row),
              let cell = tableView.dequeueReusableCell(
                  withIdentifier: "NetworkSessionRequestCell",
                  for: indexPath
              ) as? NetworkTableViewCell else {
            return UITableViewCell()
        }

        cell.setup(model)
        cell.selectionStyle = .default
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        if tableView.isEditing {
            updateNavigationButtons()
            return
        }
        tableView.deselectRow(at: indexPath, animated: true)
        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                guard let model = try await self.viewModel.loadHttpModel(at: indexPath.row) else { return }
                let detailController = NetworkViewControllerDetail(model: model)
                self.navigationController?.pushViewController(detailController, animated: true)
            } catch {
                self.showHistoryError(error, title: "Couldn’t Load Request")
            }
        }
    }

    func tableView(_ tableView: UITableView, didDeselectRowAt indexPath: IndexPath) {
        if tableView.isEditing {
            updateNavigationButtons()
        }
    }
}

extension NetworkSessionRequestListViewController: UISearchResultsUpdating {
    func updateSearchResults(for searchController: UISearchController) {
        if tableView.isEditing {
            tableView.setEditing(false, animated: false)
            updateNavigationButtons()
        }
        viewModel.applyFilter(query: searchController.searchBar.text ?? "")
        tableView.reloadData()
        updateEmptyState()
    }
}
