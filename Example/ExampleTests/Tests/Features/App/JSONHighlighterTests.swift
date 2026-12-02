//
//  JSONHighlighterTests.swift
//  DebugSwift
//
//  Created by DebugSwift on 2026.
//

import XCTest
@testable import DebugSwift

final class JSONHighlighterTests: XCTestCase {

    // MARK: - Helpers

    private func makeEvent(
        properties: [String: String],
        propertyKinds: [String: DebugEventPropertyKind] = [:],
        title: String? = "evt",
        source: String? = "Src"
    ) -> DebugEvent {
        DebugEvent(
            timestamp: Date(timeIntervalSince1970: 0),
            domain: .analytics,
            summary: "Src · evt",
            title: title,
            source: source,
            properties: properties,
            propertyKinds: propertyKinds
        )
    }

    private func parse(_ json: String) throws -> [String: Any] {
        let data = try XCTUnwrap(json.data(using: .utf8))
        return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func tokens(_ json: String) -> [(JSONHighlighter.TokenKind, String)] {
        let ns = json as NSString
        return JSONHighlighter.tokens(in: json).map { ($0.kind, ns.substring(with: $0.range)) }
    }

    // MARK: - Payload JSON

    func testPayload_withQuotesBackslashesAndNewlines_isValidJSONAndRoundTrips() throws {
        // Given
        let tricky = "say \"hi\" \\ path\nnext line\ttab"
        let event = makeEvent(properties: ["text": tricky])

        // When
        let json = JSONHighlighter.prettyJSON(for: event)

        // Then
        let object = try parse(json)
        let properties = try XCTUnwrap(object["properties"] as? [String: Any])
        XCTAssertEqual(properties["text"] as? String, tricky)
    }

    func testPayload_restoresTypedValues() throws {
        // Given
        let event = makeEvent(properties: [
            "price": "9.99", "count": "3", "ok": "true", "gone": "null",
            "name": "sku_42", "nested": #"{"a":1}"#
        ], propertyKinds: [
            "price": .number, "count": .number, "ok": .bool, "gone": .null,
            "nested": .json
        ])

        // When
        let object = try parse(JSONHighlighter.prettyJSON(for: event))

        // Then
        let props = try XCTUnwrap(object["properties"] as? [String: Any])
        XCTAssertEqual(props["price"] as? Double, 9.99)
        XCTAssertEqual(props["count"] as? Int, 3)
        XCTAssertEqual(props["ok"] as? Bool, true)
        XCTAssertTrue(props["gone"] is NSNull)
        XCTAssertEqual(props["name"] as? String, "sku_42")
        XCTAssertEqual((props["nested"] as? [String: Any])?["a"] as? Int, 1)
    }

    func testPayload_keepsStringsThatLookLikeJSONValuesAsStrings() throws {
        let event = makeEvent(properties: [
            "trueText": "true",
            "falseText": "false",
            "nullText": "null",
            "numberText": "123",
            "jsonText": #"{"nested":true}"#
        ])

        let object = try parse(JSONHighlighter.prettyJSON(for: event))
        let props = try XCTUnwrap(object["properties"] as? [String: Any])

        XCTAssertEqual(props["trueText"] as? String, "true")
        XCTAssertEqual(props["falseText"] as? String, "false")
        XCTAssertEqual(props["nullText"] as? String, "null")
        XCTAssertEqual(props["numberText"] as? String, "123")
        XCTAssertEqual(props["jsonText"] as? String, #"{"nested":true}"#)
    }

    func testPayload_preservesKindsFromLoggedValues() throws {
        let values: [String: Any] = [
            "bool": true,
            "count": 3,
            "null": NSNull(),
            "nested": ["ok": false, "items": ["x", 2]]
        ]
        let event = makeEvent(
            properties: values.mapValues(DebugSwift.Events.stringify),
            propertyKinds: values.mapValues(DebugSwift.Events.propertyKind)
        )

        let object = try parse(JSONHighlighter.prettyJSON(for: event))
        let props = try XCTUnwrap(object["properties"] as? [String: Any])
        XCTAssertEqual(props["bool"] as? Bool, true)
        XCTAssertEqual(props["count"] as? Int, 3)
        XCTAssertTrue(props["null"] is NSNull)
        let nested = try XCTUnwrap(props["nested"] as? [String: Any])
        XCTAssertEqual(nested["ok"] as? Bool, false)
        XCTAssertEqual((nested["items"] as? [Any])?.last as? Int, 2)
    }

    func testPayload_doesNotChangeDecimalDigits() {
        // When
        let json = JSONHighlighter.prettyJSON(for: makeEvent(properties: ["price": "9.99"]))

        // Then
        XCTAssertTrue(json.contains("9.99"))
        XCTAssertFalse(json.contains("9.9900000"))
    }

    func testPayload_isPrettyPrintedWithSortedKeysAndUnescapedSlashes() {
        // Given
        let event = makeEvent(properties: ["b": "a/b", "a": "x"])

        // When
        let json = JSONHighlighter.prettyJSON(for: event)

        // Then
        XCTAssertTrue(json.contains("\n"))
        XCTAssertTrue(json.contains("a/b"))
        XCTAssertFalse(json.contains("\\/"))
        let aIndex = json.range(of: "\"a\"")?.lowerBound
        let bIndex = json.range(of: "\"b\"")?.lowerBound
        XCTAssertNotNil(aIndex)
        XCTAssertNotNil(bIndex)
        if let aIndex, let bIndex { XCTAssertLessThan(aIndex, bIndex) }
    }

    func testPayload_withoutProperties_stillDescribesNonAnalyticsEvent() throws {
        // Given
        let event = DebugEvent(timestamp: Date(timeIntervalSince1970: 0), domain: .network, summary: "GET /")

        // When
        let object = try parse(JSONHighlighter.prettyJSON(for: event))

        // Then
        XCTAssertEqual(object["domain"] as? String, "network")
        XCTAssertEqual(object["summary"] as? String, "GET /")
        XCTAssertNil(object["properties"])
        XCTAssertNil(object["title"])
    }

    // MARK: - Tokenizer

    func testTokens_classifyKeysStringsNumbersBoolsAndNull() {
        // Given
        let json = #"{"k": "v", "n": -1.5e3, "t": true, "f": false, "z": null}"#

        // When
        let result = tokens(json)

        // Then
        XCTAssertTrue(result.contains { $0.0 == .key && $0.1 == "\"k\"" })
        XCTAssertTrue(result.contains { $0.0 == .string && $0.1 == "\"v\"" })
        XCTAssertTrue(result.contains { $0.0 == .number && $0.1 == "-1.5e3" })
        XCTAssertTrue(result.contains { $0.0 == .bool && $0.1 == "true" })
        XCTAssertTrue(result.contains { $0.0 == .bool && $0.1 == "false" })
        XCTAssertTrue(result.contains { $0.0 == .null && $0.1 == "null" })
        XCTAssertTrue(result.contains { $0.0 == .punctuation && $0.1 == "{" })
    }

    func testTokens_stringWithEscapedQuoteStaysOneToken() {
        // Given
        let json = #"{"k": "a\"b: c"}"#

        // When
        let strings = tokens(json).filter { $0.0 == .string }

        // Then
        XCTAssertEqual(strings.count, 1)
        XCTAssertEqual(strings.first?.1, #""a\"b: c""#)
    }

    func testAttributedString_keepsTextAndAppliesMonospacedFont() {
        // Given
        let json = #"{"a": 1}"#
        let font = UIFont.monospacedSystemFont(ofSize: 12, weight: .regular)

        // When
        let attributed = JSONHighlighter.attributedString(from: json, font: font)

        // Then
        XCTAssertEqual(attributed.string, json)
        XCTAssertEqual(attributed.attribute(.font, at: 0, effectiveRange: nil) as? UIFont, font)
    }

    func testAttributedString_colorsDifferByTokenKind() {
        // Given
        let json = #"{"a": 1, "b": "x"}"#
        let font = UIFont.monospacedSystemFont(ofSize: 12, weight: .regular)

        // When
        let attributed = JSONHighlighter.attributedString(from: json, font: font)
        let ns = json as NSString
        let numberColor = attributed.attribute(.foregroundColor, at: ns.range(of: "1").location, effectiveRange: nil) as? UIColor
        let stringColor = attributed.attribute(.foregroundColor, at: ns.range(of: "\"x\"").location, effectiveRange: nil) as? UIColor
        let keyColor = attributed.attribute(.foregroundColor, at: ns.range(of: "\"a\"").location, effectiveRange: nil) as? UIColor

        // Then
        XCTAssertNotEqual(numberColor, stringColor)
        XCTAssertNotEqual(keyColor, stringColor)
    }

    func testAttributedStringIfJSON_requiresValidJSON() {
        let font = UIFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        let json = #"{"a":1}"#

        XCTAssertEqual(JSONHighlighter.attributedStringIfJSON(from: json, font: font)?.string, json)
        XCTAssertNil(JSONHighlighter.attributedStringIfJSON(from: "plain text", font: font))
    }
}
