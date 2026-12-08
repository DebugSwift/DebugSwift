//
//  CrashDetailViewController.swift
//  DebugSwift
//
//  Created by Matheus Gois on 20/12/23.
//

import UIKit

final class CrashDetailViewController: BaseController {
    private let tableView: UITableView = {
        let tableView = UITableView(frame: .zero, style: .plain)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        return tableView
    }()

    private let viewModel: CrashDetailViewModel

    init(viewModel: CrashDetailViewModel) {
        self.viewModel = viewModel
        super.init()
        setupTabBar()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupTable()
        setupShare()
        setupSymbolication()
    }

    private func setupTable() {
        DebugSwiftTheme.apply(to: tableView)
        tableView.separatorStyle = .none
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 76
        tableView.estimatedSectionHeaderHeight = 48
        tableView.sectionHeaderHeight = UITableView.automaticDimension
        tableView.delegate = self
        tableView.dataSource = self

        tableView.register(CrashDetailValueCell.self, forCellReuseIdentifier: CrashDetailValueCell.identifier)
        tableView.register(DebugSwiftFeatureCardCell.self, forCellReuseIdentifier: DebugSwiftFeatureCardCell.identifier)
        tableView.register(CrashStackFrameCell.self, forCellReuseIdentifier: CrashStackFrameCell.identifier)
        tableView.register(
            CrashDetailSectionHeaderView.self,
            forHeaderFooterViewReuseIdentifier: CrashDetailSectionHeaderView.identifier
        )

        view.backgroundColor = DebugSwiftTheme.Colors.canvas
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    /// Load the build-time symbol map (if bundled) and pre-resolve the crash's
    /// traces so the stack-trace section renders human-readable symbols.
    /// Falls back silently to raw traces when no map is available.
    private func setupSymbolication() {
        if let mapURL = Bundle.main.url(forResource: "symbol_map", withExtension: "json") {
            SymbolicatorAdapter.shared.load(from: mapURL.path)
        }

        viewModel.symbolicateTraces()
        tableView.reloadData()
    }

    private func setupTabBar() {
        title = viewModel.data.type.displayName
    }

    private func setupShare() {
        addRightBarButton(
            image: .named("square.and.arrow.up", default: "Share")
        ) { [weak self] in
            self?.presentShareOptions()
        }
    }

    private func presentShareOptions() {
        let actionSheet = UIAlertController(
            title: nil,
            message: nil,
            preferredStyle: .actionSheet
        )

        actionSheet.addAction(
            UIAlertAction(
                title: "share-as-pdf".localized(),
                style: .default
            ) { [weak self] _ in
                self?.shareAsPDF()
            }
        )

        actionSheet.addAction(
            UIAlertAction(
                title: "copy-text".localized(),
                style: .default
            ) { [weak self] _ in
                self?.copyCrashText()
            }
        )

        actionSheet.addAction(UIAlertAction(title: "close".localized(), style: .cancel))

        if let popover = actionSheet.popoverPresentationController {
            popover.barButtonItem = navigationItem.rightBarButtonItem
        }

        present(actionSheet, animated: true)
    }

    private func shareAsPDF() {
        let image = viewModel.data.context.uiImage

        guard let pdf = PDFManager.generatePDF(
            title: title ?? "",
            body: viewModel.getAllValues(),
            image: image,
            logs: viewModel.data.context.consoleOutput
        ) else {
            Debug.print("Failure in create PDF")
            return
        }

        guard let fileURL = PDFManager.savePDFData(
            pdf,
            fileName: "Crash-\(UUID().uuidString).pdf"
        ) else {
            Debug.print("Failure to save PDF")
            return
        }

        let activity = UIActivityViewController(
            activityItems: [fileURL],
            applicationActivities: nil
        )

        if let popover = activity.popoverPresentationController {
            popover.sourceView = tableView
            popover.permittedArrowDirections = .up
        }
        present(activity, animated: true, completion: nil)
    }

    private func copyCrashText() {
        UIPasteboard.general.string = viewModel.getAllValues()
        showAlert(
            with: "crash.copied.description".localized(),
            title: "crash.copied.title".localized()
        )
    }
}

extension CrashDetailViewController: UITableViewDataSource, UITableViewDelegate {
    func numberOfSections(in _: UITableView) -> Int {
        Features.allCases.count
    }

    func tableView(_: UITableView, numberOfRowsInSection section: Int) -> Int {
        viewModel.numberOfItems(section: section)
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let feature = Features(rawValue: indexPath.section)
        guard let data = viewModel.dataSourceForItem(indexPath) else { return UITableViewCell() }

        switch feature {
        case .details:
            let cell = tableView.dequeueReusableCell(
                withIdentifier: CrashDetailValueCell.identifier,
                for: indexPath
            ) as! CrashDetailValueCell
            let displayData = detailDisplayData(at: indexPath.row, info: data)
            cell.configure(
                title: displayData.title,
                value: displayData.value,
                accessibilityIdentifier: "DebugSwift.crash.detail.\(indexPath.row)"
            )
            return cell

        case .context:
            let cell = tableView.dequeueReusableCell(
                withIdentifier: DebugSwiftFeatureCardCell.identifier,
                for: indexPath
            ) as! DebugSwiftFeatureCardCell
            let appearance = contextAppearance(for: data.title)
            cell.configure(
                title: data.title,
                subtitle: data.detail,
                symbolName: appearance.symbolName,
                symbolColor: appearance.symbolColor,
                isOn: nil,
                accessibilityIdentifier: "DebugSwift.crash.context.\(indexPath.row)"
            )
            return cell

        case .stackTrace:
            let cell = tableView.dequeueReusableCell(
                withIdentifier: CrashStackFrameCell.identifier,
                for: indexPath
            ) as! CrashStackFrameCell
            let frame = parsedFrame(data.title, row: indexPath.row)
            cell.configure(
                frameNumber: frame.number,
                totalFrames: frame.total,
                symbol: frame.symbol,
                detail: data.detail,
                accessibilityIdentifier: "DebugSwift.crash.frame.\(indexPath.row)"
            )
            return cell

        case nil:
            return UITableViewCell()
        }
    }

    func tableView(_: UITableView, heightForRowAt _: IndexPath) -> CGFloat {
        UITableView.automaticDimension
    }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        guard
            let feature = Features(rawValue: section),
            viewModel.numberOfItems(section: section) > 0,
            let header = tableView.dequeueReusableHeaderFooterView(
                withIdentifier: CrashDetailSectionHeaderView.identifier
            ) as? CrashDetailSectionHeaderView
        else {
            return nil
        }

        header.configure(title: feature.title, count: viewModel.numberOfItems(section: section))
        return header
    }

    func tableView(_: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        viewModel.numberOfItems(section: section) > 0 ? UITableView.automaticDimension : .leastNormalMagnitude
    }

    func tableView(_: UITableView, viewForFooterInSection _: Int) -> UIView? {
        .init()
    }

    func tableView(_: UITableView, heightForFooterInSection section: Int) -> CGFloat {
        viewModel.numberOfItems(section: section) > 0 ? 12 : .leastNormalMagnitude
    }

    func tableView(_: UITableView, didSelectRowAt indexPath: IndexPath) {
        guard Features(rawValue: indexPath.section) == .context else { return }

        guard viewModel.contexts.indices.contains(indexPath.row) else { return }
        let context = viewModel.contexts[indexPath.row]

        if context.title == "Snapshot", let image = viewModel.data.context.uiImage {
            let controller = SnapshotViewController(image: image)
            navigationController?.pushViewController(controller, animated: true)
        } else if context.title == "Prints / NSLog" {
            let controller = LogsViewController(
                text: viewModel.data.context.consoleOutput,
                title: context.title
            )
            navigationController?.pushViewController(controller, animated: true)
        } else if context.title == "Error Log" {
            let controller = LogsViewController(
                text: viewModel.data.context.errorOutput,
                title: context.title
            )
            navigationController?.pushViewController(controller, animated: true)
        }
    }

    private func detailDisplayData(at row: Int, info: UserInfo.Info) -> (title: String, value: String) {
        if row == 0 {
            return ("Crash type", viewModel.data.type.displayName)
        }

        if row == viewModel.details.count - 1, info.title == "Error" {
            return ("Exception", info.detail)
        }

        let title = info.title.trimmingCharacters(in: CharacterSet(charactersIn: ":"))
        return (title, info.detail)
    }

    private func contextAppearance(for title: String) -> (symbolName: String, symbolColor: UIColor) {
        switch title {
        case "Snapshot": return ("camera.fill", .systemIndigo)
        case "Prints / NSLog": return ("text.alignleft", .systemBlue)
        default: return ("exclamationmark.bubble.fill", .systemRed)
        }
    }

    private func parsedFrame(_ title: String, row: Int) -> (number: Int, total: Int, symbol: String) {
        guard
            title.hasPrefix("[CallStack:"),
            let closingBracket = title.firstIndex(of: "]")
        else {
            let count = viewModel.data.traces.count
            return (max(count - row, 1), max(count, 1), title)
        }

        let metadataStart = title.index(title.startIndex, offsetBy: "[CallStack:".count)
        let metadata = title[metadataStart..<closingBracket].split(separator: "/")
        let number = metadata.first.flatMap { Int($0) } ?? max(viewModel.data.traces.count - row, 1)
        let total = metadata.dropFirst().first.flatMap { Int($0) } ?? max(viewModel.data.traces.count, 1)
        let symbolStart = title.index(after: closingBracket)
        let symbol = title[symbolStart...].trimmingCharacters(in: .whitespacesAndNewlines)
        return (number, total, symbol.isEmpty ? title : symbol)
    }
}

extension CrashDetailViewController {
    @MainActor
    enum Features: Int, CaseIterable {
        case details
        case context
        case stackTrace

        var title: String {
            switch self {
            case .details:
                return "Details"
            case .context:
                return "Context"
            case .stackTrace:
                return "Stack Trace"
            }
        }
    }
}

private extension CrashType {
    var displayName: String {
        switch self {
        case .nsexception: return "NSException"
        case .signal: return "Signal"
        }
    }
}
