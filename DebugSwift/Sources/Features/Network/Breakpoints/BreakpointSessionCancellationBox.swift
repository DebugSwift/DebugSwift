//
//  BreakpointSessionCancellationBox.swift
//  DebugSwift
//
//  Created by Adjie Satryo Pamungkas on 18/12/26.
//

import Foundation

/// Synchronizes `withTaskCancellationHandler`'s `onCancel` callback with `@MainActor`
/// queue registration so pre-registration cancellation resolves immediately without
/// dropping the signal or invoking the cancellation handler more than once.
final class BreakpointSessionCancellationBox: @unchecked Sendable {
    private enum State {
        case idle
        case registered(@Sendable () -> Void)
        case cancelled
        case finished
    }

    private let lock = NSLock()
    private var state: State = .idle

    func register(_ onCancel: @escaping @Sendable () -> Void) -> Bool {
        lock.lock()
        defer { lock.unlock() }

        switch state {
        case .idle:
            state = .registered(onCancel)
            return true
        case .registered:
            assertionFailure("BreakpointSessionCancellationBox.register called more than once")
            state = .registered(onCancel)
            return true
        case .cancelled, .finished:
            return false
        }
    }

    func cancel() {
        let action: (@Sendable () -> Void)?
        lock.lock()
        switch state {
        case .idle:
            state = .cancelled
            action = nil
        case .registered(let handler):
            state = .cancelled
            action = handler
        case .cancelled, .finished:
            action = nil
        }
        lock.unlock()
        action?()
    }

    func finish() {
        lock.lock()
        switch state {
        case .idle, .registered:
            state = .finished
        case .cancelled, .finished:
            break
        }
        lock.unlock()
    }
}
