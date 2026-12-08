//
//  NetworkSessionPersistenceModels.swift
//  DebugSwift
//
//  Created by Adjie Satryo Pamungkas on 8/12/26.
//

import Foundation

extension NetworkSessionPersistenceManager {
    struct PendingCapture: Sendable {
        let urlString: String?
        let requestData: Data?
        let responseData: Data?
        let decryptedResponseData: Data?
        let requestId: String?
        let method: String?
        let statusCode: String?
        let mimeType: String?
        let startTime: String?
        let endTime: String?
        let totalDuration: String?
        let isImage: Bool
        let isEncrypted: Bool
        let requestHeaders: [String: String]?
        let responseHeaders: [String: String]?
        let errorDescriptionText: String?
        let errorLocalizedDescriptionText: String?
        let size: String?
        let modelIndex: Int
        let capturedAt: Date
    }

    struct SessionRecord: Sendable, Equatable {
        let id: UUID
        let startedAt: Date
        let endedAt: Date?
        let requestCount: Int
    }

    struct RequestSummary: Sendable, Equatable {
        let id: UUID
        let url: String?
        let requestId: String?
        let method: String?
        let statusCode: String?
        let mimeType: String?
        let startTime: String?
        let endTime: String?
        let totalDuration: String?
        let isImage: Bool
        let isEncrypted: Bool
        let errorDescriptionText: String?
        let errorLocalizedDescriptionText: String?
        let size: String?
        let modelIndex: Int
    }

    struct RequestRecord: Sendable {
        let id: UUID
        let url: String?
        let requestData: Data?
        let responseData: Data?
        let decryptedResponseData: Data?
        let requestId: String?
        let method: String?
        let statusCode: String?
        let mimeType: String?
        let startTime: String?
        let endTime: String?
        let totalDuration: String?
        let isImage: Bool
        let isEncrypted: Bool
        let requestHeadersData: Data?
        let responseHeadersData: Data?
        let errorDescriptionText: String?
        let errorLocalizedDescriptionText: String?
        let size: String?
        let modelIndex: Int

        func makeHttpModel() -> HttpModel {
            let model = HttpModel()
            model.url = url.flatMap(URL.init(string:))
            model.requestData = requestData?.decompressedPayload()
            model.responseData = responseData?.decompressedPayload()
            model.decryptedResponseData = decryptedResponseData?.decompressedPayload()
            model.requestId = requestId
            model.method = method
            model.statusCode = statusCode
            model.mineType = mimeType
            model.startTime = startTime
            model.endTime = endTime
            model.totalDuration = totalDuration
            model.isImage = isImage
            model.isEncrypted = isEncrypted
            model.requestHeaderFields = NetworkSessionPersistenceManager.decodeHeaders(requestHeadersData)
            model.responseHeaderFields = NetworkSessionPersistenceManager.decodeHeaders(responseHeadersData)
            model.errorDescription = errorDescriptionText
            model.errorLocalizedDescription = errorLocalizedDescriptionText
            model.size = size
            model.index = modelIndex
            return model
        }
    }

    nonisolated static func makeCapture(from model: HttpModel) -> PendingCapture? {
        let requestHeaders = normalizedHeaders(model.requestHeaderFields)
        let responseHeaders = normalizedHeaders(model.responseHeaderFields)

        guard shouldPersist(mimeType: model.mineType, responseHeaders: responseHeaders) else {
            return nil
        }

        return PendingCapture(
            urlString: model.url?.absoluteString,
            requestData: model.requestData,
            responseData: model.responseData,
            decryptedResponseData: model.decryptedResponseData,
            requestId: model.requestId,
            method: model.method,
            statusCode: model.statusCode,
            mimeType: model.mineType,
            startTime: model.startTime,
            endTime: model.endTime,
            totalDuration: model.totalDuration,
            isImage: model.isImage,
            isEncrypted: model.isEncrypted,
            requestHeaders: requestHeaders,
            responseHeaders: responseHeaders,
            errorDescriptionText: model.errorDescription,
            errorLocalizedDescriptionText: model.errorLocalizedDescription,
            size: model.size,
            modelIndex: model.index,
            capturedAt: Date()
        )
    }

    nonisolated static func encodeHeaders(_ headers: [String: String]?) -> Data? {
        guard let headers else { return nil }
        return try? JSONSerialization.data(withJSONObject: headers, options: [])
    }

    nonisolated static func decodeHeaders(_ data: Data?) -> [String: Any]? {
        guard let data,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: String] else {
            return nil
        }
        return json
    }

    nonisolated private static func shouldPersist(
        mimeType: String?,
        responseHeaders: [String: String]?
    ) -> Bool {
        let lookup = responseHeaders?.reduce(into: [String: String]()) { result, item in
            result[item.key.lowercased()] = item.value
        } ?? [:]

        if lookup["x-debugswift-source"]?.lowercased() == "wkwebview" {
            return false
        }

        let contentType = lookup["content-type"] ?? ""
        let contentDisposition = lookup["content-disposition"]?.lowercased() ?? ""
        return !containsFileContentType(mimeType ?? "")
            && !containsFileContentType(contentType)
            && !contentDisposition.contains("attachment")
    }

    nonisolated private static func containsFileContentType(_ value: String) -> Bool {
        let normalized = value.lowercased()
        let markers = [
            "image/",
            "video/",
            "audio/",
            "application/pdf",
            "application/zip",
            "application/x-zip-compressed",
            "application/octet-stream",
            "multipart/form-data",
            "application/vnd.ms-excel",
            "application/vnd.openxmlformats-officedocument",
            "application/msword",
            "application/vnd.ms-powerpoint"
        ]
        return markers.contains { normalized.contains($0) }
    }

    nonisolated private static func normalizedHeaders(_ headers: [String: Any]?) -> [String: String]? {
        headers?.mapValues { String(describing: $0) }
    }
}
