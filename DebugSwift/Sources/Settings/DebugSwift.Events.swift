//
//  DebugSwift.Events.swift
//  DebugSwift
//
//  Created by DebugSwift on 2026.
//

import Foundation
import CoreFoundation

// MARK: - Event Timeline

extension DebugSwift {
    /// Public API to log your own (analytics) events into the Event Timeline.
    ///
    /// ```swift
    /// DebugSwift.Events.log(
    ///     name: "purchase_completed",
    ///     source: "Firebase",
    ///     properties: ["item_id": "sku_42", "value": 9.99]
    /// )
    /// ```
    public enum Events {
        private static let enabledLock = NSLock()
        nonisolated(unsafe) private static var _isEnabled = true

        /// When `false`, `log` does nothing. Defaults to `true`.
        public static var isEnabled: Bool {
            get {
                enabledLock.lock()
                defer { enabledLock.unlock() }
                return _isEnabled
            }
            set {
                enabledLock.lock()
                _isEnabled = newValue
                enabledLock.unlock()
            }
        }

        /// Logs an event into the Event Timeline under the `.analytics` domain.
        /// Callable from any queue; listeners are notified on the main queue.
        ///
        /// - Parameters:
        ///   - name: The event name.
        ///   - source: Free text for the SDK or destination (e.g. "Firebase").
        ///   - properties: Event payload. Values are stringified; nested
        ///     dictionaries and arrays become JSON with sorted keys.
        public static func log(
            name: String,
            source: String? = nil,
            properties: [String: Any] = [:]
        ) {
            guard isEnabled else { return }

            let summary = source.map { "\($0) · \(name)" } ?? name
            let propertyRepresentations = properties.mapValues(propertyRepresentation)
            let event = DebugEvent(
                timestamp: Date(),
                domain: .analytics,
                summary: summary,
                title: name,
                source: source,
                properties: propertyRepresentations.mapValues { $0.string },
                propertyKinds: propertyRepresentations.mapValues { $0.kind }
            )
            EventBusSubscriber.shared.publish(event)
        }

        // MARK: - Stringification

        static func stringify(_ value: Any) -> String {
            propertyRepresentation(value).string
        }

        static func propertyKind(_ value: Any) -> DebugEventPropertyKind {
            propertyRepresentation(value).kind
        }

        private static func propertyRepresentation(_ value: Any) -> (string: String, kind: DebugEventPropertyKind) {
            if let string = value as? String { return (string, .string) }
            if value is NSNull { return ("null", .null) }

            let mirror = Mirror(reflecting: value)
            if mirror.displayStyle == .optional {
                guard let wrapped = mirror.children.first?.value else { return ("null", .null) }
                return propertyRepresentation(wrapped)
            }
            if let number = value as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() {
                return (number.boolValue ? "true" : "false", .bool)
            }
            if let bool = value as? Bool { return (bool ? "true" : "false", .bool) }

            if value is [String: Any] || value is [Any] {
                if let json = jsonString(value) {
                    return (json, .json)
                }
            }
            if let number = value as? NSNumber {
                let string = number.stringValue
                return (string, isJSONNumber(string) ? .number : .string)
            }
            return (String(describing: value), .string)
        }

        /// Converts arbitrary values into something `JSONSerialization` accepts.
        private static func jsonObject(_ value: Any) -> Any {
            if let dictionary = value as? [String: Any] { return dictionary.mapValues(jsonObject) }
            if let array = value as? [Any] { return array.map(jsonObject) }
            if value is NSNull || value is String { return value }

            let mirror = Mirror(reflecting: value)
            if mirror.displayStyle == .optional {
                guard let wrapped = mirror.children.first?.value else { return NSNull() }
                return jsonObject(wrapped)
            }
            if value is Bool || value is NSNumber { return value }
            if let int = value as? Int { return int }
            if let double = value as? Double, double.isFinite { return double }
            return String(describing: value)
        }

        private static func jsonString(_ value: Any) -> String? {
            let object = jsonObject(value)
            guard let data = try? JSONSerialization.data(
                withJSONObject: object,
                options: [.sortedKeys, .fragmentsAllowed]
            ) else { return nil }
            return String(data: data, encoding: .utf8)
        }

        private static func isJSONNumber(_ value: String) -> Bool {
            guard let data = value.data(using: .utf8),
                  let number = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) as? NSNumber,
                  CFGetTypeID(number) != CFBooleanGetTypeID() else { return false }
            return true
        }
    }
}
