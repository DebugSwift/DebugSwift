//
//  Network.Controller.swift
//  DebugSwift
//
//  Created by Matheus Gois on 14/12/23.
//  Copyright © 2023 apple. All rights reserved.
//

import UIKit

enum NetworkInspectorMode {
    case http
    case websocket
    case webview
}

final class NetworkViewController: BaseController, MainFeatureType {
    var controllerType: DebugSwiftFeature { .network }
    private let emptyStateView = DebugSwiftMessageStateView(
        symbol: "antenna.radiowaves.left.and.right",
        title: "No requests yet",
        message: "Captured network traffic will appear here."
    )
    private var tableTopToStatsConstraint: NSLayoutConstraint?
    private var tableTopToSegmentConstraint: NSLayoutConstraint?

    private let segmentedControl: UISegmentedControl = {
        let items = ["HTTP", "WebSocket", "WebView"]
        let control = UISegmentedControl(items: items)
        control.translatesAutoresizingMaskIntoConstraints = false
        control.selectedSegmentIndex = 0
        return control
    }()

    private let statsHeaderView: NetworkStatsHeaderView = {
        let view = NetworkStatsHeaderView()
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()

    let tableView: UITableView = {
        let tableView = UITableView()
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.estimatedRowHeight = 85
        return tableView
    }()

    private lazy var searchController: UISearchController = {
        let searchController = UISearchController(searchResultsController: nil)
        searchController.searchResultsUpdater = self
        searchController.obscuresBackgroundDuringPresentation = false
        searchController.searchBar.placeholder = "Search"
        return searchController
    }()

    private let httpHeaderStackView: UIStackView = {
        let stack = UIStackView()
        stack.axis = .horizontal
        stack.alignment = .center
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        return stack
    }()

    private let breakpointToggleButton: UIButton = {
        let button = UIButton(type: .custom)
        button.backgroundColor = DebugSwiftTheme.Colors.interactiveSurface
        button.layer.cornerRadius = DebugSwiftTheme.Radius.medium
        button.layer.cornerCurve = .continuous
        button.accessibilityLabel = "Network breakpoints"
        button.accessibilityIdentifier = "DebugSwift.networkBreakpointsToggle"
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()

    // Advanced filtering
    private let filterButton: UIButton = {
        let button = UIButton(type: .system)
        button.setImage(UIImage(systemName: "line.3.horizontal.decrease.circle"), for: .normal)
        button.tintColor = .systemBlue
        button.backgroundColor = DebugSwiftTheme.Colors.interactiveSurface
        button.layer.cornerRadius = DebugSwiftTheme.Radius.medium
        button.layer.cornerCurve = .continuous
        button.accessibilityLabel = "Filter network requests"
        button.accessibilityHint = "Opens request filtering options"
        button.accessibilityIdentifier = "DebugSwift.networkFilter"
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()
    
    private var currentFilter: HTTPRequestFilter = HTTPRequestFilter()

    private let viewModel = NetworkViewModel()
    
    // WebSocket-related properties
    private var currentMode: NetworkInspectorMode = .http
    private var webSocketConnections: [WebSocketConnection] = []
    private var filteredWebSocketConnections: [WebSocketConnection] = []
    
    // Statistics update timer
    private var statsUpdateTimer: Timer?

    override init() {
        super.init()
        setup()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupSegmentedControl()
        setupHTTPHeaderBar()
        setupTableView()
        setupSearchBar()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        loadCurrentModeData()
        addNavigationButtons()
        startStatsTimer()
        updateFilterButtonAppearance()
        updateBreakpointToggleAppearance()
    }
    

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopStatsTimer()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        updateHTTPStatistics()

        if viewModel.firstIn {
            viewModel.firstIn = false
        }
    }

    func setup() {
        title = "Network"
        tabBarItem = UITabBarItem(
            title: title,
            image: .named("network"),
            tag: 0
        )
        view.backgroundColor = UIColor.black
        setupKeyboardDismissGesture()
        observers()
    }

    func observers() {
        // HTTP notifications
        NotificationCenter.default.addObserver(
            forName: NSNotification.Name(rawValue: "reloadHttp_DebugSwift"),
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let success = (notification.userInfo?["success"] as? Bool) ?? (notification.object as? Bool) ?? false
            let matchedResponseModifier = notification.userInfo?["matchedResponseModifier"] as? Bool ?? false
            MainActor.assumeIsolated {
                self?.reloadHttp(
                    needScrollToEnd: false,
                    success: success,
                    matchedResponseModifier: matchedResponseModifier
                )
                self?.updateHTTPStatistics()
            }
        }
        
        // WebSocket notifications
        NotificationCenter.default.addObserver(
            forName: NSNotification.Name("reloadWebSocket_DebugSwift"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.loadWebSocketConnections()
            }
        }
    }

    func reloadHttp(
        needScrollToEnd: Bool = false,
        success: Bool = true,
        matchedResponseModifier: Bool = false
    ) {
        guard viewModel.reloadDataFinish else { return }
        guard currentMode == .http || currentMode == .webview else { return }

        // Only animate if the float view is showing to avoid unnecessary work
        if FloatViewManager.shared.ballView.isShowing {
            FloatViewManager.animate(success: success, matchedResponseModifier: matchedResponseModifier)
        }
        
        viewModel.applyFilter(for: currentMode)
        applyAdvancedFilter()
        
        // Use batch updates for better performance
        reloadTableView()

        if needScrollToEnd {
            scrollToBottom()
        }
    }
    
    private func updateHTTPStatistics() {
        // Skip statistics update if not visible or not needed
        guard currentMode == .http || currentMode == .webview else { return }
        guard view.window != nil else { return }
        
        // Use appropriate data based on current mode
        let requests = currentMode == .webview ? viewModel.webViewModels : viewModel.httpModels
        
        // Total requests
        let requestCount = requests.count
        
        // Success rate
        let successCount = requests.filter { $0.isSuccess }.count
        let successRate = requests.isEmpty ? 0 : (Double(successCount) / Double(requests.count)) * 100
        let formattedSuccessRate = String(format: "%.1f%%", successRate)
        
        // Average response time
        let durations = requests.compactMap { request -> Double? in
            guard let duration = request.totalDuration else { return nil }
            return Double(duration.replacingOccurrences(of: " (s)", with: ""))
        }
        
        let averageDuration: String
        if !durations.isEmpty {
            let avgDuration = durations.reduce(0, +) / Double(durations.count)
            if avgDuration < 1.0 {
                averageDuration = String(format: "%.0fms", avgDuration * 1000)
            } else {
                averageDuration = String(format: "%.2fs", avgDuration)
            }
        } else {
            averageDuration = "0ms"
        }
        
        // Total time
        let totalDuration: String
        if !durations.isEmpty {
            let totalTime = durations.reduce(0, +)
            if totalTime < 1.0 {
                totalDuration = String(format: "%.0fms", totalTime * 1000)
            } else {
                totalDuration = String(format: "%.2fs", totalTime)
            }
        } else {
            totalDuration = "0ms"
        }
        statsHeaderView.update(
            requests: requestCount,
            successRate: formattedSuccessRate,
            average: averageDuration,
            total: totalDuration
        )
    }
    
    private func startStatsTimer() {
        guard statsUpdateTimer == nil else { return }
        statsUpdateTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            DispatchQueue.main.async {
                if self?.currentMode == .http || self?.currentMode == .webview {
                    self?.updateHTTPStatistics()
                }
            }
        }
    }
    
    private func stopStatsTimer() {
        statsUpdateTimer?.invalidate()
        statsUpdateTimer = nil
    }
    
    // MARK: - HTTP Header Bar

    private func setupHTTPHeaderBar() {
        view.addSubview(httpHeaderStackView)
        httpHeaderStackView.addArrangedSubview(breakpointToggleButton)
        httpHeaderStackView.addArrangedSubview(statsHeaderView)
        httpHeaderStackView.addArrangedSubview(filterButton)

        breakpointToggleButton.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        breakpointToggleButton.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
        filterButton.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        filterButton.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
        statsHeaderView.setContentHuggingPriority(.defaultLow, for: .horizontal)
        statsHeaderView.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        breakpointToggleButton.addTarget(self, action: #selector(toggleNetworkBreakpoints), for: .touchUpInside)
        filterButton.addTarget(self, action: #selector(showFilterOptions), for: .touchUpInside)

        if #available(iOS 14.0, *) {
            breakpointToggleButton.accessibilityHint = "Toggles network breakpoints on or off. Long press to manage breakpoint rules."
            breakpointToggleButton.showsMenuAsPrimaryAction = false
            breakpointToggleButton.menu = UIMenu(children: [
                UIAction(
                    title: "Manage Breakpoints",
                    image: UIImage(systemName: "slider.horizontal.3")
                ) { [weak self] _ in
                    self?.showNetworkBreakpointSettings()
                }
            ])
        } else {
            breakpointToggleButton.accessibilityHint = "Toggles network breakpoints on or off"
        }

        // Priority 999 avoids UISV-hiding constraint conflicts when a button is hidden in WebView mode or when beta is off.
        let buttonSize: CGFloat = 44
        let breakpointWidth = breakpointToggleButton.widthAnchor.constraint(equalToConstant: buttonSize)
        breakpointWidth.priority = UILayoutPriority(999)
        let breakpointHeight = breakpointToggleButton.heightAnchor.constraint(equalToConstant: buttonSize)
        breakpointHeight.priority = UILayoutPriority(999)
        let filterWidth = filterButton.widthAnchor.constraint(equalToConstant: buttonSize)
        filterWidth.priority = UILayoutPriority(999)
        let filterHeight = filterButton.heightAnchor.constraint(equalToConstant: buttonSize)
        filterHeight.priority = UILayoutPriority(999)

        NSLayoutConstraint.activate([
            httpHeaderStackView.topAnchor.constraint(equalTo: segmentedControl.bottomAnchor, constant: 8),
            httpHeaderStackView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            httpHeaderStackView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            statsHeaderView.heightAnchor.constraint(greaterThanOrEqualToConstant: 58),
            breakpointWidth,
            breakpointHeight,
            filterWidth,
            filterHeight
        ])

        updateBreakpointToggleAppearance()
    }

    @objc private func toggleNetworkBreakpoints() {
        let state = NetworkBreakpointListState.shared
        guard state.isBetaEnabled else { return }
        state.isGlobalEnabled.toggle()
        UISelectionFeedbackGenerator().selectionChanged()
        updateBreakpointToggleAppearance(animated: true)
        addNavigationButtons()
        tableView.reloadData()
    }

    private func showNetworkBreakpointSettings() {
        guard NetworkBreakpointListState.shared.isBetaEnabled else { return }
        let controller = NetworkDebugSettingsController()
        navigationController?.pushViewController(controller, animated: true)
    }

    private func updateBreakpointToggleAppearance(animated: Bool = false) {
        let state = NetworkBreakpointListState.shared
        let isBetaEnabled = state.isBetaEnabled
        breakpointToggleButton.isHidden = currentMode != .http || !isBetaEnabled
        guard isBetaEnabled else { return }

        let isEnabled = state.isGlobalEnabled
        let applyAppearance = {
            let iconState: BreakpointRibbonState = isEnabled ? .active : .none
            self.breakpointToggleButton.setImage(iconState.iconImage(), for: .normal)
            self.breakpointToggleButton.isSelected = isEnabled
            self.breakpointToggleButton.backgroundColor = isEnabled
                ? DebugSwiftTheme.Colors.accent.withAlphaComponent(0.22)
                : DebugSwiftTheme.Colors.interactiveSurface
            self.breakpointToggleButton.layer.borderWidth = isEnabled ? 1 : 0
            self.breakpointToggleButton.layer.borderColor = isEnabled
                ? DebugSwiftTheme.Colors.accent.withAlphaComponent(0.45).cgColor
                : nil
            self.breakpointToggleButton.accessibilityValue = isEnabled ? "Enabled" : "Disabled"
        }

        if animated && !UIAccessibility.isReduceMotionEnabled {
            UIView.animate(withDuration: 0.2, animations: applyAppearance)
        } else {
            applyAppearance()
        }
    }
    
    @objc private func showFilterOptions() {
        let filterController = HTTPFilterController(currentFilter: currentFilter) { [weak self] newFilter in
            self?.currentFilter = newFilter
            self?.applyAdvancedFilter()
            self?.updateFilterButtonAppearance()
            self?.reloadTableView()
        }
        
        let navController = UINavigationController(rootViewController: filterController)
        present(navController, animated: true)
    }
    
    private func updateFilterButtonAppearance() {
        UIView.animate(withDuration: 0.2) {
            if self.currentFilter.isActive {
                self.filterButton.setImage(UIImage(systemName: "line.3.horizontal.decrease.circle.fill"), for: .normal)
                self.filterButton.backgroundColor = UIColor.systemBlue.withAlphaComponent(0.2)
                self.filterButton.tintColor = .systemBlue
                self.filterButton.transform = CGAffineTransform(scaleX: 1.1, y: 1.1)
                self.filterButton.accessibilityValue = "Active"
            } else {
                self.filterButton.setImage(UIImage(systemName: "line.3.horizontal.decrease.circle"), for: .normal)
                self.filterButton.backgroundColor = UIColor.systemBlue.withAlphaComponent(0.1)
                self.filterButton.tintColor = .systemBlue
                self.filterButton.transform = CGAffineTransform.identity
                self.filterButton.accessibilityValue = "Inactive"
            }
        }
    }
    
    private func applyAdvancedFilter() {
        guard currentMode == .http || currentMode == .webview else { return }
        
        viewModel.applyAdvancedFilter(currentFilter, for: currentMode)
    }
    
    // MARK: - Segmented Control
    
    private func setupSegmentedControl() {
        view.addSubview(segmentedControl)
        DebugSwiftTheme.apply(to: segmentedControl)
        segmentedControl.accessibilityLabel = "Network inspection mode"
        segmentedControl.accessibilityIdentifier = "DebugSwift.networkMode"
        segmentedControl.addTarget(self, action: #selector(segmentedControlChanged), for: .valueChanged)
        
        NSLayoutConstraint.activate([
            segmentedControl.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            segmentedControl.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            segmentedControl.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            segmentedControl.heightAnchor.constraint(equalToConstant: 36)
        ])
    }
    
    @objc private func segmentedControlChanged() {
        switch segmentedControl.selectedSegmentIndex {
        case 0:
            currentMode = .http
        case 1:
            currentMode = .websocket
        case 2:
            currentMode = .webview
        default:
            currentMode = .http
        }
        updateSearchPlaceholder()
        updateVisibilityForMode()
        loadCurrentModeData()
        addNavigationButtons()
    }
    
    private func updateVisibilityForMode() {
        let showsHTTPControls = currentMode != .websocket
        let showsBreakpoints = currentMode == .http && NetworkBreakpointListState.shared.isBetaEnabled
        httpHeaderStackView.isHidden = !showsHTTPControls
        breakpointToggleButton.isHidden = !showsBreakpoints

        tableTopToStatsConstraint?.isActive = showsHTTPControls
        tableTopToSegmentConstraint?.isActive = !showsHTTPControls

        let duration = UIAccessibility.isReduceMotionEnabled ? 0.0 : 0.3
        UIView.animate(withDuration: duration) {
            self.view.layoutIfNeeded()
        }
    }

    private func endpointBreakpointPattern(for model: HttpModel) -> String {
        model.url?.absoluteString.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    private func endpointBreakpointMethod(for model: HttpModel) -> HTTPMethod? {
        guard let raw = model.method?.uppercased() else { return nil }
        return HTTPMethod(rawValue: raw)
    }
    
    private func updateSearchPlaceholder() {
        switch currentMode {
        case .http:
            searchController.searchBar.placeholder = "Search requests"
        case .websocket:
            searchController.searchBar.placeholder = "Search connections"
        case .webview:
            searchController.searchBar.placeholder = "Search WebView requests"
        }
    }
    
    // MARK: - Data Loading
    
    private func loadCurrentModeData() {
        switch currentMode {
        case .http:
            viewModel.applyFilter(for: .http)
            updateHTTPStatistics()
            reloadTableView()
        case .websocket:
            loadWebSocketConnections()
        case .webview:
            viewModel.applyFilter(for: .webview)
            updateHTTPStatistics() // WebView requests use HTTP statistics
            reloadTableView()
        }
    }
    
    @MainActor
    private func loadWebSocketConnections() {
        webSocketConnections = WebSocketDataSource.shared.getConnectionsSortedByActivity()
        applyWebSocketFilter()
        reloadTableView()
    }
    
    private func applyWebSocketFilter() {
        if let searchText = searchController.searchBar.text, !searchText.isEmpty {
            let lowercaseSearch = searchText.lowercased()
            filteredWebSocketConnections = webSocketConnections.filter { connection in
                connection.url.absoluteString.lowercased().contains(lowercaseSearch) ||
                connection.channelName?.lowercased().contains(lowercaseSearch) == true
            }
        } else {
            filteredWebSocketConnections = webSocketConnections
        }
    }

    private func setupSearchBar() {
        // iOS 26+ compatibility fix for search bar visibility issues
        if #available(iOS 18.0, *) {
            // Use broader version check since iOS 26 behavior might apply to newer iOS versions
            setupSearchBarForModernIOS()
        } else {
            setupSearchBarLegacy()
        }
    }
    
    @available(iOS 18.0, *)
    private func setupSearchBarForModernIOS() {
        // Enhanced setup for modern iOS versions (18+) including iOS 26
        navigationItem.searchController = searchController
        navigationItem.hidesSearchBarWhenScrolling = false
        
        // Configure search controller for better compatibility
        searchController.hidesNavigationBarDuringPresentation = false
        searchController.automaticallyShowsSearchResultsController = false
        searchController.obscuresBackgroundDuringPresentation = false
        
        // Force search bar placement if available
        navigationItem.preferredSearchBarPlacement = .stacked
        
        // Ensure search bar is active and visible
        definesPresentationContext = true
        
        // Force immediate setup
        DispatchQueue.main.async { [weak self] in
            self?.forceSearchBarVisibility()
        }
    }
    
    private func setupSearchBarLegacy() {
        // Standard setup for iOS versions before 18
        navigationItem.searchController = searchController
        navigationItem.hidesSearchBarWhenScrolling = false
        searchController.hidesNavigationBarDuringPresentation = false
        definesPresentationContext = true
    }
    
    private func forceSearchBarVisibility() {
        // Force layout and ensure search bar is functional
        guard let navigationController = navigationController else { return }
        
        navigationController.navigationBar.setNeedsLayout()
        navigationController.navigationBar.layoutIfNeeded()
        
        // Verify search controller is properly set up
        if let searchController = navigationItem.searchController {
            searchController.searchBar.isUserInteractionEnabled = true
            searchController.searchBar.alpha = 1.0
            
        }
    }
    
    private func addSearchBarFallback() {
        // Fallback method for iOS 26 if standard setup fails
        guard let navigationBar = navigationController?.navigationBar else { return }
        
        // Remove search controller and add search bar directly
        navigationItem.searchController = nil
        
        // Create a container view for the search bar
        let searchBarContainer = UIView()
        searchBarContainer.translatesAutoresizingMaskIntoConstraints = false
        
        // Configure search bar for direct embedding
        let searchBar = searchController.searchBar
        searchBar.translatesAutoresizingMaskIntoConstraints = false
        searchBar.delegate = self
        
        searchBarContainer.addSubview(searchBar)
        navigationBar.addSubview(searchBarContainer)
        
        NSLayoutConstraint.activate([
            searchBarContainer.topAnchor.constraint(equalTo: navigationBar.bottomAnchor),
            searchBarContainer.leadingAnchor.constraint(equalTo: navigationBar.leadingAnchor),
            searchBarContainer.trailingAnchor.constraint(equalTo: navigationBar.trailingAnchor),
            searchBarContainer.heightAnchor.constraint(equalToConstant: 44),
            
            searchBar.topAnchor.constraint(equalTo: searchBarContainer.topAnchor),
            searchBar.leadingAnchor.constraint(equalTo: searchBarContainer.leadingAnchor, constant: 8),
            searchBar.trailingAnchor.constraint(equalTo: searchBarContainer.trailingAnchor, constant: -8),
            searchBar.bottomAnchor.constraint(equalTo: searchBarContainer.bottomAnchor)
        ])
        
        // Update tableView constraints to account for the search bar
        updateTableViewConstraintsForFallbackSearchBar()
    }
    
    private func updateTableViewConstraintsForFallbackSearchBar() {
        // Adjust tableView top constraint when using fallback search bar
        tableView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 44)
        ])
    }

    private func scrollToBottom() {
        if tableView.numberOfSections > 0 {
            let lastSection = tableView.numberOfSections - 1
            let lastRow = tableView.numberOfRows(inSection: lastSection) - 1

            if lastRow >= 0 {
                let indexPath = IndexPath(row: lastRow, section: lastSection)
                tableView.scrollToRow(at: indexPath, at: .bottom, animated: false)
            }
        }
    }

    private struct NetworkMenuOption {
        let title: String
        let symbol: UIImage?
        let isActive: Bool
        let activeColor: UIColor?
        let handler: () -> Void
    }

    private func addNavigationButtons() {
        var rightBarButtons: [UIBarButtonItem] = []
        
        switch currentMode {
        case .http, .webview:
            rightBarButtons.append(makeNetworkMoreBarButton())

            if !viewModel.models.isEmpty {
                let deleteButton = UIBarButtonItem(
                    image: UIImage(systemName: "trash.circle"),
                    style: .plain,
                    target: self,
                    action: #selector(showDeleteAlert)
                )
                deleteButton.tintColor = .systemRed
                deleteButton.accessibilityLabel = "Clear captured requests"
                rightBarButtons.append(deleteButton)
            }
            
        case .websocket:
            // Clear all WebSocket connections button
            if !webSocketConnections.isEmpty {
                let clearButton = UIBarButtonItem(
                    image: UIImage(systemName: "trash.circle"),
                    style: .plain,
                    target: self,
                    action: #selector(showWebSocketClearAlert)
                )
                clearButton.tintColor = .systemRed
                clearButton.accessibilityLabel = "Clear WebSocket connections"
                rightBarButtons.append(clearButton)
            }
            
            // Refresh WebSocket connections button
            let refreshButton = UIBarButtonItem(
                image: UIImage(systemName: "arrow.clockwise"),
                style: .plain,
                target: self,
                action: #selector(refreshWebSocketConnections)
            )
            refreshButton.tintColor = .systemBlue
            refreshButton.accessibilityLabel = "Refresh WebSocket connections"
            rightBarButtons.append(refreshButton)
        }
        
        navigationItem.rightBarButtonItems = rightBarButtons
    }

    private func networkOptionSections() -> [[NetworkMenuOption]] {
        var sections: [[NetworkMenuOption]] = []

        if currentMode == .http,
           NetworkSessionPersistenceManager.isPersistenceEnabledPreference {
            sections.append([
                NetworkMenuOption(
                    title: "Session History",
                    symbol: UIImage(systemName: "clock.arrow.circlepath") ?? UIImage(systemName: "clock"),
                    isActive: false,
                    activeColor: nil
                ) { [weak self] in
                    self?.showSessionHistory()
                }
            ])
        }

        let injectionManager = NetworkInjectionManager.shared
        let isInjectionActive = injectionManager.getDelayConfig().isEnabled ||
            injectionManager.getFailureConfig().isEnabled ||
            injectionManager.getRewriteConfig().isEnabled ||
            NetworkBreakpointListState.shared.isGlobalEnabled
        let isDecryptionEnabled = DebugSwift.Network.shared.isDecryptionEnabled
        let isThresholdActive = NetworkThresholdTracker.shared.getConfig().isEnabled

        sections.append([
            NetworkMenuOption(
                title: "Network Injection",
                symbol: injectionSymbolImage(),
                isActive: isInjectionActive,
                activeColor: .systemOrange
            ) { [weak self] in
                self?.showNetworkInjectionSettings()
            },
            NetworkMenuOption(
                title: "Response Decryption",
                symbol: UIImage(systemName: isDecryptionEnabled ? "lock.open" : "lock"),
                isActive: isDecryptionEnabled,
                activeColor: .systemGreen
            ) { [weak self] in
                self?.toggleEncryptionDecryption()
            },
            NetworkMenuOption(
                title: "Request Threshold",
                symbol: UIImage(systemName: "speedometer"),
                isActive: isThresholdActive,
                activeColor: .systemBlue
            ) { [weak self] in
                self?.showRequestThreshold()
            }
        ])

        return sections
    }

    private func makeNetworkMoreBarButton() -> UIBarButtonItem {
        let sections = networkOptionSections()
        let moreButton: UIBarButtonItem

        if #available(iOS 14.0, *) {
            let children: [UIMenuElement] = sections.map { section in
                let actions = section.map { option in
                    UIAction(
                        title: option.title,
                        image: option.symbol,
                        state: option.isActive ? .on : .off
                    ) { _ in
                        option.handler()
                    }
                }
                return UIMenu(options: .displayInline, children: actions)
            }
            moreButton = UIBarButtonItem(
                image: UIImage(systemName: "ellipsis.circle"),
                menu: UIMenu(children: children)
            )
        } else {
            moreButton = CustomBarButtonItem(
                image: UIImage(systemName: "ellipsis.circle")
            ) { [weak self] sender in
                self?.presentNetworkOptionsSheet(from: sender)
            }
        }

        moreButton.accessibilityLabel = "Network options"
        moreButton.tintColor = sections.joined().first(where: \.isActive)?.activeColor
        return moreButton
    }

    private func presentNetworkOptionsSheet(from sender: UIBarButtonItem) {
        guard presentedViewController == nil else { return }

        let sheet = UIAlertController(title: "Network", message: nil, preferredStyle: .actionSheet)
        for option in networkOptionSections().joined() {
            let title = (option.isActive ? "✓ " : "") + option.title
            sheet.addAction(UIAlertAction(title: title, style: .default) { _ in
                option.handler()
            })
        }
        sheet.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        sheet.popoverPresentationController?.barButtonItem = sender
        present(sheet, animated: true)
    }

    private func injectionSymbolImage() -> UIImage? {
        if #available(iOS 16.0, *) {
            return UIImage(systemName: "syringe")
        }

        return UIImage(systemName: "pencil")
    }
    
    @objc private func showNetworkInjectionSettings() {
        let settingsController = NetworkInjectionSettingsController()
        navigationController?.pushViewController(settingsController, animated: true)
    }
    
    @objc private func showDeleteAlert() {
        let dataType = currentMode == .webview ? "WebView requests" : "HTTP requests"
        showAlert(
            with: "Warning",
            title: "This action will remove all \(dataType)",
            leftButtonTitle: "Delete",
            leftButtonStyle: .destructive,
            leftButtonHandler: { _ in
                self.clearAction()
            },
            rightButtonTitle: "Cancel",
            rightButtonStyle: .cancel
        )
    }

    private func clearAction() {
        viewModel.handleClearAction(for: currentMode)
        reloadTableView()
        addNavigationButtons()
    }

    @objc private func showRequestThreshold() {
        let thresholdController = NetworkThresholdController()
        navigationController?.pushViewController(thresholdController, animated: true)
    }
    
    @objc internal func toggleEncryptionDecryption() {
        DebugSwift.Network.shared.setDecryptionEnabled(!DebugSwift.Network.shared.isDecryptionEnabled)
        addNavigationButtons()
        
        showAlert(
            with: "Encryption Decryption",
            title: DebugSwift.Network.shared.isDecryptionEnabled ? 
                "Decryption enabled. Encrypted responses will be automatically decrypted." : 
                "Decryption disabled. Only raw responses will be shown.",
            rightButtonTitle: "OK"
        )
    }
    
    @objc private func showWebSocketClearAlert() {
        showAlert(
            with: "Warning",
            title: "This action will remove all WebSocket connections and frames",
            leftButtonTitle: "Clear All",
            leftButtonStyle: .destructive,
            leftButtonHandler: { _ in
                Task { @MainActor in
                    WebSocketDataSource.shared.removeAllConnections()
                    self.loadWebSocketConnections()
                }
            },
            rightButtonTitle: "Cancel",
            rightButtonStyle: .cancel
        )
    }
    
    @objc private func refreshWebSocketConnections() {
        loadWebSocketConnections()
    }

    @objc private func showSessionHistory() {
        let controller = NetworkSessionHistoryViewController()
        navigationController?.pushViewController(controller, animated: true)
    }
}

extension NetworkViewController: UISearchResultsUpdating {
    func updateSearchResults(for searchController: UISearchController) {
        guard let searchText = searchController.searchBar.text else { return }
        
        switch currentMode {
        case .http, .webview:
            viewModel.networkSearchWord = searchText
            viewModel.applyFilter(for: currentMode)
        case .websocket:
            applyWebSocketFilter()
        }
        
        reloadTableView()
    }
}

// MARK: - UISearchBarDelegate for iOS 26 fallback support
extension NetworkViewController: UISearchBarDelegate {
    func searchBarShouldBeginEditing(_ searchBar: UISearchBar) -> Bool {
        return true
    }
    
    func searchBarTextDidBeginEditing(_ searchBar: UISearchBar) {
        // Search bar began editing
    }
    
    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        // Handle search text changes for fallback search bar
        switch currentMode {
        case .http, .webview:
            viewModel.networkSearchWord = searchText
            viewModel.applyFilter(for: currentMode)
        case .websocket:
            applyWebSocketFilter()
        }
        
        reloadTableView()
    }
    
    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
    }
    
    func searchBarCancelButtonClicked(_ searchBar: UISearchBar) {
        searchBar.text = ""
        searchBar.resignFirstResponder()
        
        // Clear search results
        switch currentMode {
        case .http, .webview:
            viewModel.networkSearchWord = ""
            viewModel.applyFilter(for: currentMode)
        case .websocket:
            applyWebSocketFilter()
        }
        
        reloadTableView()
    }
}

extension NetworkViewController: UITableViewDelegate, UITableViewDataSource {
    private func setupTableView() {
        view.addSubview(tableView)
        DebugSwiftTheme.apply(to: tableView)
        tableView.delegate = self
        tableView.dataSource = self
        tableView.register(
            NetworkTableViewCell.self,
            forCellReuseIdentifier: "NetworkCell"
        )
        tableView.register(
            WebSocketConnectionTableViewCell.self,
            forCellReuseIdentifier: "WebSocketConnectionCell"
        )

        // Configure constraints for the tableView - account for segmented control and stats
        let statsConstraint = tableView.topAnchor.constraint(
            equalTo: httpHeaderStackView.bottomAnchor,
            constant: 8
        )
        let segmentedConstraint = tableView.topAnchor.constraint(
            equalTo: segmentedControl.bottomAnchor,
            constant: 8
        )
        tableTopToStatsConstraint = statsConstraint
        tableTopToSegmentConstraint = segmentedConstraint
        segmentedConstraint.isActive = false

        NSLayoutConstraint.activate([
            statsConstraint,
            tableView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
        ])
    }

    private func reloadTableView() {
        tableView.reloadData()
        updateEmptyState()
    }

    private func updateEmptyState() {
        let count: Int
        let hasSearch = !(searchController.searchBar.text ?? "").isEmpty

        switch currentMode {
        case .http, .webview:
            count = viewModel.models.count
        case .websocket:
            count = filteredWebSocketConnections.count
        }

        guard count == 0 else {
            tableView.backgroundView = nil
            tableView.separatorStyle = .singleLine
            return
        }

        tableView.separatorStyle = .none
        switch currentMode {
        case .http:
            emptyStateView.configure(
                symbol: hasSearch || currentFilter.isActive ? "magnifyingglass" : "network",
                title: hasSearch || currentFilter.isActive ? "No matching requests" : "No requests yet",
                message: hasSearch || currentFilter.isActive
                    ? "Change the search or filters to see more results."
                    : "Captured network traffic will appear here."
            )
        case .webview:
            emptyStateView.configure(
                symbol: hasSearch ? "magnifyingglass" : "safari",
                title: hasSearch ? "No matching requests" : "No WebView requests yet",
                message: hasSearch
                    ? "Try a different URL or search term."
                    : "Requests made by embedded web views will appear here."
            )
        case .websocket:
            emptyStateView.configure(
                symbol: hasSearch ? "magnifyingglass" : "point.3.connected.trianglepath.dotted",
                title: hasSearch ? "No matching connections" : "No WebSocket connections yet",
                message: hasSearch
                    ? "Try another connection name or URL."
                    : "Active and recent connections will appear here."
            )
        }
        tableView.backgroundView = emptyStateView
    }

    // MARK: - UITableViewDataSource

    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int {
        switch currentMode {
        case .http, .webview:
            return viewModel.models.count
        case .websocket:
            return filteredWebSocketConnections.count
        }
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        switch currentMode {
        case .http, .webview:
            let cell = tableView.dequeueReusableCell(
                withIdentifier: "NetworkCell",
                for: indexPath
            ) as! NetworkTableViewCell
            let model = viewModel.models[indexPath.row]
            cell.setup(model)
            let breakpointState = NetworkBreakpointListState.shared
            if currentMode == .http, breakpointState.isGlobalEnabled {
                let pattern = endpointBreakpointPattern(for: model)
                let method = endpointBreakpointMethod(for: model)
                let url = model.url
                cell.configureBreakpoint(
                    visible: true,
                    state: breakpointState.ribbonState(url: url, fallbackPattern: pattern, method: method)
                ) { [weak self] in
                    breakpointState.toggleRule(url: url, fallbackPattern: pattern, method: method)
                    self?.tableView.reloadData()
                }
            } else {
                cell.configureBreakpoint(visible: false, state: .none)
            }
            return cell
            
        case .websocket:
            let cell = tableView.dequeueReusableCell(
                withIdentifier: "WebSocketConnectionCell",
                for: indexPath
            ) as! WebSocketConnectionTableViewCell
            cell.configure(with: filteredWebSocketConnections[indexPath.row])
            return cell
        }
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        
        switch currentMode {
        case .http, .webview:
            let model = viewModel.models[indexPath.row]
            let controller = NetworkViewControllerDetail(model: model)
            navigationController?.pushViewController(controller, animated: true)
            
        case .websocket:
            let connection = filteredWebSocketConnections[indexPath.row]
            
            Task { @MainActor in
                // Mark connection as read
                WebSocketDataSource.shared.markConnectionAsRead(connection.id)
                
                // Present frame detail view
                let frameController = WebSocketFrameViewController(connection: connection)
                navigationController?.pushViewController(frameController, animated: true)
            }
        }
    }

    func tableView(_: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        switch currentMode {
        case .http, .webview:
            let action = UIContextualAction(style: .normal, title: "") { [weak self] _, _, _ in
                guard let self else { return }

                if let url = self.viewModel.models[indexPath.row].url {
                    UIPasteboard.general.string = url.absoluteString

                    self.showAlert(
                        with: "You can paste this url when needed.",
                        title: "Copied!"
                    )
                }
            }

            action.image = .named("doc.on.doc", default: "Copy")
            action.backgroundColor = .gray

            return UISwipeActionsConfiguration(actions: [action])
            
        case .websocket:
            let connection = filteredWebSocketConnections[indexPath.row]
            
            var actions: [UIContextualAction] = []
            
            // Copy URL action
            let copyAction = UIContextualAction(style: .normal, title: "") { [weak self] _, _, completion in
                UIPasteboard.general.string = connection.url.absoluteString
                
                self?.showAlert(
                    with: "URL copied to clipboard",
                    title: "Copied!"
                )
                completion(true)
            }
            copyAction.image = UIImage(systemName: "doc.on.doc")
            copyAction.backgroundColor = .systemBlue
            actions.append(copyAction)
            
            // Close connection action (if active)
            if connection.isActive {
                let closeAction = UIContextualAction(style: .destructive, title: "") { [weak self] _, _, completion in
                    Task { @MainActor in
                        WebSocketDataSource.shared.forceCloseConnection(connection.id)
                        self?.showAlert(
                            with: "Connection closed",
                            title: "Closed"
                        )
                        self?.loadWebSocketConnections()
                    }
                    completion(true)
                }
                closeAction.image = UIImage(systemName: "xmark.circle")
                closeAction.backgroundColor = .systemRed
                actions.append(closeAction)
            }
            
            // Clear frames action
            let clearFramesAction = UIContextualAction(style: .normal, title: "") { [weak self] _, _, completion in
                Task { @MainActor in
                    WebSocketDataSource.shared.clearFrames(for: connection.id)
                    self?.showAlert(
                        with: "All frames cleared for this connection",
                        title: "Cleared"
                    )
                    self?.loadWebSocketConnections()
                }
                completion(true)
            }
            clearFramesAction.image = UIImage(systemName: "trash")
            clearFramesAction.backgroundColor = .systemOrange
            actions.append(clearFramesAction)
            
            return UISwipeActionsConfiguration(actions: actions)
        }
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard currentMode == .http || currentMode == .webview else { return }
        let offsetY = scrollView.contentOffset.y
        let contentHeight = scrollView.contentSize.height
        let visibleHeight = scrollView.frame.height
        viewModel.isReachEnd = offsetY >= max(0, contentHeight - visibleHeight)
    }
}
