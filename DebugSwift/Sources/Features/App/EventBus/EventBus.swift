//
//  EventBus.swift
//  DebugSwift
//
//  Created by Matheus Gois (Event Timeline) on 16/07/26.
//

import Foundation

// MARK: - Event Timeline

/// The debug domain an event belongs to.
public enum DebugDomain: String, Equatable, CaseIterable, Sendable {
    case network
    case performance
    case interface
    case app
    case resources
    case security
    case analytics
}

enum DebugEventPropertyKind: Equatable, Sendable {
    case string
    case number
    case bool
    case null
    case json
}

/// A single debug event collected by the event bus.
public struct DebugEvent: Equatable, Sendable {
    public let id: UUID
    public let timestamp: Date
    public let domain: DebugDomain
    public let summary: String
    /// Optional short title (e.g. the analytics event name).
    public let title: String?
    /// Optional origin of the event (e.g. the SDK or destination).
    public let source: String?
    /// Optional payload; values are stringified, see `DebugSwift.Events`.
    public let properties: [String: String]
    let propertyKinds: [String: DebugEventPropertyKind]

    public init(
        id: UUID = UUID(),
        timestamp: Date,
        domain: DebugDomain,
        summary: String,
        title: String? = nil,
        source: String? = nil,
        properties: [String: String] = [:]
    ) {
        self.init(
            id: id,
            timestamp: timestamp,
            domain: domain,
            summary: summary,
            title: title,
            source: source,
            properties: properties,
            propertyKinds: [:]
        )
    }

    init(
        id: UUID = UUID(),
        timestamp: Date,
        domain: DebugDomain,
        summary: String,
        title: String? = nil,
        source: String? = nil,
        properties: [String: String] = [:],
        propertyKinds: [String: DebugEventPropertyKind]
    ) {
        self.id = id
        self.timestamp = timestamp
        self.domain = domain
        self.summary = summary
        self.title = title
        self.source = source
        self.properties = properties
        self.propertyKinds = propertyKinds
    }
}

/// A unified, in-memory event bus collecting events from all debug domains
/// (network, performance, app, etc.) with filtering by domain, text, and
/// time; capacity-bounded.
///
/// The bus is an array of `DebugEvent` structs with append/filter/slice
/// operations — pure data-structure logic. The `Combine`/UI integration is
/// a thin subscriber on top (`EventBusSubscriber`).
public final class EventBus {

    public let capacity: Int
    public private(set) var events: [DebugEvent] = []

    public init(capacity: Int = 5000) {
        self.capacity = capacity
    }

    /// Publish an event, evicting the oldest if at capacity.
    public func publish(_ event: DebugEvent) {
        events.append(event)
        if events.count > capacity {
            events.removeFirst(events.count - capacity)
        }
    }

    /// Filter events by domain.
    public func filtered(by domain: DebugDomain) -> [DebugEvent] {
        events.filter { $0.domain == domain }
    }

    /// Filter events by case-insensitive text, matching the summary, title,
    /// source, and property keys/values.
    public func filtered(by text: String) -> [DebugEvent] {
        events.filter { event in
            event.summary.localizedCaseInsensitiveContains(text)
                || event.title?.localizedCaseInsensitiveContains(text) == true
                || event.source?.localizedCaseInsensitiveContains(text) == true
                || event.properties.contains {
                    $0.key.localizedCaseInsensitiveContains(text) || $0.value.localizedCaseInsensitiveContains(text)
                }
        }
    }

    /// Events at or after the given date.
    public func eventsSince(_ date: Date) -> [DebugEvent] {
        events.filter { $0.timestamp >= date }
    }

    /// Remove all events.
    public func clear() {
        events.removeAll()
    }
}
