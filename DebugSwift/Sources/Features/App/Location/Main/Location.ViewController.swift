//
//  Location.ViewController.swift
//  DebugSwift
//
//  Created by Matheus Gois on 19/12/23.
//

import CoreLocation
import Foundation
import UIKit

final class LocationViewController: BaseController {
    private let tableView: UITableView = {
        let tableView = UITableView(frame: .zero, style: .plain)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        return tableView
    }()

    private var resetButton: UIBarButtonItem? {
        navigationItem.rightBarButtonItem
    }

    private let viewModel = LocationViewModel()

    override init() {
        super.init()
        setup()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupTable()
    }

    func resetLocation() {
        viewModel.resetLocation()
        resetButton?.isEnabled = false
        tableView.reloadData()
    }

    func setupTable() {
        DebugSwiftTheme.apply(to: tableView)
        tableView.separatorStyle = .none
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 88
        tableView.estimatedSectionHeaderHeight = 76
        if #available(iOS 15.0, *) {
            tableView.sectionHeaderTopPadding = 0
        }
        tableView.delegate = self
        tableView.dataSource = self
        tableView.register(
            LocationOptionCell.self,
            forCellReuseIdentifier: LocationOptionCell.identifier
        )

        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        addRightBarButton(
            image: UIImage(systemName: "location.slash.circle"),
            tintColor: .red
        ) { [weak self] in
            self?.resetLocation()
        }
        resetButton?.accessibilityLabel = "Reset simulated location"
        resetButton?.accessibilityHint = "Clears the active simulated location."
        resetButton?.isEnabled = viewModel.hasSelectedLocation
    }

    func setup() {
        title = "Simulate Location"
    }
}

extension LocationViewController: UITableViewDataSource, UITableViewDelegate {
    func numberOfSections(in _: UITableView) -> Int {
        2
    }

    func tableView(_: UITableView, numberOfRowsInSection section: Int) -> Int {
        section == 0 ? 1 : viewModel.locations.count
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(
            withIdentifier: LocationOptionCell.identifier,
            for: indexPath
        ) as! LocationOptionCell

        if indexPath.section == 0 {
            cell.configure(
                title: "Choose on map",
                subtitle: viewModel.customDescription ?? "Pick a point anywhere on the map",
                symbolName: "map.fill",
                symbolColor: .systemTeal,
                isSelected: viewModel.customSelected,
                showsDisclosure: true,
                accessibilityIdentifier: "DebugSwift.location.custom"
            )
            return cell
        }

        let location = viewModel.locations[indexPath.row]
        cell.configure(
            title: location.title,
            subtitle: viewModel.coordinateSummary(for: location),
            symbolName: "mappin.and.ellipse",
            symbolColor: .systemBlue,
            isSelected: viewModel.selectedIndex == indexPath.row + 1,
            showsDisclosure: false,
            accessibilityIdentifier: "DebugSwift.location.preset.\(indexPath.row)"
        )
        return cell
    }

    func tableView(_: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        let header = LocationSectionHeaderView()
        if section == 0 {
            header.configure(
                title: "Custom location",
                subtitle: "Choose any point on the map."
            )
        } else {
            header.configure(
                title: "Preset locations",
                subtitle: "Quickly switch to a common test destination."
            )
        }
        return header
    }

    func tableView(_: UITableView, heightForHeaderInSection _: Int) -> CGFloat {
        UITableView.automaticDimension
    }

    func tableView(_: UITableView, heightForFooterInSection _: Int) -> CGFloat {
        .leastNormalMagnitude
    }

    func tableView(_: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: false)
        if indexPath.section == 0 {
            let controller = MapSelectionViewController(
                selectedLocation: LocationToolkit.shared.simulatedLocation,
                delegate: self
            )
            navigationController?.pushViewController(controller, animated: true)
        } else {
            viewModel.selectedIndex = indexPath.row + 1
            let location = viewModel.locations[indexPath.row]
            LocationToolkit.shared.simulatedLocation = CLLocation(
                latitude: location.latitude,
                longitude: location.longitude
            )
            resetButton?.isEnabled = true
            tableView.reloadData()
        }
    }
}

extension LocationViewController: LocationSelectionDelegate {
    func didSelectLocation(_ location: CLLocation) {
        LocationToolkit.shared.simulatedLocation = location
        resetButton?.isEnabled = true
        viewModel.selectedIndex = .zero
        tableView.reloadData()
    }
}
