//
//  DebugSwift.Events.swift
//  DebugSwift
//
//  Created by DebugSwift on 2026.
//

import Foundation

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
            let event = DebugEvent(
                timestamp: Date(),
                domain: .analytics,
                summary: summary,
                title: name,
                source: source,
                properties: properties.mapValues(stringify)
            )
            EventBusSubscriber.shared.publish(event)
        }

        // MARK: - Stringification

        static func stringify(_ value: Any) -> String {
            if let string = value as? String { return string }
            if value is NSNull { return "null" }

            let mirror = Mirror(reflecting: value)
            if mirror.displayStyle == .optional {
                guard let wrapped = mirror.children.first?.value else { return "null" }
                return stringify(wrapped)
            }
            if let bool = value as? Bool { return bool ? "true" : "false" }

            if value is [String: Any] || value is [Any] {
                let object = jsonObject(value)
                if let data = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .fragmentsAllowed]),
                   let json = String(data: data, encoding: .utf8) {
                    return json
                }
            }
            return String(describing: value)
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
    }
}
