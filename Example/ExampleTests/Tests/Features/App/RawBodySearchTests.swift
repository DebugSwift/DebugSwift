//
//  RawBodySearchTests.swift
//  DebugSwift
//
//  Created by DebugSwift on 2026.
//

import XCTest
@testable import DebugSwift

final class RawBodySearchTests: XCTestCase {

    private let font = UIFont.monospacedSystemFont(ofSize: 12, weight: .regular)
    private func json(_ string: String) -> Data { Data(string.utf8) }

    // MARK: - Helper

    func testRanges_isCaseAndDiacriticInsensitive_andNonOverlapping() {
        let text = "Café cafe CAFE aaaa"
        XCTAssertEqual(RawBodySearch.ranges(of: "cafe", in: text).count, 3)
        XCTAssertEqual(RawBodySearch.ranges(of: "aa", in: text), [NSRange(location: 15, length: 2), NSRange(location: 17, length: 2)])
    }

    func testRanges_emptyQueryOrNoMatch_isEmpty() {
        XCTAssertTrue(RawBodySearch.ranges(of: "", in: "abc").isEmpty)
        XCTAssertTrue(RawBodySearch.ranges(of: "zzz", in: "abc").isEmpty)
    }

    func testStep_wrapsAroundBothWays() {
        XCTAssertEqual(RawBodySearch.step(from: nil, count: 3, forward: true), 0)
        XCTAssertEqual(RawBodySearch.step(from: nil, count: 3, forward: false), 2)
        XCTAssertEqual(RawBodySearch.step(from: 2, count: 3, forward: true), 0)
        XCTAssertEqual(RawBodySearch.step(from: 0, count: 3, forward: false), 2)
        XCTAssertEqual(RawBodySearch.step(from: 1, count: 3, forward: true), 2)
        XCTAssertNil(RawBodySearch.step(from: 0, count: 0, forward: true))
    }

    // MARK: - JSONFolding

    private let pretty = """
    {
      "a": {
        "b": [
          "needle"
        ]
      },
      "needle": 1
    }
    """

    func testFolding_matchesPerLine_andAncestors() {
        // Lines: 0 {, 1 "a": {, 2 "b": [, 3 "needle", 4 ], 5 }, 6 "needle": 1, 7 }
        let folding = JSONFolding(prettyJSON: pretty)

        XCTAssertEqual(folding.matches(of: "needle").map(\.line), [3, 6])
        XCTAssertEqual(folding.ancestors(of: 3), [0, 1, 2])
        XCTAssertEqual(folding.ancestors(of: 6), [0])
        XCTAssertEqual(folding.ancestors(of: 2), [0, 1]) // an opening line is visible when its parent is open
    }

    // MARK: - Document matches

    private func document(headers: [(String, String)] = [("Content-Type", "application/json")]) -> RawBodyDocument {
        RawBodyFormatter.document(
            data: json(#"{"name":"Needle","data":{"items":["needle"]}}"#),
            headers: headers,
            font: font
        )
    }

    func testDocument_matchesHeadersFirstThenBodyInOrder_andIgnoresSectionTitles() {
        // Given
        let document = document(headers: [("X-Needle", "needle"), ("Other", "x")])

        // When
        let matches = document.matches(for: "needle")

        // Then — 2 in headers, 2 in the body; "Headers (2)" / "Body" titles never match.
        XCTAssertEqual(matches.count, 4)
        guard case .header = matches[0].location, case .header = matches[1].location,
              case .body = matches[2].location, case .body = matches[3].location else {
            return XCTFail("unexpected order: \(matches)")
        }
        XCTAssertTrue(document.matches(for: "headers").isEmpty)
        XCTAssertTrue(document.matches(for: "body").isEmpty)
    }

    func testDocument_emptyQuery_noMatches() {
        XCTAssertTrue(document().matches(for: "").isEmpty)
    }

    func testDocument_plainBodyAndNoData() {
        let plain = RawBodyFormatter.document(data: json("hello World"), headers: [], font: font)
        XCTAssertEqual(plain.matches(for: "world").count, 1)

        let empty = RawBodyFormatter.document(data: nil, headers: [], font: font)
        XCTAssertTrue(empty.matches(for: "data").isEmpty) // the "No data" placeholder is not content
    }

    // MARK: - Highlighting

    private func background(_ attributed: NSAttributedString, at index: Int) -> UIColor? {
        attributed.attribute(.backgroundColor, at: index, effectiveRange: nil) as? UIColor
    }

    func testAttributed_highlightsEveryVisibleMatch_andTheCurrentOneDifferently() {
        // Given
        let document = document()
        let matches = document.matches(for: "needle") // header none; body: "Needle", "needle"
        XCTAssertEqual(matches.count, 2)

        // When
        let attributed = document.attributed(collapsed: [], matches: matches, current: 1)
        let ns = attributed.string as NSString
        let first = ns.range(of: "Needle")
        let second = ns.range(of: "needle")

        // Then
        XCTAssertEqual(attributed.attribute(RawBodyDocument.matchKey, at: first.location, effectiveRange: nil) as? Int, 0)
        XCTAssertEqual(attributed.attribute(RawBodyDocument.matchKey, at: second.location, effectiveRange: nil) as? Int, 1)
        XCTAssertNotNil(background(attributed, at: first.location))
        XCTAssertNotEqual(background(attributed, at: first.location), background(attributed, at: second.location))
        // Text that is not a match is untouched.
        XCTAssertNil(background(attributed, at: ns.range(of: "data").location))
        XCTAssertEqual(attributed.string, document.attributed(collapsed: []).string)
    }

    func testAttributed_matchInsideCollapsedBlock_isNotRendered_untilRevealed() {
        // Given — collapse everything but the root; "needle" is inside "items".
        let document = document()
        let matches = document.matches(for: "needle")
        let collapsed = document.collapsedAllExceptRoot

        // Then — hidden
        let hidden = document.attributed(collapsed: collapsed, matches: matches, current: 0)
        XCTAssertFalse(hidden.string.contains("\"items\""))

        // When revealing the second match (inside data → items)
        let revealed = document.collapsed(revealing: matches[1], from: collapsed)
        let shown = document.attributed(collapsed: revealed, matches: matches, current: 1)

        // Then
        XCTAssertTrue(shown.string.contains("\"items\""))
        XCTAssertTrue(shown.string.contains("\"needle\""))
        var foundIndexes: [Int] = []
        shown.enumerateAttribute(RawBodyDocument.matchKey, in: NSRange(location: 0, length: shown.length)) { value, _, _ in
            if let value = value as? Int { foundIndexes.append(value) }
        }
        XCTAssertTrue(foundIndexes.contains(1))
    }

    func testRevealing_headerMatchLeavesFoldsAlone() {
        let document = document(headers: [("Needle", "x")])
        let matches = document.matches(for: "needle")
        XCTAssertEqual(document.collapsed(revealing: matches[0], from: [1, 2]), [1, 2])
    }
}

// MARK: - Lazy rendering

final class RawBodyLazyRenderingTests: XCTestCase {
    private let font = UIFont.monospacedSystemFont(ofSize: 12, weight: .regular)

    private func document(items: Int) -> RawBodyDocument {
        let body = "{\"items\":[" + (0..<items).map { #"{"id":\#($0),"name":"n\#($0)"}"# }.joined(separator: ",") + "]}"
        return RawBodyFormatter.document(data: Data(body.utf8), headers: [], font: font)
    }

    func testRowLimit_rendersOnlyThatManyBodyRows() {
        let document = document(items: 1000)
        let limited = document.attributed(collapsed: [], rowRange: 0..<50).string
        let full = document.attributed(collapsed: []).string

        XCTAssertGreaterThan(document.rowCount(collapsed: []), 3000)
        XCTAssertEqual(limited.components(separatedBy: "\n").count, 50 + 1) // "Body" title + rows, no trailing newline
        XCTAssertTrue(full.hasPrefix(limited))
        XCTAssertFalse(limited.contains("\"n999\""))
        XCTAssertTrue(full.contains("\"n999\""))
    }

    func testRowRange_withoutTheFirstRow_leavesOutHeadersAndTitle() {
        let document = RawBodyFormatter.document(
            data: Data(#"{"a":1,"b":2,"c":3}"#.utf8), headers: [("X-A", "1")], font: font
        )
        let window = document.attributed(collapsed: [], rowRange: 2..<4).string
        XCTAssertFalse(window.contains("Headers"))
        XCTAssertFalse(window.contains("Body"))
        XCTAssertEqual(window, "  \"b\": 2,\n  \"c\": 3")
    }

    func testHeadersCollapsed_showsOnlyTheTitle_andKeepsBody() {
        let document = RawBodyFormatter.document(
            data: Data(#"{"a":1}"#.utf8), headers: [("X-A", "1"), ("X-B", "2")], font: font
        )
        let collapsed = document.attributed(collapsed: [], headersCollapsed: true)
        XCTAssertTrue(collapsed.string.hasPrefix("Headers (2) ▸\n"))
        XCTAssertFalse(collapsed.string.contains("X-A"))
        XCTAssertTrue(collapsed.string.contains("\"a\""))
        XCTAssertEqual(collapsed.attribute(JSONFolding.foldKey, at: 0, effectiveRange: nil) as? Int, RawBodyFormatter.headersFoldKey)

        let expanded = document.attributed(collapsed: [])
        XCTAssertTrue(expanded.string.hasPrefix("Headers (2) ▾\n"))
        XCTAssertTrue(expanded.string.contains("X-A"))
    }

    func testRowOfMatch_pointsPastTheLimit_forLateMatches() {
        let document = document(items: 1000)
        let match = document.matches(for: "n900").first!
        let row = document.row(of: match, collapsed: [])
        XCTAssertNotNil(row)
        XCTAssertGreaterThan(row!, 400)
    }

    func testPlainText_isStillTheWholeResponse() {
        XCTAssertTrue(document(items: 1000).plainText.contains("\"n999\""))
    }
}
