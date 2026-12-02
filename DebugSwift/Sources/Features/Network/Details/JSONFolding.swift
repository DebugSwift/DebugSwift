//
//  JSONFolding.swift
//  DebugSwift
//
//  Created by DebugSwift on 2026.
//

import UIKit

/// Collapsible view of pretty-printed JSON (as produced by
/// `RawBodyFormatter.prettyJSON`): every line that opens an object or array
/// gets a ▾/▸ marker right after the bracket, and a collapsed region shows a
/// one-line summary such as `{ ▸ … 3 keys }`.
struct JSONFolding {

    /// Attribute on the marker and the collapsed summary; the value is the
    /// source line index of the region's opening line.
    static let foldKey = NSAttributedString.Key("debugswift.jsonFold")

    /// Set on the marker characters so they can be left out of copied text.
    static let markerKey = NSAttributedString.Key("debugswift.jsonFoldMarker")

    private static let expandedMarker = " ▾"
    private static let collapsedMarker = " ▸"

    private let lines: [String]
    /// All lines joined by "\n", and where each line starts in it (UTF-16), so a
    /// search is one scan over the text instead of one per line.
    private let joined: NSString
    private let lineStarts: [Int]

    /// Length of the text, in UTF-16 units.
    var characterCount: Int { joined.length }

    /// Opening line index → closing line index.
    let regions: [Int: Int]

    /// Opening lines, in order.
    var foldableLines: [Int] { regions.keys.sorted() }

    /// Every region except the outermost one, to show only the top level.
    var allExceptRoot: Set<Int> { Set(regions.keys.filter { $0 != 0 }) }

    init(prettyJSON: String) {
        let lines = prettyJSON.components(separatedBy: "\n")
        self.lines = lines
        joined = lines.joined(separator: "\n") as NSString
        var starts: [Int] = []
        starts.reserveCapacity(lines.count)
        var offset = 0
        for line in lines {
            starts.append(offset)
            offset += line.utf16.count + 1
        }
        lineStarts = starts

        // A line ending in `{`/`[` opens a region (string values end in `"`);
        // a line starting with `}`/`]` closes the innermost open one.
        var regions: [Int: Int] = [:]
        var stack: [Int] = []
        for (index, line) in lines.enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if let first = trimmed.first, first == "}" || first == "]", let open = stack.popLast() {
                regions[open] = index
            } else if let last = trimmed.last, last == "{" || last == "[" {
                stack.append(index)
            }
        }
        self.regions = regions
    }

    // MARK: - Search

    /// Matches of `query` in every line of the JSON, folded or not.
    func matches(of query: String) -> [(line: Int, range: NSRange)] {
        guard !query.isEmpty, !lines.isEmpty else { return [] }
        var result: [(line: Int, range: NSRange)] = []
        var location = 0
        var line = 0
        while location < joined.length {
            let found = joined.range(
                of: query,
                options: [.caseInsensitive, .diacriticInsensitive],
                range: NSRange(location: location, length: joined.length - location)
            )
            guard found.location != NSNotFound, found.length > 0 else { break }
            location = found.location + found.length

            // Matches arrive in order, so the line index only moves forward.
            while line + 1 < lineStarts.count, lineStarts[line + 1] <= found.location { line += 1 }
            let lineEnd = lineStarts[line] + lines[line].utf16.count
            guard found.location + found.length <= lineEnd else { continue } // spans a line break
            result.append((line: line, range: NSRange(location: found.location - lineStarts[line], length: found.length)))
        }
        return result
    }

    /// Number of rows shown for this fold state.
    func rowCount(collapsed: Set<Int>) -> Int {
        rows(collapsed: collapsed).count
    }

    /// Position of the row that shows source `line` (the row holding it when it
    /// sits inside a collapsed region).
    func rowIndex(ofSourceLine line: Int, collapsed: Set<Int>) -> Int? {
        rows(collapsed: collapsed).lastIndex { $0.sourceLine <= line }
    }

    /// Opening lines of the regions that hide `line` when collapsed.
    func ancestors(of line: Int) -> [Int] {
        regions.filter { $0.key < line && line <= $0.value }.keys.sorted()
    }

    // MARK: - Rendering

    /// Plain text of the visible lines.
    func visibleText(collapsed: Set<Int>) -> String {
        rows(collapsed: collapsed).map { row in
            row.text + row.marker + (row.summary.map { $0.text + $0.closer } ?? "")
        }.joined(separator: "\n")
    }

    func attributed(
        collapsed: Set<Int>,
        font: UIFont,
        highlight: Bool,
        searchHighlights: [Int: [SearchHighlight]] = [:],
        rowRange: Range<Int> = 0..<Int.max
    ) -> NSAttributedString {
        let result = NSMutableAttributedString()
        let plain: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor.white]
        let punctuation: [NSAttributedString.Key: Any] = [
            .font: font, .foregroundColor: JSONHighlighter.color(for: .punctuation)
        ]
        let allRows = rows(collapsed: collapsed)
        let lower = min(rowRange.lowerBound, allRows.count)
        let rows = Array(allRows[lower..<min(rowRange.upperBound, allRows.count)])

        for (position, row) in rows.enumerated() {
            let textStart = result.length
            if highlight {
                result.append(JSONHighlighter.attributedString(from: row.text, font: font))
            } else {
                result.append(NSAttributedString(string: row.text, attributes: plain))
            }
            for match in searchHighlights[row.sourceLine] ?? [] {
                RawBodySearch.apply(match, to: result, offset: textStart)
            }

            if row.isFoldable {
                result.append(NSAttributedString(string: row.marker, attributes: [
                    .font: font,
                    .foregroundColor: UIColor.systemGray,
                    Self.foldKey: row.sourceLine,
                    Self.markerKey: true
                ]))
            }

            if let summary = row.summary {
                result.append(NSAttributedString(string: summary.text, attributes: [
                    .font: font,
                    .foregroundColor: UIColor.systemGray,
                    Self.foldKey: row.sourceLine
                ]))
                result.append(NSAttributedString(string: summary.closer, attributes: highlight ? punctuation : plain))
            }
            if position < rows.count - 1 {
                result.append(NSAttributedString(string: "\n", attributes: plain))
            }
        }
        return result
    }

    /// The text in `range`, without the ▾/▸ markers.
    static func text(in attributed: NSAttributedString, range: NSRange) -> String {
        var result = ""
        attributed.enumerateAttributes(in: range, options: []) { attributes, runRange, _ in
            guard attributes[markerKey] == nil else { return }
            result += attributed.attributedSubstring(from: runRange).string
        }
        return result
    }

    // MARK: - Rows

    private struct Row {
        let sourceLine: Int
        let marker: String
        let text: String
        let isFoldable: Bool
        /// Present when the region is collapsed.
        let summary: (text: String, closer: String)?
    }

    private func rows(collapsed: Set<Int>) -> [Row] {
        var rows: [Row] = []
        var index = 0
        while index < lines.count {
            let line = lines[index]
            guard let end = regions[index] else {
                rows.append(Row(sourceLine: index, marker: "", text: line, isFoldable: false, summary: nil))
                index += 1
                continue
            }
            if collapsed.contains(index) {
                rows.append(Row(
                    sourceLine: index,
                    marker: Self.collapsedMarker,
                    text: line,
                    isFoldable: true,
                    summary: summary(open: index, close: end)
                ))
                index = end + 1
            } else {
                rows.append(Row(sourceLine: index, marker: Self.expandedMarker, text: line, isFoldable: true, summary: nil))
                index += 1
            }
        }
        return rows
    }

    /// ` … 3 keys ` plus the closing bracket and anything after it (a comma).
    private func summary(open: Int, close: Int) -> (text: String, closer: String) {
        let openLine = lines[open].trimmingCharacters(in: .whitespaces)
        let isObject = openLine.hasSuffix("{")
        let childIndent = indent(of: lines[open]) + 1
        let count = ((open + 1)..<close).filter { line in
            indent(of: lines[line]) == childIndent && !isCloser(lines[line])
        }.count
        let noun = isObject ? (count == 1 ? "key" : "keys") : (count == 1 ? "item" : "items")
        let closeText = lines[close].trimmingCharacters(in: .whitespaces)
        return (" … \(count) \(noun) ", closeText)
    }

    private func indent(of line: String) -> Int {
        (line.prefix { $0 == " " }.count) / 2
    }

    private func isCloser(_ line: String) -> Bool {
        guard let first = line.trimmingCharacters(in: .whitespaces).first else { return false }
        return first == "}" || first == "]"
    }
}
