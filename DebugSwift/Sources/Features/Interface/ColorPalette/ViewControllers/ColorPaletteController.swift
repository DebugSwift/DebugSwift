//
//  ColorPaletteController.swift
//  DebugSwift
//

import UIKit

final class ColorPaletteController: BaseController {
    private enum Section: Int {
        case overview
        case findings
    }

    private struct PaletteColorEntry {
        let color: ColorInfo
        let groupName: String
    }

    private struct PaletteCategorySection {
        let category: ColorCategory
        let groups: [ColorGroup]
        let colors: [PaletteColorEntry]
    }

    private struct PaletteIssueSummary {
        let issue: PaletteIssue
        var occurrenceCount: Int
    }

    private struct PaletteIssuePresentation {
        let title: String
        let detail: String
        let symbolName: String
        let tintColor: UIColor
    }

    private let tableView: UITableView = {
        let tableView = UITableView(frame: .zero, style: .plain)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        return tableView
    }()

    private var palette: ColorPaletteSnapshot?
    private var issueSummaries: [PaletteIssueSummary] {
        guard let palette else { return [] }
        var summaries: [PaletteIssueSummary] = []
        var indexByMessage: [String: Int] = [:]
        for issue in palette.statistics.issues {
            if let index = indexByMessage[issue.message] {
                summaries[index].occurrenceCount += 1
            } else {
                indexByMessage[issue.message] = summaries.count
                summaries.append(PaletteIssueSummary(issue: issue, occurrenceCount: 1))
            }
        }
        return summaries
    }

    private var categorySections: [PaletteCategorySection] {
        guard let palette else { return [] }
        return ColorCategory.allCases.sorted { $0.sortOrder < $1.sortOrder }.compactMap { category in
            let groups = palette.groups.filter { $0.category == category }
            guard !groups.isEmpty else { return nil }
            let colors = groups.flatMap { group in
                group.colors.map { PaletteColorEntry(color: $0, groupName: group.name) }
            }
            .sorted { $0.color.usageCount > $1.color.usageCount }
            return PaletteCategorySection(category: category, groups: groups, colors: colors)
        }
    }

    private var findingsSectionIndex: Int? {
        issueSummaries.isEmpty ? nil : Section.findings.rawValue
    }

    private var categorySectionStartIndex: Int {
        issueSummaries.isEmpty ? Section.findings.rawValue : Section.findings.rawValue + 1
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Color Palette"
        view.backgroundColor = DebugSwiftTheme.Colors.canvas
        setupNavigationItems()
        setupTableView()
        extractAndReload()
    }

    private func setupNavigationItems() {
        let exportItem = UIBarButtonItem(
            image: UIImage(systemName: "square.and.arrow.up"),
            style: .plain,
            target: self,
            action: #selector(exportTapped)
        )
        exportItem.accessibilityLabel = "Export color palette"
        exportItem.accessibilityIdentifier = "DebugSwift.palette.export"

        let refreshItem = UIBarButtonItem(
            image: UIImage(systemName: "arrow.clockwise"),
            style: .plain,
            target: self,
            action: #selector(refreshTapped)
        )
        refreshItem.accessibilityLabel = "Refresh color palette"
        refreshItem.accessibilityIdentifier = "DebugSwift.palette.refresh"
        navigationItem.rightBarButtonItems = [exportItem, refreshItem]
    }

    private func setupTableView() {
        DebugSwiftTheme.apply(to: tableView)
        tableView.separatorStyle = .none
        tableView.estimatedRowHeight = 80
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedSectionHeaderHeight = 48
        tableView.sectionFooterHeight = .leastNormalMagnitude
        if #available(iOS 15.0, *) {
            tableView.sectionHeaderTopPadding = DebugSwiftTheme.Spacing.small
        }

        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(PaletteOverviewCell.self, forCellReuseIdentifier: PaletteOverviewCell.identifier)
        tableView.register(PaletteIssueCell.self, forCellReuseIdentifier: PaletteIssueCell.identifier)
        tableView.register(ColorSwatchCell.self, forCellReuseIdentifier: ColorSwatchCell.identifier)
        tableView.register(PaletteHeaderView.self, forHeaderFooterViewReuseIdentifier: PaletteHeaderView.identifier)

        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    private func extractAndReload() {
        palette = ColorPaletteExtractor.shared.extract()
        tableView.reloadData()
    }

    @objc private func refreshTapped() {
        extractAndReload()
    }

    @objc private func exportTapped() {
        guard let palette else { return }
        let alert = UIAlertController(
            title: "Export Palette",
            message: "Choose a format",
            preferredStyle: .actionSheet
        )
        for format in ColorPaletteExportFormat.allCases {
            alert.addAction(UIAlertAction(title: format.displayName, style: .default) { [weak self] _ in
                self?.share(palette: palette, format: format)
            })
        }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        if let popover = alert.popoverPresentationController {
            popover.barButtonItem = navigationItem.rightBarButtonItems?.first
        }
        present(alert, animated: true)
    }

    private func share(palette: ColorPaletteSnapshot, format: ColorPaletteExportFormat) {
        let content = palette.export(as: format)
        let filename = "palette.\(format.fileExtension)"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        try? content.data(using: .utf8)?.write(to: url)

        let activity = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        if let popover = activity.popoverPresentationController {
            popover.barButtonItem = navigationItem.rightBarButtonItems?.first
        }
        present(activity, animated: true)
    }

    private func issuePresentation(for issue: PaletteIssue) -> PaletteIssuePresentation {
        switch issue.kind {
        case let .similarColors(count, sample):
            return PaletteIssuePresentation(
                title: "Similar colors",
                detail: "\(count) shades cluster near \(sample). Consider sharing a color token.",
                symbolName: "circle.lefthalf.filled",
                tintColor: DebugSwiftTheme.Colors.warning
            )
        case let .lowContrast(foreground, background, ratio):
            return PaletteIssuePresentation(
                title: "Low contrast",
                detail: "\(foreground) on \(background) · \(String(format: "%.1f:1", Double(ratio)))",
                symbolName: "exclamationmark.triangle.fill",
                tintColor: DebugSwiftTheme.Colors.danger
            )
        case let .notInBrandPalette(hex):
            return PaletteIssuePresentation(
                title: "Brand color drift",
                detail: "\(hex) is close to a brand color but is not an exact match.",
                symbolName: "tag.fill",
                tintColor: DebugSwiftTheme.Colors.warning
            )
        case let .colorBlindUnfriendly(hex):
            return PaletteIssuePresentation(
                title: "Color vision concern",
                detail: "\(hex) may be difficult to distinguish for some users.",
                symbolName: "eye.slash.fill",
                tintColor: DebugSwiftTheme.Colors.warning
            )
        }
    }

    private func categorySectionIndex(for section: Int) -> Int? {
        let index = section - categorySectionStartIndex
        return categorySections.indices.contains(index) ? index : nil
    }

    private func colorCountText(_ count: Int) -> String {
        "\(count) color\(count == 1 ? "" : "s")"
    }

    private func groupCountText(_ count: Int) -> String {
        "\(count) group\(count == 1 ? "" : "s")"
    }
}

extension ColorPaletteController: UITableViewDataSource, UITableViewDelegate {
    func numberOfSections(in tableView: UITableView) -> Int {
        guard palette != nil else { return 0 }
        return 1 + (issueSummaries.isEmpty ? 0 : 1) + categorySections.count
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        guard palette != nil else { return 0 }
        if section == Section.overview.rawValue { return 1 }
        if let findingsSectionIndex, section == findingsSectionIndex { return issueSummaries.count }
        guard let categoryIndex = categorySectionIndex(for: section) else { return 0 }
        return categorySections[categoryIndex].colors.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let palette else { return UITableViewCell() }

        if indexPath.section == Section.overview.rawValue {
            let cell = tableView.dequeueReusableCell(
                withIdentifier: PaletteOverviewCell.identifier,
                for: indexPath
            ) as! PaletteOverviewCell
            cell.configure(with: palette)
            return cell
        }

        if let findingsSectionIndex, indexPath.section == findingsSectionIndex {
            guard issueSummaries.indices.contains(indexPath.row) else { return UITableViewCell() }
            let summary = issueSummaries[indexPath.row]
            let presentation = issuePresentation(for: summary.issue)
            let cell = tableView.dequeueReusableCell(
                withIdentifier: PaletteIssueCell.identifier,
                for: indexPath
            ) as! PaletteIssueCell
            cell.configure(
                title: presentation.title,
                detail: presentation.detail,
                symbolName: presentation.symbolName,
                tintColor: presentation.tintColor,
                occurrenceCount: summary.occurrenceCount
            )
            return cell
        }

        guard let categoryIndex = categorySectionIndex(for: indexPath.section),
              categorySections[categoryIndex].colors.indices.contains(indexPath.row)
        else {
            return UITableViewCell()
        }
        let entry = categorySections[categoryIndex].colors[indexPath.row]
        let cell = tableView.dequeueReusableCell(
            withIdentifier: ColorSwatchCell.identifier,
            for: indexPath
        ) as! ColorSwatchCell
        cell.configure(with: entry.color, groupName: entry.groupName)
        return cell
    }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        guard section != Section.overview.rawValue,
              let header = tableView.dequeueReusableHeaderFooterView(
                withIdentifier: PaletteHeaderView.identifier
              ) as? PaletteHeaderView
        else {
            return nil
        }

        if let findingsSectionIndex, section == findingsSectionIndex {
            let findingCount = issueSummaries.reduce(0) { $0 + $1.occurrenceCount }
            header.configure(
                title: "Issues to review",
                detail: "\(findingCount) finding\(findingCount == 1 ? "" : "s")"
            )
            return header
        }

        guard let categoryIndex = categorySectionIndex(for: section) else { return nil }
        let category = categorySections[categoryIndex]
        header.configure(
            title: category.category.displayName,
            detail: "\(colorCountText(category.colors.count)) · \(groupCountText(category.groups.count))"
        )
        return header
    }

    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        section == Section.overview.rawValue ? .leastNormalMagnitude : UITableView.automaticDimension
    }

    func tableView(_ tableView: UITableView, heightForFooterInSection section: Int) -> CGFloat {
        .leastNormalMagnitude
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: false)
        guard indexPath.section >= categorySectionStartIndex,
              let palette,
              let categoryIndex = categorySectionIndex(for: indexPath.section),
              categorySections[categoryIndex].colors.indices.contains(indexPath.row)
        else {
            return
        }
        let entry = categorySections[categoryIndex].colors[indexPath.row]
        let detail = ColorDetailController(color: entry.color, palette: palette)
        navigationController?.pushViewController(detail, animated: true)
    }
}
