//
//  RawBodyFormatter.swift
//  DebugSwift
//
//  Created by DebugSwift on 2026.
//

import UIKit

/// Builds the content of the raw request/response screen: a headers section
/// and a body section, with the JSON body pretty-printed and syntax-coloured
/// using the same palette as the Event Timeline detail screen.
enum RawBodyFormatter {

    /// Bodies larger than this are pretty-printed but not token-coloured.
    static let defaultHighlightLimit = 1_000_000

    // MARK: - Public

    /// Plain text of the whole screen (what "Copy Raw" copies).
    static func plainText(data: Data?, headers: [(String, String)]) -> String {
        attributedContent(
            data: data,
            headers: headers,
            font: .monospacedSystemFont(ofSize: 12, weight: .regular),
            highlightLimit: 0
        ).string
    }

    static func attributedContent(
        data: Data?,
        headers: [(String, String)],
        font: UIFont,
        highlightLimit: Int = defaultHighlightLimit
    ) -> NSAttributedString {
        let result = headerSection(headers: headers, font: font)
        result.append(NSAttributedString(string: "Body\n", attributes: titleAttributes(font: font)))

        guard let data, !data.isEmpty else {
            result.append(NSAttributedString(string: "No data", attributes: plainAttributes(font: font)))
            return result
        }

        if let pretty = prettyJSON(from: data) {
            if data.count <= highlightLimit {
                result.append(JSONHighlighter.attributedString(from: pretty, font: font))
            } else {
                result.append(NSAttributedString(string: pretty, attributes: plainAttributes(font: font)))
            }
        } else {
            result.append(NSAttributedString(string: bodyText(data), attributes: plainAttributes(font: font)))
        }
        return result
    }

    /// The raw screen's content with a collapsible JSON body.
    static func document(
        data: Data?,
        headers: [(String, String)],
        font: UIFont,
        highlightLimit: Int = defaultHighlightLimit
    ) -> RawBodyDocument {
        RawBodyDocument(data: data, headers: headers, font: font, highlightLimit: highlightLimit)
    }

    // MARK: - Sections

    fileprivate static func headerSection(headers: [(String, String)], font: UIFont) -> NSMutableAttributedString {
        let result = NSMutableAttributedString()
        guard !headers.isEmpty else { return result }
        let plain = plainAttributes(font: font)

        result.append(headerTitle(count: headers.count, collapsed: false, font: font))
        for (key, value) in headers.sorted(by: { $0.0.lowercased() < $1.0.lowercased() }) {
            result.append(NSAttributedString(
                string: key,
                attributes: [.font: font, .foregroundColor: JSONHighlighter.color(for: .key)]
            ))
            result.append(NSAttributedString(
                string: ": ",
                attributes: [.font: font, .foregroundColor: JSONHighlighter.color(for: .punctuation)]
            ))
            result.append(NSAttributedString(string: "\(value)\n", attributes: plain))
        }
        result.append(NSAttributedString(string: "\n", attributes: plain))
        return result
    }

    /// Tapping this line folds the headers (`JSONFolding.foldKey` == `headersFoldKey`).
    static let headersFoldKey = -1

    fileprivate static func headerTitle(count: Int, collapsed: Bool, font: UIFont) -> NSAttributedString {
        var attributes = titleAttributes(font: font)
        attributes[JSONFolding.foldKey] = headersFoldKey
        let title = NSMutableAttributedString(string: "Headers (\(count))", attributes: attributes)
        attributes[JSONFolding.markerKey] = true // left out of copied text
        title.append(NSAttributedString(string: collapsed ? " ▸" : " ▾", attributes: attributes))
        title.append(NSAttributedString(string: "\n", attributes: titleAttributes(font: font)))
        return title
    }

    fileprivate static func titleAttributes(font: UIFont) -> [NSAttributedString.Key: Any] {
        [
            .font: UIFont.monospacedSystemFont(ofSize: font.pointSize + 1, weight: .bold),
            .foregroundColor: UIColor.systemGray
        ]
    }

    fileprivate static func plainAttributes(font: UIFont) -> [NSAttributedString.Key: Any] {
        [.font: font, .foregroundColor: UIColor.white]
    }

    fileprivate static func bodyText(_ data: Data) -> String {
        String(data: data, encoding: .utf8) ?? String(decoding: data, as: UTF8.self)
    }

    /// Re-indents a JSON object/array with two-space indentation (`"key": value`).
    /// The original text is re-laid-out, not re-serialised, so key order,
    /// number literals and string escapes are exactly as received.
    /// Returns `nil` when `data` is not a JSON object or array.
    static func prettyJSON(from data: Data) -> String? {
        guard !data.isEmpty,
              (try? JSONSerialization.jsonObject(with: data, options: [])) != nil,
              let text = String(data: data, encoding: .utf8) else { return nil }
        return reindent(text)
    }

    // MARK: - Re-indenting

    private static func reindent(_ text: String) -> String {
        let chars = Array(text)
        var output = ""
        output.reserveCapacity(chars.count + chars.count / 4)
        var indent = 0
        var inString = false
        var escaped = false
        var index = 0

        func newline() { output += "\n" + String(repeating: "  ", count: indent) }

        while index < chars.count {
            let char = chars[index]
            if inString {
                output.append(char)
                if escaped { escaped = false } else if char == "\\" { escaped = true } else if char == "\"" { inString = false }
                index += 1
                continue
            }
            switch char {
            case "\"":
                inString = true
                output.append(char)
            case "{", "[":
                var next = index + 1
                while next < chars.count, chars[next].isWhitespace { next += 1 }
                let closer: Character = char == "{" ? "}" : "]"
                if next < chars.count, chars[next] == closer {
                    output.append(char)
                    output.append(closer)
                    index = next
                } else {
                    indent += 1
                    output.append(char)
                    newline()
                }
            case "}", "]":
                indent = max(indent - 1, 0)
                newline()
                output.append(char)
            case ",":
                output.append(char)
                newline()
            case ":":
                output += ": "
            default:
                if !char.isWhitespace { output.append(char) }
            }
            index += 1
        }
        return output
    }
}

// MARK: - RawBodyDocument

/// Headers plus a body whose JSON can be collapsed. Immutable, so it can be
/// built off the main thread and handed to it.
final class RawBodyDocument: @unchecked Sendable {

    static let matchKey = RawBodySearch.matchKey

    private let font: UIFont
    private let headerText: NSAttributedString
    private let headerCollapsedText: NSAttributedString
    /// Length of the "Headers (n)" title, which is not searchable.
    private let headerTitleLength: Int
    private let folding: JSONFolding?
    private let highlight: Bool
    private let fallbackBody: NSAttributedString
    private let hasPlainBody: Bool

    private let data: Data?
    private let headers: [(String, String)]

    /// Plain, fully expanded text (what "Copy Raw" copies). Built on demand:
    /// it re-formats the whole body, which is wasted work until someone copies.
    var plainText: String { RawBodyFormatter.plainText(data: data, headers: headers) }

    /// Opening-line indexes of every object/array in the body.
    var foldableLines: [Int] { folding?.foldableLines ?? [] }

    /// Everything except the outermost value, to see only the top level.
    var collapsedAllExceptRoot: Set<Int> { folding?.allExceptRoot ?? [] }

    init(data: Data?, headers: [(String, String)], font: UIFont, highlightLimit: Int) {
        self.font = font
        headerText = RawBodyFormatter.headerSection(headers: headers, font: font)
        headerTitleLength = headers.isEmpty ? 0 : RawBodyFormatter.headerTitle(count: headers.count, collapsed: false, font: font).length
        headerCollapsedText = headers.isEmpty ? NSAttributedString() : {
            let text = NSMutableAttributedString(attributedString: RawBodyFormatter.headerTitle(count: headers.count, collapsed: true, font: font))
            text.append(NSAttributedString(string: "\n", attributes: RawBodyFormatter.plainAttributes(font: font)))
            return text
        }()
        self.data = data
        self.headers = headers

        if let data, !data.isEmpty, let pretty = RawBodyFormatter.prettyJSON(from: data) {
            folding = JSONFolding(prettyJSON: pretty)
            highlight = data.count <= highlightLimit
            fallbackBody = NSAttributedString()
            hasPlainBody = false
        } else {
            folding = nil
            highlight = false
            hasPlainBody = !(data?.isEmpty ?? true)
            let text = hasPlainBody ? RawBodyFormatter.bodyText(data ?? Data()) : "No data"
            fallbackBody = NSAttributedString(string: text, attributes: RawBodyFormatter.plainAttributes(font: font))
        }
    }

    // MARK: - Search

    /// Every match of `query` in the whole response (folded or not): headers
    /// first, then the body in order.
    func matches(for query: String) -> [SearchMatch] {
        guard !query.isEmpty else { return [] }
        var result: [SearchMatch] = []

        for range in RawBodySearch.ranges(of: query, in: headerText.string) where range.location >= headerTitleLength {
            result.append(SearchMatch(location: .header(range)))
        }
        if let folding {
            for match in folding.matches(of: query) {
                result.append(SearchMatch(location: .body(line: match.line, range: match.range)))
            }
        } else if hasPlainBody {
            for range in RawBodySearch.ranges(of: query, in: fallbackBody.string) {
                result.append(SearchMatch(location: .plain(range)))
            }
        }
        return result
    }

    /// `collapsed` without the regions that would hide `match`.
    func collapsed(revealing match: SearchMatch, from collapsed: Set<Int>) -> Set<Int> {
        guard case let .body(line, _) = match.location, let folding else { return collapsed }
        return collapsed.subtracting(folding.ancestors(of: line))
    }

    // MARK: - Rendering

    /// Whether searching this response is slow enough to do off the main thread.
    var isLarge: Bool { (folding?.characterCount ?? fallbackBody.length) > 100_000 }

    /// Number of body rows that can be rendered lazily (0 for a non-JSON body).
    func rowCount(collapsed: Set<Int>) -> Int {
        folding?.rowCount(collapsed: collapsed) ?? 0
    }

    /// Body row showing `match`, or `nil` when it is not in a JSON body.
    func row(of match: SearchMatch, collapsed: Set<Int>) -> Int? {
        guard case let .body(line, _) = match.location else { return nil }
        return folding?.rowIndex(ofSourceLine: line, collapsed: collapsed)
    }

    /// `rowRange` limits which body rows are built, so a huge response can be
    /// shown a window at a time. The headers belong to the window starting at row 0.
    func attributed(
        collapsed: Set<Int>,
        matches: [SearchMatch] = [],
        current: Int? = nil,
        rowRange: Range<Int> = 0..<Int.max,
        headersCollapsed: Bool = false
    ) -> NSAttributedString {
        var headerHighlights: [SearchHighlight] = []
        var bodyHighlights: [Int: [SearchHighlight]] = [:]
        var plainHighlights: [SearchHighlight] = []
        for (index, match) in matches.enumerated() {
            switch match.location {
            case let .header(range):
                headerHighlights.append(SearchHighlight(range: range, index: index, isCurrent: index == current))
            case let .body(line, range):
                bodyHighlights[line, default: []].append(SearchHighlight(range: range, index: index, isCurrent: index == current))
            case let .plain(range):
                plainHighlights.append(SearchHighlight(range: range, index: index, isCurrent: index == current))
            }
        }

        let result = NSMutableAttributedString()
        if rowRange.lowerBound == 0 || folding == nil {
            if headersCollapsed {
                result.append(headerCollapsedText)
            } else {
                result.append(headerText)
                headerHighlights.forEach { RawBodySearch.apply($0, to: result) }
            }
            result.append(NSAttributedString(string: "Body\n", attributes: RawBodyFormatter.titleAttributes(font: font)))
        }
        if let folding {
            result.append(folding.attributed(
                collapsed: collapsed, font: font, highlight: highlight,
                searchHighlights: bodyHighlights, rowRange: rowRange
            ))
        } else {
            let bodyStart = result.length
            result.append(fallbackBody)
            plainHighlights.forEach { RawBodySearch.apply($0, to: result, offset: bodyStart) }
        }
        return result
    }
}
