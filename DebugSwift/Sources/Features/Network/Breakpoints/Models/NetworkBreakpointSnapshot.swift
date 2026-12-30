//
//  NetworkBreakpointSnapshot.swift
//  DebugSwift
//
//  Created by Adjie Satryo Pamungkas on 18/12/26.
//

import Foundation

struct NetworkBreakpointHeaderItem: Equatable, Sendable {
    var key: String
    var value: String
}

struct NetworkBreakpointSnapshot: Equatable, Sendable {
    var phase: BreakpointPhase
    var method: String
    var endpoint: String
    var statusCode: Int?
    var headers: [NetworkBreakpointHeaderItem]
    var body: String
    var rawBodyData: Data?
    var isBinaryBody: Bool
    var isBodyModified: Bool
    var remainingSeconds: Int

    init(
        phase: BreakpointPhase,
        method: String,
        endpoint: String,
        statusCode: Int?,
        headers: [NetworkBreakpointHeaderItem],
        body: String,
        rawBodyData: Data? = nil,
        isBinaryBody: Bool = false,
        isBodyModified: Bool = false,
        remainingSeconds: Int
    ) {
        self.phase = phase
        self.method = method
        self.endpoint = endpoint
        self.statusCode = statusCode
        self.headers = headers
        self.body = body
        self.rawBodyData = rawBodyData
        self.isBinaryBody = isBinaryBody
        self.isBodyModified = isBodyModified
        self.remainingSeconds = remainingSeconds
    }

    func hasEdits(comparedTo original: NetworkBreakpointSnapshot) -> Bool {
        statusCode != original.statusCode
            || headers != original.headers
            || isBodyModified
    }
}
