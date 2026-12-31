//
//  CrashDemoView.swift
//  Example
//

import Darwin
import Foundation
import SwiftUI

struct CrashDemoView: View {
    @State private var isDebuggerAttached = DebuggerDetector.isAttached

    var body: some View {
        List {
            Section {
                DebuggerStatusBanner(isAttached: isDebuggerAttached)
            }

            Section(
                header: Text("NSException"),
                footer: Text("Captured via NSSetUncaughtExceptionHandler and saved to nsexception_crashes.json.")
            ) {
                CrashActionRow(
                    title: "Raise NSException",
                    subtitle: "Generic NSException.raise() with custom reason",
                    systemImage: "exclamationmark.triangle.fill",
                    action: triggerNSException
                )

                CrashActionRow(
                    title: "NSArray Index Out of Bounds",
                    subtitle: "Triggers NSRangeException via NSArray.object(at:)",
                    systemImage: "list.number",
                    action: triggerNSArrayOutOfBounds
                )
            }

            Section(
                header: Text("POSIX Signals"),
                footer: Text("Captured via sigaction handler and saved to signal_crashes.json. Reopen Example and check DebugSwift → App → Crashes.")
            ) {
                CrashActionRow(
                    title: "fatalError() (SIGTRAP)",
                    subtitle: "Standard Swift runtime trap",
                    systemImage: "xmark.octagon.fill",
                    action: triggerFatalError
                )

                CrashActionRow(
                    title: "Force Unwrap nil (SIGTRAP)",
                    subtitle: "Runtime nil force-unwrap crash",
                    systemImage: "exclamationmark.circle.fill",
                    action: triggerForceUnwrap
                )

                CrashActionRow(
                    title: "abort() (SIGABRT)",
                    subtitle: "Terminates process via Darwin.abort()",
                    systemImage: "hand.raised.fill",
                    action: triggerAbort
                )

                CrashActionRow(
                    title: "Bad Memory Signal (SIGSEGV)",
                    subtitle: "Raises SIGSEGV via Darwin.raise(SIGSEGV)",
                    systemImage: "bolt.slash.fill",
                    action: triggerSegfault
                )
            }
        }
        .listStyle(InsetGroupedListStyle())
        .navigationTitle("Crash Demo")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            isDebuggerAttached = DebuggerDetector.isAttached
        }
    }

    private func triggerNSException() {
        NSException(
            name: .genericException,
            reason: "Triggered NSException from Example CrashDemoView",
            userInfo: nil
        ).raise()
    }

    private func triggerNSArrayOutOfBounds() {
        let emptyArray = NSArray()
        _ = emptyArray.object(at: 1)
    }

    private func triggerFatalError() {
        fatalError("Triggered fatalError from Example CrashDemoView")
    }

    private func triggerForceUnwrap() {
        _ = forceUnwrapNil(nil)
    }

    // Prevent the compiler from warning on or folding a literal nil force-unwrap.
    @inline(never)
    private func forceUnwrapNil(_ value: Int?) -> Int {
        value!
    }

    private func triggerAbort() {
        Darwin.abort()
    }

    private func triggerSegfault() {
        Darwin.raise(SIGSEGV)
    }
}

private struct DebuggerStatusBanner: View {
    let isAttached: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: isAttached ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .font(.title3)
                .foregroundColor(isAttached ? .orange : .green)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 4) {
                Text(isAttached ? "Debugger (LLDB) Attached" : "Ready to Capture Crashes")
                    .font(.subheadline.bold())
                    .foregroundColor(isAttached ? .orange : .green)

                Text(
                    isAttached
                        ? "LLDB intercepts signals before DebugSwift can save them. Stop Xcode, relaunch Example from the Home Screen, then trigger a crash."
                        : "No debugger attached. Trigger any crash below, reopen Example, and inspect it under DebugSwift → App → Crashes."
                )
                .font(.caption)
                .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

private struct CrashActionRow: View {
    let title: String
    let subtitle: String
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: systemImage)
                    .foregroundColor(.red)
                    .frame(width: 24)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.body)
                        .foregroundColor(.red)

                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.vertical, 4)
        }
    }
}

private enum DebuggerDetector {
    static var isAttached: Bool {
        var info = kinfo_proc()
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        var size = MemoryLayout<kinfo_proc>.stride
        let result = sysctl(&mib, UInt32(mib.count), &info, &size, nil, 0)
        guard result == 0 else { return false }
        return (info.kp_proc.p_flag & P_TRACED) != 0
    }
}
