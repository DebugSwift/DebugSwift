//
//  ThreadOperator.swift
//  DebugSwift
//
//  Created by Matheus Gois on 15/12/23.
//  Copyright © 2023 apple. All rights reserved.
//

import Foundation

final class ThreadOperator {
    private let thread = Thread.current
    private let modes: [String]

    init() {
        let mode = RunLoop.current.currentMode ?? .default
        modes = mode == .default ? [mode.rawValue] : [mode.rawValue, RunLoop.Mode.default.rawValue]
    }

    func execute(_ operation: @escaping () -> Void) {
        if Thread.current === thread {
            operation()
            return
        }

        // Each pending selector retains its own callback until the loading run loop delivers it.
        Callback(operation).perform(
            #selector(Callback.invoke),
            on: thread,
            with: nil,
            waitUntilDone: false,
            modes: modes
        )
    }

    private final class Callback: NSObject {
        private let operation: () -> Void

        init(_ operation: @escaping () -> Void) {
            self.operation = operation
        }

        @objc
        func invoke() {
            operation()
        }
    }
}
