//
//  RawBodySearch.swift
//  DebugSwift
//
//  Created by DebugSwift on 2026.
//

import UIKit

// MARK: - Search

/// A match of the search query in the raw response screen.
struct SearchMatch: Equatable {
    enum Location: Equatable {
        /// Range in the headers text.
        case header(NSRange)
        /// Range inside one line of the pretty-printed JSON body.
        case body(line: Int, range: NSRange)
        /// Range in a body that is not JSON.
        case plain(NSRange)
    }

    let location: Location
}

/// A match to paint in the rendered text.
struct SearchHighlight {
    let range: NSRange
    let index: Int
    let isCurrent: Bool
}

enum RawBodySearch {

    /// Attribute carrying the match's index, on every highlighted character.
    static let matchKey = NSAttributedString.Key("debugswift.searchMatch")

    private static let matchColor = UIColor.systemYellow.withAlphaComponent(0.35)
    private static let currentMatchColor = UIColor.systemOrange

    /// Non-overlapping, case- and diacritic-insensitive matches of `query`.
    static func ranges(of query: String, in text: String) -> [NSRange] {
        guard !query.isEmpty else { return [] }
        let ns = text as NSString
        var result: [NSRange] = []
        var location = 0
        while location < ns.length {
            let found = ns.range(
                of: query,
                options: [.caseInsensitive, .diacriticInsensitive],
                range: NSRange(location: location, length: ns.length - location)
            )
            guard found.location != NSNotFound, found.length > 0 else { break }
            result.append(found)
            location = found.location + found.length
        }
        return result
    }

    /// Next / previous match index, wrapping around. `nil` when there are none.
    static func step(from current: Int?, count: Int, forward: Bool) -> Int? {
        guard count > 0 else { return nil }
        guard let current else { return forward ? 0 : count - 1 }
        return (current + (forward ? 1 : count - 1)) % count
    }

    /// Paints `highlight` (whose range is relative to `offset`) onto `text`.
    static func apply(_ highlight: SearchHighlight, to text: NSMutableAttributedString, offset: Int = 0) {
        let range = NSRange(location: highlight.range.location + offset, length: highlight.range.length)
        guard range.location >= 0, NSMaxRange(range) <= text.length else { return }
        text.addAttributes([
            .backgroundColor: highlight.isCurrent ? currentMatchColor : matchColor,
            matchKey: highlight.index
        ], range: range)
        if highlight.isCurrent {
            text.addAttribute(.foregroundColor, value: UIColor.black, range: range)
        }
    }
}
