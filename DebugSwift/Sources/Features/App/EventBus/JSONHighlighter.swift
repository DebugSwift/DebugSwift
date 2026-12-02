//
//  JSONHighlighter.swift
//  DebugSwift
//
//  Created by DebugSwift on 2026.
//

import UIKit

// MARK: - Event Timeline

/// Builds the pretty-printed JSON payload of a `DebugEvent` and colours it
/// by token kind for display in the event detail screen.
enum JSONHighlighter {

    enum TokenKind: Equatable {
        case key, string, number, bool, null, punctuation
    }

    struct Token: Equatable {
        let kind: TokenKind
        /// UTF-16 range in the source string.
        let range: NSRange
    }

    // MARK: - Payload

    /// Pretty-printed JSON (sorted keys, unescaped slashes) describing the event.
    /// Property values are stored stringified; numbers, booleans, `null` and
    /// nested JSON are restored to their JSON types for display.
    static func prettyJSON(for event: DebugEvent) -> String {
        var object: [String: Any] = [
            "domain": event.domain.rawValue,
            "summary": event.summary
        ]
        if let title = event.title { object["title"] = title }
        if !event.properties.isEmpty {
            object["properties"] = event.properties.mapValues(typedValue)
        }

        let options: JSONSerialization.WritingOptions = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        guard let data = try? JSONSerialization.data(withJSONObject: object, options: options),
              let json = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return json
    }

    private static func typedValue(_ string: String) -> Any {
        switch string {
        case "true": return true
        case "false": return false
        case "null": return NSNull()
        default: break
        }
        if let first = string.first, first == "{" || first == "[",
           let data = string.data(using: .utf8),
           let nested = try? JSONSerialization.jsonObject(with: data) {
            return nested
        }
        if let int = Int(string) { return int }
        // NSDecimalNumber keeps "9.99" as 9.99 instead of 9.9900000000000002.
        if let double = Double(string), double.isFinite { return NSDecimalNumber(string: string) }
        return string
    }

    // MARK: - Highlighting

    static func attributedString(from json: String, font: UIFont) -> NSAttributedString {
        let result = NSMutableAttributedString(
            string: json,
            attributes: [.font: font, .foregroundColor: color(for: .punctuation)]
        )
        for token in tokens(in: json) {
            result.addAttribute(.foregroundColor, value: color(for: token.kind), range: token.range)
        }
        return result
    }

    static func color(for kind: TokenKind) -> UIColor {
        switch kind {
        case .key: return UIColor(red: 0.62, green: 0.78, blue: 1.0, alpha: 1)
        case .string: return UIColor(red: 0.80, green: 0.90, blue: 0.55, alpha: 1)
        case .number: return UIColor(red: 1.0, green: 0.70, blue: 0.40, alpha: 1)
        case .bool: return UIColor(red: 0.90, green: 0.60, blue: 1.0, alpha: 1)
        case .null: return .systemGray
        case .punctuation: return .lightGray
        }
    }

    /// Splits JSON text into coloured tokens (whitespace is skipped).
    static func tokens(in json: String) -> [Token] {
        let units = Array(json.utf16)
        var tokens: [Token] = []
        var index = 0

        func isWhitespace(_ unit: UInt16) -> Bool { unit == 0x20 || unit == 0x0A || unit == 0x0D || unit == 0x09 }
        func isNumberUnit(_ unit: UInt16) -> Bool {
            (0x30...0x39).contains(unit) || unit == 0x2D || unit == 0x2B || unit == 0x2E || unit == 0x65 || unit == 0x45
        }
        func isLetter(_ unit: UInt16) -> Bool { (0x61...0x7A).contains(unit) }

        while index < units.count {
            let unit = units[index]
            if isWhitespace(unit) {
                index += 1
            } else if unit == 0x22 { // "
                let start = index
                index += 1
                while index < units.count, units[index] != 0x22 {
                    index += units[index] == 0x5C ? 2 : 1 // skip escaped char
                }
                index = min(index + 1, units.count)
                var lookahead = index
                while lookahead < units.count, isWhitespace(units[lookahead]) { lookahead += 1 }
                let isKey = lookahead < units.count && units[lookahead] == 0x3A // :
                tokens.append(Token(kind: isKey ? .key : .string, range: NSRange(location: start, length: index - start)))
            } else if isNumberUnit(unit) {
                let start = index
                while index < units.count, isNumberUnit(units[index]) { index += 1 }
                tokens.append(Token(kind: .number, range: NSRange(location: start, length: index - start)))
            } else if isLetter(unit) {
                let start = index
                while index < units.count, isLetter(units[index]) { index += 1 }
                let word = String(utf16CodeUnits: Array(units[start..<index]), count: index - start)
                switch word {
                case "true", "false": tokens.append(Token(kind: .bool, range: NSRange(location: start, length: index - start)))
                case "null": tokens.append(Token(kind: .null, range: NSRange(location: start, length: index - start)))
                default: break
                }
            } else {
                tokens.append(Token(kind: .punctuation, range: NSRange(location: index, length: 1)))
                index += 1
            }
        }
        return tokens
    }
}
