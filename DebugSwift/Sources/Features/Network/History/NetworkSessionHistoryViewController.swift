//
//  NetworkSessionHistoryViewController.swift
//  DebugSwift
//
//  Created by Adjie Satryo on 16/05/26.
//

import UIKit

@MainActor
final class NetworkSessionHistoryViewController: BaseController {
    private var sessions: [NetworkSessionPersistenceManager.SessionRecord] = []
    private var activeSessionID: UUID?
    private var isLoading = false
    private var loadTask: Task<Void, Never>?

    private var retentionInfoText: String {
        let days = NetworkSessionPersistenceManager.retentionDaysPreference
        return "Session history only preserves the last \(days) day\(days == 1 ? "" : "s") of data."
    }

    private lazy var tableView: UITableView = {
        let tableView = UITableView(frame: .zero, style: .grouped)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.dataSource = self
        tableView.delegate = self
        return tableView
    }()

    private lazy var emptyStateView = DebugSwiftMessageStateView(
        symbol: "clock.arrow.circlepath",
        title: "No session history",
        message: retentionInfoText
    )

    deinit {
        loadTask?.cancel()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.largeTitleDisplayMode = .never
        title = "Session History"
        setupViews()
        setupNavigationItems()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.navigationBar.prefersLargeTitles = false
        loadSessions()
    }

    private func setupViews() {
        view.addSubview(tableView)
        DebugSwiftTheme.apply(to: tableView)
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
        ])
    }

    private func setupNavigationItems() {
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "Clear All",
            style: .plain,
            target: self,
            action: #selector(clearAllTapped)
        )
        navigationItem.rightBarButtonItem?.accessibilityLabel = "Clear all saved sessions"
        updateNavigationItems()
    }

    private func loadSessions() {
        loadTask?.cancel()
        isLoading = true
        updateNavigationItems()

        loadTask = Task { @MainActor [weak self] in
            guard let self else { return }
            async let loadedSessions = NetworkSessionPersistenceManager.shared.fetchSessions()
            async let loadedActiveSessionID = NetworkSessionPersistenceManager.shared.activeSessionID()
            do {
                let fetchedSessions = try await loadedSessions
                let fetchedActiveSessionID = await loadedActiveSessionID
                guard !Task.isCancelled else { return }

                self.sessions = fetchedSessions
                self.activeSessionID = fetchedActiveSessionID
                self.isLoading = false
                self.tableView.reloadData()
                self.updateEmptyState()
                self.updateNavigationItems()
            } catch {
                guard !Task.isCancelled else { return }
                self.showHistoryError(error, title: "Couldn’t Load Sessions")
            }
        }
    }

    private func updateEmptyState() {
        if sessions.isEmpty {
            emptyStateView.configure(
                symbol: "clock.arrow.circlepath",
                title: "No session history",
                message: retentionInfoText
            )
            tableView.backgroundView = emptyStateView
            tableView.separatorStyle = .none
        } else {
            tableView.backgroundView = nil
            tableView.separatorStyle = .singleLine
        }
    }

    private func updateNavigationItems() {
        navigationItem.rightBarButtonItem?.isEnabled = !sessions.isEmpty && !isLoading
    }

    private func sessionSubtitle(_ session: NetworkSessionPersistenceManager.SessionRecord) -> String {
        let requestsCount = session.requestCount
        let countText = requestsCount == 0 ? "No requests" : "\(requestsCount) request\(requestsCount == 1 ? "" : "s")"

        if session.id == activeSessionID {
            return "\(countText) • Active"
        }

        guard let endedAt = session.endedAt else {
            return countText
        }

        let duration = Int(max(endedAt.timeIntervalSince(session.startedAt), 0))
        let durationText = formattedDuration(seconds: duration)
        return "\(countText) • \(durationText)"
    }

    private func formattedDuration(seconds: Int) -> String {
        let hours = seconds / 3_600
        let minutes = (seconds % 3_600) / 60
        let remainingSeconds = seconds % 60
        return String(format: "%02d:%02d:%02d", hours, minutes, remainingSeconds)
    }

    @objc private func clearAllTapped() {
        let alert = UIAlertController(
            title: "Clear All Sessions",
            message: "Are you sure you want to remove all saved sessions? This action cannot be undone.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Clear", style: .destructive) { [weak self] _ in
            self?.clearAllSessions()
        })
        present(alert, animated: true)
    }

    private func clearAllSessions() {
        loadTask?.cancel()
        isLoading = true
        updateNavigationItems()
        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                try await NetworkSessionPersistenceManager.shared.deleteAllSessions()
                self.loadSessions()
            } catch {
                self.showHistoryError(error, title: "Couldn’t Clear Sessions")
            }
        }
    }

    private func deleteSession(at indexPath: IndexPath) {
        guard indexPath.row >= 0, indexPath.row < sessions.count else { return }
        let sessionID = sessions[indexPath.row].id
        isLoading = true
        updateNavigationItems()

        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                try await NetworkSessionPersistenceManager.shared.deleteSession(id: sessionID)
            } catch {
                self.showHistoryError(error, title: "Couldn’t Delete Session")
                return
            }
            if self.activeSessionID == sessionID {
                self.activeSessionID = nil
            }

            if let currentIndex = self.sessions.firstIndex(where: { $0.id == sessionID }) {
                self.sessions.remove(at: currentIndex)
                if self.sessions.isEmpty {
                    self.tableView.reloadData()
                } else {
                    self.tableView.deleteRows(at: [IndexPath(row: currentIndex, section: 0)], with: .automatic)
                }
            } else {
                self.tableView.reloadData()
            }

            self.isLoading = false
            self.updateEmptyState()
            self.updateNavigationItems()
        }
    }

    private func showHistoryError(_ error: Error, title: String) {
        Debug.print("DebugSwift network session history: \(error)")
        isLoading = false
        updateNavigationItems()
        let alert = UIAlertController(title: title, message: "Session history is unavailable. Try again.", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}

extension NetworkSessionHistoryViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        sessions.isEmpty ? nil : retentionInfoText
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        sessions.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let session = sessions[indexPath.row]
        let cell = tableView.dequeueReusableCell(withIdentifier: "NetworkSessionCell")
            ?? UITableViewCell(style: .subtitle, reuseIdentifier: "NetworkSessionCell")

        let titleText = DateFormatter.networkSessionCellTitleFormatter.string(from: session.startedAt)
        let subtitleText = sessionSubtitle(session)

        cell.textLabel?.text = titleText
        cell.textLabel?.font = DebugSwiftTheme.Typography.body
        cell.textLabel?.adjustsFontForContentSizeCategory = true
        cell.textLabel?.textColor = DebugSwiftTheme.Colors.primaryText

        cell.detailTextLabel?.text = subtitleText
        cell.detailTextLabel?.font = DebugSwiftTheme.Typography.footnote
        cell.detailTextLabel?.adjustsFontForContentSizeCategory = true
        cell.detailTextLabel?.textColor = DebugSwiftTheme.Colors.secondaryText
        cell.detailTextLabel?.numberOfLines = 2

        cell.backgroundColor = DebugSwiftTheme.Colors.canvas
        cell.accessibilityLabel = "\(titleText), \(subtitleText)"
        cell.accessibilityTraits = .button
        cell.accessoryType = .disclosureIndicator
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)

        let session = sessions[indexPath.row]
        let title = DateFormatter.networkSessionNavigationTitleFormatter.string(from: session.startedAt)
        let controller = NetworkSessionRequestListViewController(sessionID: session.id, titleText: title)
        navigationController?.pushViewController(controller, animated: true)
    }

    func tableView(_ tableView: UITableView, canEditRowAt indexPath: IndexPath) -> Bool {
        true
    }

    func tableView(
        _ tableView: UITableView,
        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath
    ) -> UISwipeActionsConfiguration? {
        let deleteAction = UIContextualAction(style: .destructive, title: "Delete") { [weak self] _, _, completion in
            self?.deleteSession(at: indexPath)
            completion(true)
        }
        deleteAction.backgroundColor = .systemRed
        return UISwipeActionsConfiguration(actions: [deleteAction])
    }
}

private extension DateFormatter {
    static let networkSessionCellTitleFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "MMM d, yyyy • HH:mm"
        return formatter
    }()

    static let networkSessionNavigationTitleFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "MMM d, HH:mm"
        return formatter
    }()
}
