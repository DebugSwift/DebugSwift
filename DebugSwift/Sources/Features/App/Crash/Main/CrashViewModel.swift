//
//  CrashViewModel.swift
//  DebugSwift
//
//  Created by Matheus Gois on 19/12/23.
//

import Foundation
import UIKit

final class CrashViewModel: NSObject {
    struct ListItem {
        let type: CrashType
        let name: String
        let reason: String
        let date: String
    }

    var data: [CrashModel] {
        (
            CrashManager.shared.recover(ofType: .nsexception) +
                CrashManager.shared.recover(ofType: .signal)
        ).sorted(by: { $0.details.date > $1.details.date })
    }

    // MARK: - ViewModel

    func viewTitle() -> String {
        "Crashes"
    }

    func numberOfItems() -> Int {
        data.count
    }

    func dataSourceForItem(atIndex index: Int) -> ListItem {
        let crash = data[index]
        return ListItem(
            type: crash.type,
            name: name(from: crash.details.name, type: crash.type),
            reason: reason(from: crash.details.name),
            date: DateFormatter.localizedString(
                from: crash.details.date,
                dateStyle: .medium,
                timeStyle: .short
            )
        )
    }

    private func name(from rawDetails: String, type: CrashType) -> String {
        let lines = rawDetails.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        if let nameLine = lines.first(where: { $0.range(of: "Name:", options: .caseInsensitive) != nil }),
           let marker = nameLine.range(of: "Name:", options: .caseInsensitive) {
            let name = nameLine[marker.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines)
            if !name.isEmpty { return name }
        }

        if type == .signal {
            return lines.first?
                .replacingOccurrences(of: "Signal ", with: "", options: .caseInsensitive)
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? "Signal"
        }

        return lines.first(where: { !$0.hasPrefix("Reason:") }) ?? "NSException"
    }

    private func reason(from rawDetails: String) -> String {
        guard let marker = rawDetails.range(of: "Reason:", options: .caseInsensitive) else { return "" }

        let rawReason = String(rawDetails[marker.upperBound...])
        let normalizedReason = rawReason
            .replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if normalizedReason.localizedCaseInsensitiveContains("when the top item belongs to a different navigation bar") {
            return normalizedReason.localizedCaseInsensitiveContains("nest wrapped navigation controllers")
                ? "A navigation item belongs to a different navigation bar. Nested navigation controllers may be involved."
                : "A navigation item belongs to a different navigation bar."
        }

        let conciseReason = removingRuntimeObjectDescriptions(from: normalizedReason)
            .replacingOccurrences(of: #"\s+([,.;:])"#, with: "$1", options: .regularExpression)
            .replacingOccurrences(of: #"([,;])\s*([,;])"#, with: "$1", options: .regularExpression)
            .replacingOccurrences(of: #"\s{2,}"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))

        guard conciseReason.count > 180 else { return conciseReason }
        return String(conciseReason.prefix(177)).trimmingCharacters(in: .whitespacesAndNewlines) + "…"
    }

    private func removingRuntimeObjectDescriptions(from text: String) -> String {
        let pattern = #"<(?:UI|NS|CA)[A-Za-z0-9_]+:\s*0x[0-9A-Fa-f]+"#
        guard
            let expression = try? NSRegularExpression(pattern: pattern),
            let source = text as NSString?
        else {
            return text
        }

        let matches = expression.matches(in: text, range: NSRange(location: 0, length: source.length))
        var rangesToRemove = [NSRange]()
        var coveredUntil = 0

        for match in matches where match.range.location >= coveredUntil {
            var depth = 0
            var cursor = match.range.location
            var end: Int?

            while cursor < source.length {
                switch source.character(at: cursor) {
                case 60: depth += 1 // <
                case 62:
                    depth -= 1 // >
                    if depth == 0 {
                        end = cursor + 1
                    }
                default:
                    break
                }

                if end != nil { break }
                cursor += 1
            }

            if let end {
                rangesToRemove.append(NSRange(location: match.range.location, length: end - match.range.location))
                coveredUntil = end
            }
        }

        let result = NSMutableString(string: text)
        for range in rangesToRemove.reversed() {
            result.replaceCharacters(in: range, with: " ")
        }
        return result as String
    }

    func handleClearAction() {
        CrashManager.shared.deleteAll(ofType: .nsexception)
        CrashManager.shared.deleteAll(ofType: .signal)
    }

    func handleDeleteItemAction(atIndex index: Int) {
        let crash = data[index]
        CrashManager.shared.delete(crash: crash)
    }

    func emptyListDescriptionString() -> String {
        "No data found in the " + viewTitle()
    }
}
