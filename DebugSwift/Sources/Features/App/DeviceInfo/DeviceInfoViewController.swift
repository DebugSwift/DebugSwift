import UIKit

@MainActor
final class DeviceInfoViewController: BaseTableController {
    private var infoGroups: [UserInfo.Group] {
        UserInfo.sections
    }

    override init() {
        super.init(style: .insetGrouped)
        title = "Device Info"
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Device Info"
        tableView.register(DeviceInfoCell.self, forCellReuseIdentifier: DeviceInfoCell.identifier)
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 80
        tableView.separatorInset = UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 16)
        setupRefreshButton()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        tableView.reloadData()
    }

    private func setupRefreshButton() {
        let refreshButton = UIBarButtonItem(
            barButtonSystemItem: .refresh,
            target: self,
            action: #selector(refreshDeviceInfo)
        )
        refreshButton.accessibilityLabel = "Refresh device information"
        navigationItem.rightBarButtonItem = refreshButton
    }

    @objc private func refreshDeviceInfo() {
        Task { @MainActor in
            await APNSTokenManager.shared.refreshRegistrationStatus()
            tableView.reloadData()
            showToast(message: "Device information refreshed")
        }
    }

    private func copy(_ value: String) {
        UIPasteboard.general.string = value
        showToast(message: "Copied to clipboard")
    }

    private func showToast(message: String) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        present(alert, animated: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            alert.dismiss(animated: true)
        }
    }

    override func numberOfSections(in _: UITableView) -> Int {
        infoGroups.count
    }

    override func tableView(_: UITableView, numberOfRowsInSection section: Int) -> Int {
        guard infoGroups.indices.contains(section) else { return 0 }
        return infoGroups[section].infos.count
    }

    override func tableView(_: UITableView, titleForHeaderInSection section: Int) -> String? {
        guard infoGroups.indices.contains(section) else { return nil }
        return infoGroups[section].title
    }

    override func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(
            withIdentifier: DeviceInfoCell.identifier,
            for: indexPath
        ) as! DeviceInfoCell
        let info = infoGroups[indexPath.section].infos[indexPath.row]
        cell.configure(with: info)
        cell.delegate = self
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: false)
        let info = infoGroups[indexPath.section].infos[indexPath.row]
        copy(info.detail)
    }

    override func tableView(
        _ tableView: UITableView,
        willDisplayHeaderView view: UIView,
        forSection _: Int
    ) {
        guard let header = view as? UITableViewHeaderFooterView else { return }
        header.textLabel?.font = UIFontMetrics(forTextStyle: .subheadline).scaledFont(
            for: .systemFont(ofSize: 14, weight: .semibold)
        )
        header.textLabel?.textColor = DebugSwiftTheme.Colors.secondaryText
        header.textLabel?.adjustsFontForContentSizeCategory = true
    }
}

extension DeviceInfoViewController: DeviceInfoCellDelegate {
    func deviceInfoCell(_: DeviceInfoCell, didRequestCopy value: String) {
        copy(value)
    }
}
