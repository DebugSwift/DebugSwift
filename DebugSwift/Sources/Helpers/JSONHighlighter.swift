//
//  JSONHighlighter.swift
//  DebugSwift
//
//  Created by DebugSwift on 2026.
//

import UIKit
import CoreFoundation

// MARK: - JSON Display

/// Builds and colours JSON consistently across read-only debug views.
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
    /// Property values are stored as strings for API compatibility. Values
    /// logged by `DebugSwift.Events` retain their original JSON kinds, while
    /// manually created events treat every property value as a string.
    static func prettyJSON(for event: DebugEvent) -> String {
        var object: [String: Any] = [
            "domain": event.domain.rawValue,
            "summary": event.summary
        ]
        if let title = event.title { object["title"] = title }
        if !event.properties.isEmpty {
            object["properties"] = Dictionary(
                event.properties.map { key, value in
                    (key, typedValue(value, kind: event.propertyKinds[key] ?? .string))
                },
                uniquingKeysWith: { first, _ in first }
            )
        }

        let options: JSONSerialization.WritingOptions = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        guard let data = try? JSONSerialization.data(withJSONObject: object, options: options),
              let json = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return json
    }

    private static func typedValue(_ string: String, kind: DebugEventPropertyKind) -> Any {
        switch kind {
        case .string:
            return string
        case .bool:
            return string == "true"
        case .null:
            return NSNull()
        case .number, .json:
            guard let data = string.data(using: .utf8),
                  let value = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) else {
                return string
            }
            return value
        }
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

    /// Returns syntax-coloured text only when the full input is valid JSON.
    static func attributedStringIfJSON(
        from text: String,
        font: UIFont,
        requireContainer: Bool = false
    ) -> NSAttributedString? {
        guard let data = text.data(using: .utf8),
              let value = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) else {
            return nil
        }
        if requireContainer, !(value is [String: Any] || value is [Any]) { return nil }
        return attributedString(from: text, font: font)
    }

    static func attributedValue(_ value: String, kind: TokenKind, font: UIFont) -> NSAttributedString {
        NSAttributedString(string: value, attributes: [.font: font, .foregroundColor: color(for: kind)])
    }

    static func displayValue(_ value: Any) -> (text: String, kind: TokenKind) {
        if value is NSNull { return ("null", .null) }
        if let string = value as? String { return (string, .string) }
        if let number = value as? NSNumber {
            if CFGetTypeID(number) == CFBooleanGetTypeID() {
                return (number.boolValue ? "true" : "false", .bool)
            }
            return (number.stringValue, .number)
        }
        return (String(describing: value), .string)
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
