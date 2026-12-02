//
//  RawBodyFormatterTests.swift
//  DebugSwift
//
//  Created by DebugSwift on 2026.
//

import XCTest
@testable import DebugSwift

final class RawBodyFormatterTests: XCTestCase {

    private let font = UIFont.monospacedSystemFont(ofSize: 12, weight: .regular)

    private func json(_ string: String) -> Data { Data(string.utf8) }

    private func color(in attributed: NSAttributedString, of needle: String) -> UIColor? {
        let range = (attributed.string as NSString).range(of: needle)
        guard range.location != NSNotFound else { return nil }
        return attributed.attribute(.foregroundColor, at: range.location, effectiveRange: nil) as? UIColor
    }

    // MARK: - prettyJSON

    func testPrettyJSON_usesCompactColonStyleAndKeepsUnicodeAndSlashes() throws {
        // Given
        let data = json(#"{"title":"৭০ জিবি","url":"a/b","n":1}"#)

        // When
        let pretty = try XCTUnwrap(RawBodyFormatter.prettyJSON(from: data))

        // Then
        XCTAssertTrue(pretty.contains("\n  \"n\": 1"))
        XCTAssertFalse(pretty.contains(#"" : ""#))
        XCTAssertTrue(pretty.contains("৭০ জিবি"))
        XCTAssertTrue(pretty.contains("a/b"))
        XCTAssertFalse(pretty.contains("\\/"))
    }

    func testPrettyJSON_preservesNumberLiteralsAndStringsExactly() throws {
        // Given
        let data = json(#"{"price":9.99,"whole":1.0,"big":12345678901234567890,"exp":1e-7,"s":"a, {b}: [c] \" \u00e9"}"#)

        // When
        let pretty = try XCTUnwrap(RawBodyFormatter.prettyJSON(from: data))

        // Then
        XCTAssertTrue(pretty.contains("\"price\": 9.99,"))
        XCTAssertTrue(pretty.contains("\"whole\": 1.0,"))
        XCTAssertTrue(pretty.contains("\"big\": 12345678901234567890,"))
        XCTAssertTrue(pretty.contains("\"exp\": 1e-7,"))
        XCTAssertTrue(pretty.contains(#""s": "a, {b}: [c] \" \u00e9""#))
    }

    func testPrettyJSON_keepsEmptyContainersCompactAndIndentsNesting() throws {
        // When
        let pretty = try XCTUnwrap(RawBodyFormatter.prettyJSON(from: json(#"{"a":{},"b":[],"c":[1,[2]]}"#)))

        // Then
        XCTAssertEqual(pretty, """
        {
          "a": {},
          "b": [],
          "c": [
            1,
            [
              2
            ]
          ]
        }
        """)
    }

    func testPrettyJSON_invalidJSON_returnsNil() {
        XCTAssertNil(RawBodyFormatter.prettyJSON(from: json("not json {")))
        XCTAssertNil(RawBodyFormatter.prettyJSON(from: Data()))
    }

    // MARK: - plainText

    func testPlainText_hasSectionTitlesWithoutLongRules_andSortsHeaders() {
        // When
        let text = RawBodyFormatter.plainText(
            data: json(#"{"a":1}"#),
            headers: [("Vary", "x"), ("Content-Type", "application/json"), ("accept", "*/*")]
        )

        // Then
        XCTAssertTrue(text.contains("Headers (3)"))
        XCTAssertTrue(text.contains("Body"))
        XCTAssertFalse(text.contains("────"))
        let accept = text.range(of: "accept: ")!.lowerBound
        let contentType = text.range(of: "Content-Type: ")!.lowerBound
        let vary = text.range(of: "Vary: ")!.lowerBound
        XCTAssertLessThan(accept, contentType)
        XCTAssertLessThan(contentType, vary)
    }

    func testPlainText_withoutHeaders_omitsHeadersSection() {
        let text = RawBodyFormatter.plainText(data: json(#"{"a":1}"#), headers: [])
        XCTAssertFalse(text.contains("Headers"))
        XCTAssertTrue(text.contains("Body"))
    }

    func testPlainText_emptyBody_saysNoData() {
        XCTAssertTrue(RawBodyFormatter.plainText(data: nil, headers: []).contains("No data"))
        XCTAssertTrue(RawBodyFormatter.plainText(data: Data(), headers: []).contains("No data"))
    }

    func testPlainText_nonJSONBody_isShownAsIs() {
        let text = RawBodyFormatter.plainText(data: json("plain <html> text"), headers: [])
        XCTAssertTrue(text.contains("plain <html> text"))
    }

    // MARK: - attributedContent

    func testAttributed_hasSamePlainTextAsPlainText() {
        // Given
        let headers = [("Content-Type", "application/json")]
        let data = json(#"{"a":[1,true,null,"x"]}"#)

        // When
        let attributed = RawBodyFormatter.attributedContent(data: data, headers: headers, font: font)

        // Then
        XCTAssertEqual(attributed.string, RawBodyFormatter.plainText(data: data, headers: headers))
    }

    func testAttributed_colorsHeaderKeysAndValuesDifferently() {
        // When
        let attributed = RawBodyFormatter.attributedContent(
            data: nil,
            headers: [("Content-Type", "application/json")],
            font: font
        )

        // Then
        XCTAssertNotEqual(color(in: attributed, of: "Content-Type"), color(in: attributed, of: "application/json"))
    }

    func testAttributed_jsonBodyIsSyntaxColoured() {
        // When
        let attributed = RawBodyFormatter.attributedContent(
            data: json(#"{"name":"x","count":5,"ok":true,"none":null}"#),
            headers: [],
            font: font
        )

        // Then
        let key = color(in: attributed, of: "\"name\"")
        let string = color(in: attributed, of: "\"x\"")
        let number = color(in: attributed, of: "5")
        let bool = color(in: attributed, of: "true")
        let null = color(in: attributed, of: "null")
        XCTAssertEqual(key, JSONHighlighter.color(for: .key))
        XCTAssertEqual(string, JSONHighlighter.color(for: .string))
        XCTAssertEqual(number, JSONHighlighter.color(for: .number))
        XCTAssertEqual(bool, JSONHighlighter.color(for: .bool))
        XCTAssertEqual(null, JSONHighlighter.color(for: .null))
    }

    func testAttributed_nonJSONBody_isPlainColour() {
        // When
        let attributed = RawBodyFormatter.attributedContent(data: json("hello 123"), headers: [], font: font)

        // Then
        XCTAssertEqual(color(in: attributed, of: "hello"), color(in: attributed, of: "123"))
    }

    func testAttributed_overHighlightLimit_skipsTokenColouring() {
        // When
        let attributed = RawBodyFormatter.attributedContent(
            data: json(#"{"name":"x","count":5}"#),
            headers: [],
            font: font,
            highlightLimit: 5
        )

        // Then — still pretty, but a key and a number share the plain colour.
        XCTAssertTrue(attributed.string.contains("\n  \"count\": 5"))
        XCTAssertEqual(color(in: attributed, of: "\"name\""), color(in: attributed, of: "5"))
    }

    // MARK: - Document (foldable)

    func testDocument_plainTextMatchesFlatPlainText() {
        // Given
        let data = json(#"{"a":{"b":1}}"#)
        let headers = [("Content-Type", "application/json")]

        // When
        let document = RawBodyFormatter.document(data: data, headers: headers, font: font)

        // Then
        XCTAssertEqual(document.plainText, RawBodyFormatter.plainText(data: data, headers: headers))
    }

    func testDocument_jsonBody_isFoldableAndCollapsingShortensText() {
        // Given
        let document = RawBodyFormatter.document(
            data: json(#"{"a":{"b":1,"c":2},"d":[1,2,3]}"#),
            headers: [("X", "y")],
            font: font
        )

        // When
        let expanded = document.attributed(collapsed: []).string
        let collapsed = document.attributed(collapsed: document.collapsedAllExceptRoot).string

        // Then
        XCTAssertEqual(document.foldableLines, [0, 1, 5] as [Int])
        XCTAssertEqual(document.collapsedAllExceptRoot, Set([1, 5]))
        XCTAssertTrue(expanded.contains("Headers (1)"))
        XCTAssertTrue(collapsed.contains("Headers (1)"))
        XCTAssertTrue(collapsed.contains("{ ▸ … 2 keys }"))
        XCTAssertTrue(collapsed.contains("[ ▸ … 3 items ]"))
        XCTAssertLessThan(collapsed.count, expanded.count)
    }

    func testDocument_nonJSONOrEmptyBody_hasNothingToFold() {
        XCTAssertTrue(RawBodyFormatter.document(data: json("plain"), headers: [], font: font).foldableLines.isEmpty)
        XCTAssertTrue(RawBodyFormatter.document(data: nil, headers: [], font: font).foldableLines.isEmpty)
        XCTAssertTrue(RawBodyFormatter.document(data: nil, headers: [], font: font).attributed(collapsed: []).string.contains("No data"))
    }

    func testDocument_foldAttributeSurvivesHeadersOffset() {
        // Given
        let document = RawBodyFormatter.document(data: json(#"{"a":{"b":1}}"#), headers: [("X", "y")], font: font)

        // When
        let attributed = document.attributed(collapsed: [])
        let ns = attributed.string as NSString
        let marker = ns.range(of: "▾", options: [], range: NSRange(location: ns.range(of: "Body").location, length: ns.length - ns.range(of: "Body").location))

        // Then — fold attribute points at the JSON line index, independent of the headers above it.
        XCTAssertEqual(attributed.attribute(JSONFolding.foldKey, at: marker.location, effectiveRange: nil) as? Int, 0)
    }
}
