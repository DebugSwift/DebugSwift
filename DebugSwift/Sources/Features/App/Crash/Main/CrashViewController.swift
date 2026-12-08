//
//  CrashViewController.swift
//  DebugSwift
//
//  Created by Matheus Gois on 20/12/23.
//

import UIKit

final class CrashViewController: BaseController {
    private let tableView: UITableView = {
        let tableView = UITableView(frame: .zero, style: .plain)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        return tableView
    }()

    private let viewModel = CrashViewModel()

    override init() {
        super.init()
        setupTabBar()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupTable()
    }

    func setupTable() {
        DebugSwiftTheme.apply(to: tableView)
        tableView.separatorStyle = .none
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 124
        tableView.delegate = self
        tableView.dataSource = self
        tableView.register(CrashListCell.self, forCellReuseIdentifier: CrashListCell.identifier)
        view.backgroundColor = DebugSwiftTheme.Colors.canvas
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        updateEmptyState()
    }

    func setupTabBar() {
        title = "Crashes"
        tabBarItem = UITabBarItem(
            title: title,
            image: .named(
                "square.grid.2x2",
                default: title ?? ""
            ),
            tag: 3
        )

        guard viewModel.numberOfItems() != .zero else { return }
        addRightBarButton(
            image: .named("trash.circle", default: "Clean"),
            tintColor: .red
        ) { [weak self] in
            self?.showAlert(
                with: "Warning",
                title: "This action remove all data",
                leftButtonTitle: "Delete",
                leftButtonStyle: .destructive,
                leftButtonHandler: { _ in
                    self?.viewModel.handleClearAction()
                    self?.tableView.reloadData()
                    self?.updateEmptyState()
                },
                rightButtonTitle: "Cancel",
                rightButtonStyle: .cancel
            )
        }
    }

    private func updateEmptyState() {
        guard viewModel.numberOfItems() == 0 else {
            tableView.backgroundView = nil
            return
        }

        tableView.backgroundView = DebugSwiftMessageStateView(
            symbol: "checkmark.seal",
            title: "No crash reports",
            message: "Crash reports captured by DebugSwift will appear here."
        )
    }
}

extension CrashViewController: UITableViewDataSource, UITableViewDelegate {
    func numberOfSections(in _: UITableView) -> Int {
        Features.allCases.count
    }

    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int {
        viewModel.numberOfItems()
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let feature = Features(rawValue: indexPath.section)

        switch feature {
        case .crashes:
            let data = viewModel.dataSourceForItem(atIndex: indexPath.row)
            let cell = tableView.dequeueReusableCell(
                withIdentifier: CrashListCell.identifier,
                for: indexPath
            ) as! CrashListCell
            cell.configure(with: data)
            return cell
        default:
            return .init()
        }
    }

    func tableView(_: UITableView, heightForRowAt _: IndexPath) -> CGFloat {
        UITableView.automaticDimension
    }

    func tableView(_: UITableView, titleForHeaderInSection section: Int) -> String? {
        section == 0 && viewModel.numberOfItems() != 0 ? "Saved crashes" : nil
    }

    func tableView(_: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: false)
        var controller: UIViewController?
        switch Features(rawValue: indexPath.section) {
        case .crashes:
            let data = viewModel.data[indexPath.row]
            let viewModel = CrashDetailViewModel(data: data)
            controller = CrashDetailViewController(viewModel: viewModel)
        default:
            break
        }
        if let controller {
            navigationController?.pushViewController(controller, animated: true)
        }
    }
}

extension CrashViewController {
    enum Features: Int, CaseIterable {
        case crashes
    }
}
