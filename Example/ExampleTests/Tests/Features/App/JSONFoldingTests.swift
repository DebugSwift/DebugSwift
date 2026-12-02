//
//  JSONFoldingTests.swift
//  DebugSwift
//
//  Created by DebugSwift on 2026.
//

import XCTest
@testable import DebugSwift

final class JSONFoldingTests: XCTestCase {

    // Line numbers:
    //  0 {
    //  1   "status": "success",
    //  2   "data": {
    //  3     "items": [
    //  4       {
    //  5         "id": 1
    //  6       },
    //  7       {
    //  8         "id": 2
    //  9       }
    // 10     ],
    // 11     "empty": {}
    // 12   }
    // 13 }
    private let pretty = """
    {
      "status": "success",
      "data": {
        "items": [
          {
            "id": 1
          },
          {
            "id": 2
          }
        ],
        "empty": {}
      }
    }
    """

    private let font = UIFont.monospacedSystemFont(ofSize: 12, weight: .regular)

    private func model() -> JSONFolding { JSONFolding(prettyJSON: pretty) }

    private func lines(_ text: String) -> [String] { text.components(separatedBy: "\n") }

    // MARK: - Regions

    func testRegions_matchOpeningAndClosingLines() {
        XCTAssertEqual(model().regions, [0: 13, 2: 12, 3: 10, 4: 6, 7: 9] as [Int: Int])
        XCTAssertEqual(model().foldableLines, [0, 2, 3, 4, 7] as [Int])
    }

    func testRegions_ignoreBracketsInsideStringsAndEmptyContainers() {
        // Given
        let json = "{\n  \"a\": \"x {\",\n  \"b\": [],\n  \"c\": {}\n}"

        // Then — only the root is foldable.
        XCTAssertEqual(JSONFolding(prettyJSON: json).foldableLines, [0])
    }

    // MARK: - Visible text

    func testExpanded_showsEveryLineWithFoldMarkerAfterTheBracket() {
        // When
        let visible = lines(model().visibleText(collapsed: []))

        // Then
        XCTAssertEqual(visible.count, 14)
        XCTAssertEqual(visible[0], "{ ▾")
        XCTAssertEqual(visible[1], "  \"status\": \"success\",")
        XCTAssertEqual(visible[3], "    \"items\": [ ▾")
        XCTAssertEqual(visible[11], "    \"empty\": {}")
    }

    func testCollapsedObject_showsSummaryWithKeyCountAndHidesChildren() {
        // When
        let text = model().visibleText(collapsed: [2])

        // Then
        XCTAssertTrue(text.contains("  \"data\": { ▸ … 2 keys }"))
        XCTAssertFalse(text.contains("\"items\""))
        XCTAssertTrue(text.contains("\"status\""))
        XCTAssertEqual(lines(text).count, 4) // {, status, data summary, }
    }

    func testCollapsedArray_keepsTrailingCommaAndCountsItems() {
        // When
        let text = model().visibleText(collapsed: [3])

        // Then
        XCTAssertTrue(text.contains("\"items\": [ ▸ … 2 items ],"))
        XCTAssertFalse(text.contains("\"id\""))
        XCTAssertTrue(text.contains("\"empty\""))
    }

    func testSingularCounts() {
        // Given
        let json = "{\n  \"a\": [\n    1\n  ],\n  \"b\": {\n    \"k\": 1\n  }\n}"
        let model = JSONFolding(prettyJSON: json)

        // When
        let text = model.visibleText(collapsed: [1, 4])

        // Then
        XCTAssertTrue(text.contains("[ ▸ … 1 item ]"))
        XCTAssertTrue(text.contains("{ ▸ … 1 key }"))
    }

    func testCollapsedParent_hidesAlreadyCollapsedChildren() {
        // When
        let text = model().visibleText(collapsed: [2, 3])

        // Then
        XCTAssertEqual(lines(text).count, 4)
        XCTAssertFalse(text.contains("items"))
    }

    func testCollapseAllExceptRoot_showsOnlyTopLevelEntries() {
        // Given
        let model = model()

        // When
        let text = model.visibleText(collapsed: model.allExceptRoot)

        // Then
        XCTAssertEqual(model.allExceptRoot, Set([2, 3, 4, 7]))
        XCTAssertEqual(lines(text).count, 4)
        XCTAssertTrue(text.contains("\"data\": { ▸ … 2 keys }"))
    }

    // MARK: - Attributed

    func testAttributed_marksFoldableLinesWithLineIndexAndColoursTokens() {
        // When
        let attributed = model().attributed(collapsed: [2], font: font, highlight: true)
        let ns = attributed.string as NSString

        // Then — marker + collapsed summary both carry the fold line index.
        let markerRange = ns.range(of: "▸")
        XCTAssertEqual(attributed.attribute(JSONFolding.foldKey, at: markerRange.location, effectiveRange: nil) as? Int, 2)
        let summaryRange = ns.range(of: "… 2 keys")
        XCTAssertEqual(attributed.attribute(JSONFolding.foldKey, at: summaryRange.location, effectiveRange: nil) as? Int, 2)

        // Scalar lines carry no fold attribute but are colour-highlighted.
        let statusRange = ns.range(of: "\"status\"")
        XCTAssertNil(attributed.attribute(JSONFolding.foldKey, at: statusRange.location, effectiveRange: nil))
        XCTAssertEqual(
            attributed.attribute(.foregroundColor, at: statusRange.location, effectiveRange: nil) as? UIColor,
            JSONHighlighter.color(for: .key)
        )
    }

    func testAttributed_withoutHighlight_usesOnePlainColourForText() {
        // When
        let attributed = model().attributed(collapsed: [], font: font, highlight: false)
        let ns = attributed.string as NSString
        let key = attributed.attribute(.foregroundColor, at: ns.range(of: "\"status\"").location, effectiveRange: nil) as? UIColor
        let number = attributed.attribute(.foregroundColor, at: ns.range(of: "1").location, effectiveRange: nil) as? UIColor

        // Then
        XCTAssertEqual(key, number)
    }

    func testAttributed_stringEqualsVisibleText() {
        let model = model()
        XCTAssertEqual(
            model.attributed(collapsed: [3, 7], font: font, highlight: true).string,
            model.visibleText(collapsed: [3, 7])
        )
    }

    // MARK: - Selection

    func testSelectedText_dropsFoldMarkersButKeepsEverythingElse() {
        // Given
        let model = model()
        let attributed = model.attributed(collapsed: [], font: font, highlight: true)
        let all = NSRange(location: 0, length: attributed.length)

        // When
        let copied = JSONFolding.text(in: attributed, range: all)

        // Then
        XCTAssertFalse(copied.contains("▾"))
        XCTAssertEqual(copied, model.visibleText(collapsed: []).replacingOccurrences(of: " ▾", with: ""))
        XCTAssertEqual(copied, pretty)
    }

    func testSelectedText_partialSelectionOfOneValue() {
        // Given
        let attributed = model().attributed(collapsed: [], font: font, highlight: true)
        let range = (attributed.string as NSString).range(of: "\"success\"")

        // Then
        XCTAssertEqual(JSONFolding.text(in: attributed, range: range), "\"success\"")
    }
}
