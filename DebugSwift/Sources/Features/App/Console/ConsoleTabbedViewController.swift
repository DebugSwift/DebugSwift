//
//  ConsoleTabbedViewController.swift
//  DebugSwift
//

import UIKit

final class ConsoleTabbedViewController: BaseController {
    private let segmentedControl: UISegmentedControl = {
        let control = UISegmentedControl(items: ["Prints / NSLog", "OSLog"])
        control.translatesAutoresizingMaskIntoConstraints = false
        control.selectedSegmentIndex = 0
        control.accessibilityLabel = "Console source"
        control.accessibilityIdentifier = "DebugSwift.console.tabs"
        return control
    }()

    private let contentContainer: UIView = {
        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false
        container.backgroundColor = DebugSwiftTheme.Colors.canvas
        return container
    }()

    private lazy var printConsoleController: ResourcesGenericController = {
        let controller = ResourcesGenericController(viewModel: AppConsoleViewModel())
        controller.navigationItemsDidChange = { [weak self, weak controller] in
            guard let self, let controller, self.currentViewController === controller else { return }
            self.syncNavigationItems(from: controller)
        }
        return controller
    }()

    private lazy var osLogController: UIViewController = {
        if #available(iOS 15.0, *) {
            return OSLogConsoleViewController()
        }
        return ConsoleUnavailableViewController()
    }()

    private var currentViewController: UIViewController?

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Console"
        definesPresentationContext = true
        segmentedControl.addTarget(self, action: #selector(selectionChanged), for: .valueChanged)
        setupLayout()
        show(printConsoleController)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if let currentViewController {
            syncNavigationItems(from: currentViewController)
        }
    }

    private func setupLayout() {
        view.backgroundColor = DebugSwiftTheme.Colors.canvas
        DebugSwiftTheme.apply(to: segmentedControl)
        view.addSubview(segmentedControl)
        view.addSubview(contentContainer)

        NSLayoutConstraint.activate([
            segmentedControl.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            segmentedControl.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 18),
            segmentedControl.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -18),
            segmentedControl.heightAnchor.constraint(equalToConstant: 38),

            contentContainer.topAnchor.constraint(equalTo: segmentedControl.bottomAnchor, constant: 10),
            contentContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            contentContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            contentContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    @objc private func selectionChanged() {
        let controller = segmentedControl.selectedSegmentIndex == 0
            ? printConsoleController
            : osLogController
        show(controller)
    }

    private func show(_ controller: UIViewController) {
        guard currentViewController !== controller else { return }

        let isVisible = view.window != nil
        if let currentViewController {
            navigationItem.searchController?.isActive = false
            currentViewController.willMove(toParent: nil)
            if isVisible {
                currentViewController.beginAppearanceTransition(false, animated: false)
            }
            currentViewController.view.removeFromSuperview()
            currentViewController.removeFromParent()
            if isVisible {
                currentViewController.endAppearanceTransition()
            }
        }

        addChild(controller)
        if isVisible {
            controller.beginAppearanceTransition(true, animated: false)
        }
        contentContainer.addSubview(controller.view)
        controller.view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            controller.view.topAnchor.constraint(equalTo: contentContainer.topAnchor),
            controller.view.leadingAnchor.constraint(equalTo: contentContainer.leadingAnchor),
            controller.view.trailingAnchor.constraint(equalTo: contentContainer.trailingAnchor),
            controller.view.bottomAnchor.constraint(equalTo: contentContainer.bottomAnchor)
        ])
        controller.didMove(toParent: self)
        if isVisible {
            controller.endAppearanceTransition()
        }

        currentViewController = controller
        syncNavigationItems(from: controller)
    }

    private func syncNavigationItems(from controller: UIViewController) {
        navigationItem.title = "Console"
        navigationItem.searchController = controller.navigationItem.searchController
        navigationItem.hidesSearchBarWhenScrolling = controller.navigationItem.hidesSearchBarWhenScrolling
        navigationItem.rightBarButtonItems = controller.navigationItem.rightBarButtonItems
    }
}

private final class ConsoleUnavailableViewController: BaseController {
    private let messageLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = "OSLog Console requires iOS 15 or newer."
        label.textColor = .secondaryLabel
        label.font = .preferredFont(forTextStyle: .body)
        label.textAlignment = .center
        label.numberOfLines = 0
        return label
    }()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.addSubview(messageLabel)
        NSLayoutConstraint.activate([
            messageLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            messageLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
            messageLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }
}
