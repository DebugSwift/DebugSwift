//
//  EventBusSubscriber.swift
//  DebugSwift
//
//  Created by Matheus Gois (Event Timeline) on 16/07/26.
//

import Foundation

// MARK: - Event Timeline

/// A thin subscriber on top of the pure `EventBus`, exposing a closure-based
/// notification API that the existing managers (`NetworkMonitor`,
/// `StdoutCapture`, `HangDetector`, etc.) can publish into and that
/// `EventTimelineViewController` can observe.
final class EventBusSubscriber: @unchecked Sendable {

    static let shared = EventBusSubscriber()

    let bus = EventBus()
    private var listeners: [UUID: @Sendable (DebugEvent) -> Void] = [:]
    private let lock = NSLock()

    private init() {
        // Shared singleton.
    }

    /// Thread-safe snapshot of the buffered events.
    var events: [DebugEvent] {
        lock.lock()
        defer { lock.unlock() }
        return bus.events
    }

    /// Thread-safe removal of all buffered events.
    func clearEvents() {
        lock.lock()
        bus.clear()
        lock.unlock()
    }

    /// Publish an event and notify all listeners.
    ///
    /// Safe to call from any queue. Listeners are always invoked on the main
    /// queue: synchronously when already on main, asynchronously otherwise.
    func publish(_ event: DebugEvent) {
        lock.lock()
        bus.publish(event)
        let currentListeners = Array(listeners.values)
        lock.unlock()

        let notify: @Sendable () -> Void = {
            for listener in currentListeners {
                listener(event)
            }
        }
        if Thread.isMainThread {
            notify()
        } else {
            DispatchQueue.main.async(execute: notify)
        }
    }

    /// Register a listener invoked for every published event. Returns a
    /// token that can be passed to `unsubscribe(_:)` to remove it.
    @discardableResult
    func subscribe(_ listener: @escaping @Sendable (DebugEvent) -> Void) -> UUID {
        let token = UUID()
        lock.lock()
        listeners[token] = listener
        lock.unlock()
        return token
    }

    /// Remove a previously-registered listener by its token. No-op if the
    /// token is unknown.
    func unsubscribe(_ token: UUID) {
        lock.lock()
        defer { lock.unlock() }
        listeners[token] = nil
    }

    /// Remove all listeners.
    func unsubscribeAll() {
        lock.lock()
        defer { lock.unlock() }
        listeners.removeAll()
    }
}
