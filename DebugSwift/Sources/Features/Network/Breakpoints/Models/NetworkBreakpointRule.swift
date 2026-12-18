//
//  NetworkBreakpointRule.swift
//  DebugSwift
//
//  Created by Adjie Satryo Pamungkas on 18/12/26.
//

import UIKit

enum BreakpointPhase: String, Sendable {
    case request = "REQ"
    case response = "RES"

    var tintColor: UIColor {
        switch self {
        case .request: return DebugSwiftTheme.Colors.warning
        case .response: return DebugSwiftTheme.Colors.cyan
        }
    }
}

struct NetworkBreakpointRule: Codable, Equatable, Sendable {
    let id: UUID
    var urlPattern: String
    var httpMethod: HTTPMethod?
    var isEnabled: Bool
    var breakOnRequest: Bool
    var breakOnResponse: Bool

    init(
        id: UUID = UUID(),
        urlPattern: String,
        httpMethod: HTTPMethod? = nil,
        isEnabled: Bool = true,
        breakOnRequest: Bool = true,
        breakOnResponse: Bool = true
    ) {
        self.id = id
        self.urlPattern = urlPattern
        self.httpMethod = httpMethod
        self.isEnabled = isEnabled
        self.breakOnRequest = breakOnRequest
        self.breakOnResponse = breakOnResponse
    }
}
