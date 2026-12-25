import UIKit

@MainActor
final class DiagnosticsViewController: UITableViewController {
    private typealias Section = DiagnosticsReport.Section

    private var selected = Set<Section>()
    private var groups = [[Section]]()
    private var preparing: Task<Void, Never>?

    init() {
        super.init(style: .insetGrouped)
        title = "Share Diagnostics"
    }

    required init?(coder _: NSCoder) { nil }

    override func viewDidLoad() {
        super.viewDidLoad()
        let available = Section.allCases.filter { section in section.isAvailable }
        let defaults = available.filter(\.includedByDefault)
        selected = Set(defaults)
        groups = [defaults, available.filter { !$0.includedByDefault }]
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "Preview", style: .plain, target: self, action: #selector(preview)
        )
        navigationItem.rightBarButtonItem?.accessibilityIdentifier = "DebugSwift.diagnostics.preview"
    }

    override func numberOfSections(in _: UITableView) -> Int { groups.count }

    override func tableView(_: UITableView, numberOfRowsInSection section: Int) -> Int {
        groups[section].count
    }

    override func tableView(_: UITableView, titleForHeaderInSection section: Int) -> String? {
        section == 0 ? "Report" : "Optional"
    }

    override func tableView(_: UITableView, titleForFooterInSection section: Int) -> String? {
        section == 0
            ? "Up to \(DiagnosticsReport.entryLimit) recent entries per log and five saved crashes. Requests include host, method, status and duration. No headers or bodies."
            : "Review the report before sharing. Text and screenshots may still contain personal information."
    }

    override func tableView(_: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let section = groups[indexPath.section][indexPath.row]
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
        cell.textLabel?.text = section.rawValue
        cell.textLabel?.numberOfLines = 0
        cell.accessoryType = selected.contains(section) ? .checkmark : .none
        cell.accessibilityTraits = selected.contains(section) ? [.button, .selected] : .button
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let section = groups[indexPath.section][indexPath.row]
        selected.formSymmetricDifference([section])
        tableView.reloadRows(at: [indexPath], with: .none)
        navigationItem.rightBarButtonItem?.isEnabled = !selected.isEmpty
    }

    static func screenshotSource(in window: UIWindow) -> UIView? {
        // The floating inspector lives in a separate window above the host app.
        guard window is CustomWindow else { return window.rootViewController?.viewIfLoaded }
        guard let scene = window.windowScene else { return nil }
        let hosts = scene.windows.filter {
            $0.windowLevel == .normal && !$0.isHidden && $0.alpha > 0 && !($0 is CustomWindow)
        }
        if let keyWindow = hosts.first(where: \.isKeyWindow) {
            return keyWindow.rootViewController?.viewIfLoaded
        }
        // The inspector can become key. Never guess between multiple app windows.
        guard window.isKeyWindow, hosts.count == 1 else { return nil }
        return hosts.first?.rootViewController?.viewIfLoaded
    }

    @objc
    private func preview() {
        guard preparing == nil else { return }
        var image: Data?
        if selected.contains(.screenshot) {
            guard let window = view.window, let source = Self.screenshotSource(in: window),
                  !source.bounds.isEmpty else {
                showDiagnosticsError("Could not capture the app window.")
                return
            }
            image = UIGraphicsImageRenderer(bounds: source.bounds).pngData { context in
                source.layer.render(in: context.cgContext)
            }
        }
        let button = navigationItem.rightBarButtonItem
        showProgress()
        tableView.allowsSelection = false
        preparing = Task {
            defer {
                tableView.allowsSelection = true
                navigationItem.rightBarButtonItem = button
                preparing = nil
            }
            do {
                let report = try await DiagnosticsReport.snapshot(including: selected, screenshot: image)
                guard !Task.isCancelled, navigationController?.topViewController === self else { return }
                navigationController?.pushViewController(DiagnosticsPreview(report: report), animated: true)
            } catch {
                if !Task.isCancelled { showDiagnosticsError("Could not prepare the report. Try again.") }
            }
        }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        preparing?.cancel()
    }
}

private final class DiagnosticsPreview: UIViewController {
    private let report: DiagnosticsReport
    private var preparing: Task<Void, Never>?

    init(report: DiagnosticsReport) {
        self.report = report
        super.init(nibName: nil, bundle: nil)
        title = "Review Report"
    }

    required init?(coder _: NSCoder) { nil }

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .action, target: self, action: #selector(share)
        )
        navigationItem.rightBarButtonItem?.accessibilityIdentifier = "DebugSwift.diagnostics.share"
        navigationItem.rightBarButtonItem?.accessibilityLabel = "Share archive"
        let preview = UITextView()
        preview.isEditable = false
        preview.textContainerInset = UIEdgeInsets(top: 16, left: 16, bottom: 20, right: 16)
        let content = NSMutableAttributedString(string: report.text, attributes: [
            .font: UIFont.preferredFont(forTextStyle: .body), .foregroundColor: UIColor.label
        ])
        if let bytes = report.screenshot, let image = UIImage(data: bytes) {
            let attachment = NSTextAttachment()
            attachment.image = image
            let width = min(view.bounds.width - 50, image.size.width)
            attachment.bounds = CGRect(x: 0, y: 0, width: width, height: image.size.height * width / image.size.width)
            content.insert(NSAttributedString(string: "\n"), at: 0)
            content.insert(NSAttributedString(attachment: attachment), at: 0)
        }
        preview.attributedText = content
        preview.accessibilityIdentifier = "DebugSwift.diagnostics.report"
        view = preview
    }

    @objc
    private func share() {
        guard preparing == nil, let button = navigationItem.rightBarButtonItem else { return }
        showProgress()
        preparing = Task {
            defer {
                preparing = nil
                navigationItem.rightBarButtonItem = button
            }
            do {
                let archive = try await Task.detached(priority: .userInitiated) { [report] in
                    try report.archive()
                }.value
                guard !Task.isCancelled, view.window != nil, presentedViewController == nil else {
                    try archive.remove()
                    return
                }
                navigationItem.rightBarButtonItem = button
                let activity = UIActivityViewController(activityItems: [archive.url], applicationActivities: nil)
                activity.popoverPresentationController?.barButtonItem = button
                activity.completionWithItemsHandler = { _, _, _, error in
                    do {
                        try archive.remove()
                    } catch {
                        Debug.print("Failed to remove diagnostics archive")
                    }
                    if error != nil { Debug.print("Failed to share diagnostics archive") }
                }
                present(activity, animated: true)
            } catch {
                if !Task.isCancelled { showDiagnosticsError("Could not create the ZIP archive.") }
            }
        }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        preparing?.cancel()
    }
}

private extension UIViewController {
    func showProgress() {
        let spinner = UIActivityIndicatorView(style: .medium)
        spinner.accessibilityLabel = "Preparing diagnostics"
        spinner.startAnimating()
        navigationItem.rightBarButtonItem = UIBarButtonItem(customView: spinner)
    }

    func showDiagnosticsError(_ message: String) {
        let alert = UIAlertController(title: "Share Diagnostics", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}
