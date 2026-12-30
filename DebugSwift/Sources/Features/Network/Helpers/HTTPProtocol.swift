//
//  HTTPProtocol.swift
//  DebugSwift
//
//  Created by Matheus Gois on 15/12/23.
//  Copyright © 2023 apple. All rights reserved.
//

import Foundation
import UIKit

public final class CustomHTTPProtocol: URLProtocol, @unchecked Sendable {
    private static let requestProperty = "com.custom.http.protocol"

    public final class func clearCache() {
        URLCache.customHttp.removeAllCachedResponses()
    }

    public final class func start() {
        URLProtocol.registerClass(self)
    }

    public final class func stop() {
        URLProtocol.unregisterClass(self)
    }

    private final class func canServeRequest(_ request: URLRequest) -> Bool {
        if let _ = property(forKey: requestProperty, in: request) { return false }

        // Never intercept WebSocket requests - they should be handled by WebSocketMonitor
        if let scheme = request.url?.scheme?.lowercased() {
            if scheme == "ws" || scheme == "wss" {
                return false
            }
        }

        // URLSessionWebSocketTask performs its handshake as an HTTP upgrade request.
        if isWebSocketUpgradeRequest(request) {
            return false
        }

        // Server-sent-event streams are long-lived; intercepting would buffer the
        // whole stream in memory and delay event delivery.
        if request.value(forHTTPHeaderField: "Accept")?.lowercased().contains("text/event-stream") == true {
            return false
        }

        for onlyScheme in DebugSwift.Network.shared.onlySchemes {
            if let scheme = request.url?.scheme?.lowercased(), scheme == onlyScheme.rawValue {
                return true
            }
        }

        return false
    }

    private final class func isWebSocketUpgradeRequest(_ request: URLRequest) -> Bool {
        guard let headers = request.allHTTPHeaderFields else { return false }

        let upgrade = headers.first { $0.key.caseInsensitiveCompare("Upgrade") == .orderedSame }?.value
        if upgrade?.caseInsensitiveCompare("websocket") == .orderedSame {
            return true
        }

        return headers.keys.contains { $0.caseInsensitiveCompare("Sec-WebSocket-Key") == .orderedSame }
    }

    public override final class func canInit(with request: URLRequest) -> Bool {
        canServeRequest(request)
    }

    public override final class func canInit(with task: URLSessionTask) -> Bool {
        guard let request = task.currentRequest else { return false }
        return canServeRequest(request)
    }

    public override final class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    // Check this on the loading thread: stopLoading can invalidate the session before a queued callback runs.
    private var session: URLSession?
    private var dataTask: URLSessionDataTask?
    private var cachePolicy: URLCache.StoragePolicy = .notAllowed
    private var data: Data = .init()
    private var didRetry = false
    private var didReceiveData = false
    private var startTime = Date()
    private var response: HTTPURLResponse?
    private var error: Error?
    private var prevUrl: URL?
    private var prevStartTime: Date?
    private var matchedRewriteRule: ResponseBodyRewriteRule?
    private var matchedBreakpointRule: NetworkBreakpointRule?
    private var bufferedResponseForBreakpoint: HTTPURLResponse?
    private var effectiveRequest: URLRequest?
    private var breakpointTask: Task<Void, Never>?
    private var loaderRunLoop: CFRunLoop?
    private var loaderRunLoopModes: [String] = [RunLoop.Mode.default.rawValue]
    private var isStopped = false
    private let reportQueue = DispatchQueue(label: "com.debugswift.http-protocol.report")
    private var didReport = false

    private var threadOperator: ThreadOperator?
    
    // Store reference to original delegate for forwarding
    private weak var originalDelegate: URLSessionDelegate?

    private func use(_ cache: CachedURLResponse) {
        DebugSwift.Network.shared.delegate?.urlSession(
            self,
            didReceive: cache.response
        )
        client?.urlProtocol(
            self,
            didReceive: cache.response,
            cacheStoragePolicy: .allowed
        )

        DebugSwift.Network.shared.delegate?.urlSession(
            self,
            didReceive: cache.data
        )
        client?.urlProtocol(
            self,
            didLoad: cache.data
        )

        DebugSwift.Network.shared.delegate?.didFinishLoading(self)
        client?.urlProtocolDidFinishLoading(self)
    }

    public override func startLoading() {
        guard let newRequest = (request as NSObject).mutableCopy() as? NSMutableURLRequest else {
            fatalError("Can not convert to NSMutableURLRequest")
        }

        URLProtocol.setProperty(true, forKey: CustomHTTPProtocol.requestProperty, in: newRequest)
        
        // Track request for threshold monitoring
        if let url = request.url {
            NetworkThresholdTracker.shared.trackRequest(url: url)
        }

        if let cache = URLCache.customHttp.validCache(for: request) {
            use(cache)

            Debug.execute {
                if let name = request.url?.lastPathComponent {
                    Debug.print("Use cache for \(name)")
                } else {
                    Debug.print("Use cache")
                }
            }

            return
        }

        Debug.print(request.requestId)

        // Precedence: a matching breakpoint rule (request, response, or both) takes priority
        // over overlapping Delay, Failure, and Response Rewrite injection rules.
        // TODO: Compose the full network-injection pipeline with breakpoints in a follow-up
        // (handle short-circuit rewrite vs response breakpoints, multiple-match alert collisions,
        // and synchronous delay cancellation).
        matchedBreakpointRule = NetworkBreakpointManager.shared.matchingRule(for: request)
        if let breakpointRule = matchedBreakpointRule {
            var outgoingRequest = (newRequest.copy() as? URLRequest) ?? (newRequest as URLRequest)
            effectiveRequest = outgoingRequest
            loaderRunLoop = CFRunLoopGetCurrent()
            if let mode = RunLoop.current.currentMode, mode != .default {
                loaderRunLoopModes = [mode.rawValue, RunLoop.Mode.default.rawValue]
            } else {
                loaderRunLoopModes = [RunLoop.Mode.default.rawValue]
            }
            threadOperator = ThreadOperator()

            if breakpointRule.breakOnRequest {
                if newRequest.httpBody == nil, let stream = newRequest.httpBodyStream {
                    let streamData = stream.toData()
                    if stream.streamError == nil {
                        newRequest.httpBody = streamData
                        newRequest.httpBodyStream = nil
                        outgoingRequest = (newRequest.copy() as? URLRequest) ?? (newRequest as URLRequest)
                        effectiveRequest = outgoingRequest
                    }
                }
                let initialOutgoingRequest = outgoingRequest
                breakpointTask = Task { @Sendable [weak self] in
                    let decision = await NetworkBreakpointManager.shared.interceptRequest(
                        initialOutgoingRequest
                    )
                    guard let self, !Task.isCancelled else { return }
                    self.performOnLoaderThread { [weak self] in
                        guard let self, !self.isStopped else { return }
                        self.breakpointTask = nil
                        switch decision {
                        case .execute(let headers, let body):
                            guard let mutable = (initialOutgoingRequest as NSObject).mutableCopy() as? NSMutableURLRequest else {
                                self.beginNetworkTask(with: initialOutgoingRequest)
                                return
                            }
                            URLProtocol.setProperty(true, forKey: CustomHTTPProtocol.requestProperty, in: mutable)
                            mutable.allHTTPHeaderFields = headers
                            mutable.httpBody = body
                            mutable.httpBodyStream = nil
                            mutable.setValue(body.map { "\($0.count)" }, forHTTPHeaderField: "Content-Length")
                            let updatedRequest = (mutable.copy() as? URLRequest) ?? (mutable as URLRequest)
                            self.effectiveRequest = updatedRequest
                            self.beginNetworkTask(with: updatedRequest)
                        case .cancel:
                            self.beginNetworkTask(with: initialOutgoingRequest)
                        case .abort:
                            self.injectNetworkError(URLError(.cancelled))
                        }
                    }
                }
                return
            }

            beginNetworkTask(with: outgoingRequest)
            return
        }

        // Apply delay injection first (synchronous)
        NetworkInjectionManager.shared.applyDelayIfNeeded(for: request)
        
        // Check for failure injection
        let (shouldInject, injectedError, statusCode) = NetworkInjectionManager.shared.shouldInjectFailure(for: request)
        
        if shouldInject {
            // Inject HTTP error with status code if specified
            if let statusCode = statusCode {
                injectHTTPError(statusCode: statusCode, for: request)
            } else if let error = injectedError {
                // Inject network error
                injectNetworkError(error)
            }
            return
        }
        
        matchedRewriteRule = resolveRewriteRule(for: request)
        if let matchedRewriteRule, NetworkInjectionManager.shared.isRewriteShortCircuitEnabled() {
            injectRewrittenResponse(using: matchedRewriteRule, for: request)
            return
        }

        threadOperator = ThreadOperator()
        beginNetworkTask(with: newRequest as URLRequest)
    }

    private func beginNetworkTask(with outgoingRequest: URLRequest) {
        startTime = Date()
        prevUrl = outgoingRequest.url
        prevStartTime = startTime

        // Capture the most recent application delegate for forwarding authentication challenges
        originalDelegate = URLSessionDelegateRegistry.shared.getMostRecentDelegate()

        // Use preserved configuration if available, otherwise fall back to default
        let config = getPreservedConfigurationForRequest() ?? URLSessionConfiguration.default

        session = URLSession(configuration: config, delegate: self, delegateQueue: nil)
        dataTask = session?.dataTask(with: outgoingRequest)
        dataTask?.resume()
    }

    private func performOnLoaderThread(_ block: @escaping @Sendable () -> Void) {
        guard let loaderRunLoop else { return }
        CFRunLoopPerformBlock(loaderRunLoop, loaderRunLoopModes as CFArray, block)
        CFRunLoopWakeUp(loaderRunLoop)
    }

    private func resolveRewriteRule(for request: URLRequest) -> ResponseBodyRewriteRule? {
        let manager = NetworkInjectionManager.shared
        guard manager.isRewriteMultipleMatchEnabled() else {
            return manager.matchingRewriteRule(for: request)
        }

        let matches = manager.matchingRewriteRules(for: request)
        guard !matches.isEmpty else { return nil }
        guard matches.count > 1 else { return matches.first }

        return showMultipleMatchSelectionDialog(for: request, matches: matches)
    }

    private func showMultipleMatchSelectionDialog(
        for request: URLRequest,
        matches: [ResponseBodyRewriteRule]
    ) -> ResponseBodyRewriteRule? {
        if Thread.isMainThread {
            return nil
        }

        let semaphore = DispatchSemaphore(value: 0)
        let selectionBox = RewriteRuleSelectionBox()

        DispatchQueue.main.async {
            guard let presenter = UIApplication.topViewController() else {
                semaphore.signal()
                return
            }

            let requestLink = request.url?.absoluteString ?? "Unknown URL"
            let requestMethod = (request.httpMethod ?? HTTPMethod.get.rawValue).uppercased()
            let message = "[\(requestMethod)] \(requestLink)"

            let alert = UIAlertController(
                title: "Choose Response Modifier Rule",
                message: message,
                preferredStyle: .alert
            )

            for rule in matches {
                let statusCode = rule.responseStatusCode ?? 200
                let title = "Status Code: \(statusCode)"
                alert.addAction(UIAlertAction(title: title, style: .default) { _ in
                    selectionBox.set(rule)
                    semaphore.signal()
                })
            }

            alert.addAction(UIAlertAction(title: "No Rewrite", style: .cancel) { _ in
                semaphore.signal()
            })

            presenter.present(alert, animated: true)
        }

        let waitResult = semaphore.wait(timeout: .now() + 30)
        if waitResult == .timedOut {
            return nil
        }
        return selectionBox.get()
    }
    
    private func injectHTTPError(statusCode: Int, for request: URLRequest) {
        guard let url = request.url else { return }
        
        // Create a mock HTTP response with error status code
        let httpResponse = HTTPURLResponse(
            url: url,
            statusCode: statusCode,
            httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": "application/json"]
        )
        
        // Create error response body
        let errorBody = """
        {
            "error": "Injected HTTP Error",
            "statusCode": \(statusCode),
            "message": "This is a simulated HTTP \(statusCode) error for testing purposes.",
            "injected": true
        }
        """.data(using: .utf8) ?? Data()
        
        guard markReportedIfNeeded() else { return }

        // Notify client of response
        if let response = httpResponse {
            self.response = response
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: errorBody)
            
            self.data = errorBody
        }
        
        client?.urlProtocolDidFinishLoading(self)
        
        let method = request.httpMethod
        let capturedStartTime = startTime
        let requestId = request.requestId
        let cachePolicy = getCachePolicy(value: request.cachePolicy.rawValue)
        let requestHeaderFields = request.allHTTPHeaderFields

        // Process for DebugSwift tracking
        Task { @MainActor in
            let data = NetworkReportData(
                url: url,
                method: method,
                requestData: nil,
                responseData: errorBody,
                statusCode: "\(statusCode)",
                mineType: "application/json",
                startTime: capturedStartTime,
                endTime: Date(),
                error: nil,
                requestHeaderFields: requestHeaderFields,
                responseHeaderFields: ["Content-Type": "application/json"],
                requestId: requestId,
                cachePolicy: cachePolicy
            )
            Self.report(data, matchedResponseModifier: false)
        }
    }
    
    private func injectNetworkError(_ error: Error) {
        guard markReportedIfNeeded() else { return }
        self.error = error
        client?.urlProtocol(self, didFailWithError: error)
        
        let reportedRequest = effectiveRequest ?? request
        let url = reportedRequest.url
        let method = reportedRequest.httpMethod
        let requestData = reportedRequest.httpBody
        let capturedStartTime = startTime
        let requestId = request.requestId
        let cachePolicy = getCachePolicy(value: reportedRequest.cachePolicy.rawValue)
        let requestHeaderFields = reportedRequest.allHTTPHeaderFields
        let capturedError = error

        // Process for DebugSwift tracking
        Task { @MainActor in
            let data = NetworkReportData(
                url: url,
                method: method,
                requestData: requestData,
                responseData: nil,
                statusCode: "0",
                mineType: nil,
                startTime: capturedStartTime,
                endTime: Date(),
                error: capturedError,
                requestHeaderFields: requestHeaderFields,
                responseHeaderFields: nil,
                requestId: requestId,
                cachePolicy: cachePolicy
            )
            Self.report(data, matchedResponseModifier: false)
        }
    }
    
    private func injectRewrittenResponse(using rule: ResponseBodyRewriteRule, for request: URLRequest) {
        guard let url = request.url else { return }
        
        let rewrittenData = rule.responseBody.data(using: .utf8) ?? Data()
        let statusCode = rule.responseStatusCode ?? 200
        
        let response = HTTPURLResponse(
            url: url,
            statusCode: statusCode,
            httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": "application/json"]
        )
        
        guard markReportedIfNeeded() else { return }

        if let response {
            self.response = response
            self.data = rewrittenData
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: rewrittenData)
        }
        
        client?.urlProtocolDidFinishLoading(self)
        
        let method = request.httpMethod
        let requestId = request.requestId
        let cachePolicy = getCachePolicy(value: request.cachePolicy.rawValue)
        let requestHeaderFields = request.allHTTPHeaderFields
        let now = Date()
        
        Task { @MainActor in
            let data = NetworkReportData(
                url: url,
                method: method,
                requestData: nil,
                responseData: rewrittenData,
                statusCode: "\(statusCode)",
                mineType: "application/json",
                startTime: now,
                endTime: now,
                error: nil,
                requestHeaderFields: requestHeaderFields,
                responseHeaderFields: ["Content-Type": "application/json"],
                requestId: requestId,
                cachePolicy: cachePolicy
            )
            Self.report(data, matchedResponseModifier: true)
        }
    }
    
    private func getPreservedConfigurationForRequest() -> URLSessionConfiguration? {
        // Check if we have stored TLS configuration settings
        guard UserDefaults.standard.bool(forKey: "DebugSwift.HasTLSConfig") else {
            return nil
        }
        
        // Create a configuration with preserved TLS settings
        let config = URLSessionConfiguration.default
        
        let minVersion = UserDefaults.standard.integer(forKey: "DebugSwift.TLSMinVersion")
        let maxVersion = UserDefaults.standard.integer(forKey: "DebugSwift.TLSMaxVersion")
        
        if minVersion > 0, let tlsMin = tls_protocol_version_t(rawValue: UInt16(minVersion)) {
            config.tlsMinimumSupportedProtocolVersion = tlsMin
        }
        if maxVersion > 0, let tlsMax = tls_protocol_version_t(rawValue: UInt16(maxVersion)) {
            config.tlsMaximumSupportedProtocolVersion = tlsMax
        }
        
        return config
    }

    public override func stopLoading() {
        isStopped = true
        breakpointTask?.cancel()
        breakpointTask = nil

        dataTask?.cancel()
        dataTask = nil
        
        // Invalidate session to break retain cycle
        session?.invalidateAndCancel()
        session = nil

        let reportedRequest = effectiveRequest ?? request
        let url = reportedRequest.url
        let method = reportedRequest.httpMethod
        let requestData = reportedRequest.httpBody ?? reportedRequest.httpBodyStream?.toData()
        let responseData = data
        let statusCode = response.map { "\($0.statusCode)" }
        let mineType = response?.mimeType
        let capturedStartTime = startTime
        let capturedError = error
        let requestHeaderFields = reportedRequest.allHTTPHeaderFields
        let responseHeaderFields = headersToString(response?.allHeaderFields)
        let requestId = request.requestId
        let cachePolicy = getCachePolicy(value: reportedRequest.cachePolicy.rawValue)
        let matchedResponseModifier = matchedRewriteRule != nil

        guard markReportedIfNeeded() else { return }

        Task { @MainActor in
            guard NetworkHelper.shared.isNetworkEnable else {
                return
            }
            
            let reportData = NetworkReportData(
                url: url,
                method: method,
                requestData: requestData,
                responseData: responseData,
                statusCode: statusCode,
                mineType: mineType,
                startTime: capturedStartTime,
                endTime: Date(),
                error: capturedError,
                requestHeaderFields: requestHeaderFields,
                responseHeaderFields: responseHeaderFields,
                requestId: requestId,
                cachePolicy: cachePolicy
            )
            Self.report(reportData, matchedResponseModifier: matchedResponseModifier)
        }
    }

    private func markReportedIfNeeded() -> Bool {
        reportQueue.sync {
            guard !didReport else { return false }
            didReport = true
            return true
        }
    }
    
    @MainActor
    private static func report(_ data: NetworkReportData, matchedResponseModifier: Bool = false) {
        var model = HttpModel()
        model.url = data.url
        model.method = data.method
        model.mineType = data.mineType

        model.requestData = data.requestData

        if let statusCode = data.statusCode {
            model.statusCode = statusCode
        }

        model.responseData = data.responseData
        model.size = data.responseData?.formattedSize()
        model.isImage = (data.mineType?.contains("image")) ?? false

        // Time
        let startTimeDouble = data.startTime.timeIntervalSince1970
        let endTimeDouble = data.endTime.timeIntervalSince1970
        let durationDouble = abs(endTimeDouble - startTimeDouble)
        let formattedDuration = String(format: "%.4f", durationDouble)

        model.startTime = "\(data.startTime.formatted())"
        model.endTime = "\(data.endTime.formatted())"
        model.totalDuration = "\(formattedDuration) (s)"

        model.errorDescription = data.error?.localizedDescription ?? ""
        model.errorLocalizedDescription = data.error?.localizedDescription ?? ""
        model.requestHeaderFields = data.requestHeaderFields

        model.responseHeaderFields = data.responseHeaderFields
        model.responseHeaderFields?.updateValue(data.cachePolicy, forKey: "Cache-Policy")

        if let responseDate = model.endTime {
            model.responseHeaderFields?.updateValue(responseDate, forKey: "Response-Date")
        }

        if data.mineType == nil {
            model.isImage = false
        }

        if let urlString = model.url?.absoluteString, urlString.count > 4 {
            let str = String(urlString.suffix(4))
            if ["png", "PNG", "jpg", "JPG", "gif", "GIF"].contains(str) {
                model.isImage = true
            }
        }

        if let urlString = model.url?.absoluteString, urlString.count > 5 {
            let str = String(urlString.suffix(5))
            if ["jpeg", "JPEG"].contains(str) {
                model.isImage = true
            }
        }

        model.requestId = data.requestId
        model = ErrorHelper.handle(data.error, model: model)
        if HttpDatasource.shared.addHttpRequest(model) {
            NotificationCenter.default.post(
                name: NSNotification.Name("reloadHttp_DebugSwift"),
                object: nil,
                userInfo: [
                    "success": model.isSuccess,
                    "matchedResponseModifier": matchedResponseModifier
                ]
            )
        }
    }

    private func headersToString(_ headers: [AnyHashable: Any]?) -> [String: String]? {
        guard let headers = headers else { return nil }
        var result = [String: String]()
        for (key, value) in headers {
            result["\(key)"] = "\(value)"
        }
        return result
    }
}

extension CustomHTTPProtocol: URLSessionDataDelegate {
    public func urlSession(
        _: URLSession,
        task _: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        threadOperator?.execute { [weak self] in
            guard let self, self.session != nil else { return completionHandler(nil) }
            Debug.print(#function)

            self.client?.urlProtocol(self, wasRedirectedTo: request, redirectResponse: response)
            self.response = response
            completionHandler(request)
        }
    }

    public func urlSession(
        _: URLSession,
        dataTask: URLSessionDataTask,
        didReceive response: URLResponse,
        completionHandler: @escaping (URLSession.ResponseDisposition) -> Void
    ) {
        threadOperator?.execute { [weak self] in
            guard let self, self.session != nil else { return completionHandler(.cancel) }
            Debug.print(#function)

            if let response = response as? HTTPURLResponse, let request = dataTask.originalRequest {
                self.cachePolicy = CacheHelper.cacheStoragePolicy(for: request, and: response)
            }

            if let httpResponse = response as? HTTPURLResponse,
               let breakpointRule = self.matchedBreakpointRule,
               breakpointRule.breakOnResponse {
                self.bufferedResponseForBreakpoint = httpResponse
                self.response = httpResponse
                self.data = .init()
                completionHandler(.allow)
                return
            }

            var interceptedResponse = response
            if let httpResponse = response as? HTTPURLResponse, let matchedRewriteRule = self.matchedRewriteRule {
                interceptedResponse = self.rewriteResponse(
                    from: httpResponse,
                    using: matchedRewriteRule
                ) ?? response
            }
            
            DebugSwift.Network.shared.delegate?.urlSession(
                self,
                didReceive: interceptedResponse
            )
            self.client?.urlProtocol(self, didReceive: interceptedResponse, cacheStoragePolicy: self.cachePolicy)
            self.response = interceptedResponse as? HTTPURLResponse
            completionHandler(.allow)
        }
    }

    public func urlSession(_: URLSession, dataTask _: URLSessionDataTask, didReceive data: Data) {
        threadOperator?.execute { [weak self] in
            guard let self, self.session != nil else { return }
            Debug.print(#function)
            
            if self.bufferedResponseForBreakpoint != nil {
                self.data.append(data)
                self.didReceiveData = true
                return
            }

            if self.matchedRewriteRule != nil {
                self.didReceiveData = true
                return
            }

            var hasAddedData = false
            if self.cachePolicy == .allowed {
                self.data.append(data)
                hasAddedData = true
            }

            DebugSwift.Network.shared.delegate?.urlSession(
                self,
                didReceive: data
            )
            self.client?.urlProtocol(self, didLoad: data)
            self.didReceiveData = true
            if prevUrl == response?.url, prevStartTime == startTime {
                if !hasAddedData { self.data.append(data) }
            } else {
                self.data = data
            }
        }
    }

    private func canRetry(error: NSError) -> Bool {
        // Only retry idempotent methods: silently re-issuing POST/PUT/PATCH/DELETE
        // can duplicate server-side effects.
        let idempotentMethods = ["GET", "HEAD", "OPTIONS", "TRACE"]
        guard error.code == Int(CFNetworkErrors.cfurlErrorNetworkConnectionLost.rawValue),
              !didRetry,
              !didReceiveData,
              idempotentMethods.contains(request.httpMethod?.uppercased() ?? "")
        else {
            return false
        }

        Debug.print("Retry download...")
        return true
    }

    private func getCachePolicy(value: UInt?) -> String {
        switch value {
        case 0:
            return "useProtocolCachePolicy"
        case 1:
            return "reloadIgnoringLocalCacheData"
        case 4:
            return "reloadIgnoringLocalAndRemoteCacheData"
        case 3:
            return "returnCacheDataDontLoad"
        case 2:
            return "returnCacheDataElseLoad"
        case 5:
            return "reloadRevalidatingCacheData"
        default:
            return "reloadIgnoringCacheData"
        }
    }
    
    private func rewriteResponse(
        from response: HTTPURLResponse,
        using rule: ResponseBodyRewriteRule
    ) -> HTTPURLResponse? {
        guard let responseURL = response.url ?? request.url else { return nil }
        
        var headers = [String: String]()
        response.allHeaderFields.forEach { key, value in
            headers["\(key)"] = "\(value)"
        }
        
        headers = headers.filter { headerKey, _ in
            headerKey.caseInsensitiveCompare("Content-Length") != .orderedSame
        }
        
        return HTTPURLResponse(
            url: responseURL,
            statusCode: rule.responseStatusCode ?? response.statusCode,
            httpVersion: "HTTP/1.1",
            headerFields: headers
        )
    }

    public func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        threadOperator?.execute { [weak self] in
            guard let self, self.session != nil else { return }
            if let error {
                self.error = error
                if self.canRetry(error: error as NSError), let request = task.originalRequest {
                    self.didRetry = true
                    self.dataTask = session.dataTask(with: request)
                    self.dataTask?.resume()
                    return
                }
                DebugSwift.Network.shared.delegate?.urlSession(
                    self,
                    didFailWithError: error
                )
                self.client?.urlProtocol(self, didFailWithError: error)
                
                // Invalidate session to break retain cycle
                self.session?.finishTasksAndInvalidate()
                self.session = nil
                return
            }
            
            if let breakpointRule = self.matchedBreakpointRule,
               breakpointRule.breakOnResponse,
               let bufferedResponse = self.bufferedResponseForBreakpoint {
                let targetRequest = self.effectiveRequest ?? task.originalRequest ?? self.request
                let bufferedData = self.data
                self.session?.finishTasksAndInvalidate()
                self.session = nil
                self.breakpointTask = Task { @Sendable [weak self] in
                    let decision = await NetworkBreakpointManager.shared.interceptResponse(
                        request: targetRequest,
                        response: bufferedResponse,
                        data: bufferedData
                    )
                    guard let self, !Task.isCancelled else { return }
                    self.performOnLoaderThread { [weak self] in
                        guard let self, !self.isStopped else { return }
                        self.breakpointTask = nil
                        self.completeResponseBreakpoint(
                            decision: decision,
                            bufferedResponse: bufferedResponse,
                            bufferedData: bufferedData,
                            targetRequest: targetRequest,
                            task: task
                        )
                    }
                }
                return
            } else if let matchedRewriteRule = self.matchedRewriteRule {
                let rewrittenData = matchedRewriteRule.responseBody.data(using: .utf8) ?? Data()
                self.data = rewrittenData
                
                DebugSwift.Network.shared.delegate?.urlSession(
                    self,
                    didReceive: rewrittenData
                )
                self.client?.urlProtocol(self, didLoad: rewrittenData)
            }

            DebugSwift.Network.shared.delegate?.didFinishLoading(self)
            self.client?.urlProtocolDidFinishLoading(self)

            if self.cachePolicy == .allowed {
                URLCache.customHttp.storeIfNeeded(for: task, data: self.data)
            }
            
            // Invalidate session to break retain cycle
            self.session?.finishTasksAndInvalidate()
            self.session = nil
        }
    }

    private func completeResponseBreakpoint(
        decision: NetworkBreakpointManager.ResponseDecision,
        bufferedResponse: HTTPURLResponse,
        bufferedData: Data,
        targetRequest: URLRequest,
        task: URLSessionTask
    ) {
        switch decision {
        case .execute(let statusCode, let headers, let editedData):
            let strippedKeys: Set<String> = [
                "content-length",
                "content-encoding",
                "transfer-encoding"
            ]
            var sanitizedHeaders = headers.filter { key, _ in
                !strippedKeys.contains(key.lowercased())
            }
            let isHeadRequest = targetRequest.httpMethod?.uppercased() == "HEAD"
            if !isHeadRequest && !editedData.isEmpty {
                sanitizedHeaders["Content-Length"] = "\(editedData.count)"
            }

            let finalResponse: HTTPURLResponse
            if let responseURL = bufferedResponse.url ?? targetRequest.url,
               let built = HTTPURLResponse(
                   url: responseURL,
                   statusCode: statusCode,
                   httpVersion: "HTTP/1.1",
                   headerFields: sanitizedHeaders
               ) {
                finalResponse = built
            } else {
                finalResponse = bufferedResponse
            }

            self.response = finalResponse
            self.data = editedData
            DebugSwift.Network.shared.delegate?.urlSession(self, didReceive: finalResponse)
            self.client?.urlProtocol(self, didReceive: finalResponse, cacheStoragePolicy: .notAllowed)
            if !editedData.isEmpty {
                DebugSwift.Network.shared.delegate?.urlSession(self, didReceive: editedData)
                self.client?.urlProtocol(self, didLoad: editedData)
            }

        case .cancel:
            self.response = bufferedResponse
            self.data = bufferedData
            DebugSwift.Network.shared.delegate?.urlSession(self, didReceive: bufferedResponse)
            self.client?.urlProtocol(self, didReceive: bufferedResponse, cacheStoragePolicy: self.cachePolicy)
            if !bufferedData.isEmpty {
                DebugSwift.Network.shared.delegate?.urlSession(self, didReceive: bufferedData)
                self.client?.urlProtocol(self, didLoad: bufferedData)
            }

        case .abort:
            let abortError = URLError(.cancelled)
            self.response = nil
            self.data = Data()
            self.error = abortError
            DebugSwift.Network.shared.delegate?.urlSession(self, didFailWithError: abortError)
            self.client?.urlProtocol(self, didFailWithError: abortError)
            return
        }

        DebugSwift.Network.shared.delegate?.didFinishLoading(self)
        self.client?.urlProtocolDidFinishLoading(self)

        if case .cancel = decision, self.cachePolicy == .allowed {
            URLCache.customHttp.storeIfNeeded(for: task, data: self.data)
        }
    }
}

extension CustomHTTPProtocol: URLSessionTaskDelegate {
    public func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didSendBodyData bytesSent: Int64,
        totalBytesSent: Int64,
        totalBytesExpectedToSend: Int64
    ) {
        threadOperator?.execute { [weak self] in
            guard let self, self.session != nil else { return }
            Debug.print(#function)

            DebugSwift.Network.shared.delegate?.urlSession(
                self,
                session,
                task: task,
                didSendBodyData: bytesSent,
                totalBytesSent: totalBytesSent,
                totalBytesExpectedToSend: totalBytesExpectedToSend
            )
        }
    }
    
    // MARK: - Authentication Challenge Forwarding (Fix for issue #240)
    
    public func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping @Sendable (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        threadOperator?.execute { [weak self] in
            guard let self, self.session != nil else {
                completionHandler(.cancelAuthenticationChallenge, nil)
                return
            }
            
            Debug.print(#function)
            
            if let handler = DebugSwift.Network.shared.authenticationChallengeHandler,
               handler(challenge, completionHandler) {
                return
            }

            // Forward to original delegate if available and implements the method
            if let originalDelegate = self.originalDelegate,
               originalDelegate.responds(to: #selector(URLSessionDelegate.urlSession(_:didReceive:completionHandler:))) {
                originalDelegate.urlSession?(session, didReceive: challenge, completionHandler: completionHandler)
            } else {
                // Default handling if no original delegate
                completionHandler(.performDefaultHandling, nil)
            }
        }
    }
    
    public func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping @Sendable (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        threadOperator?.execute { [weak self] in
            guard let self, self.session != nil else {
                completionHandler(.cancelAuthenticationChallenge, nil)
                return
            }
            
            Debug.print(#function)
            
            if let handler = DebugSwift.Network.shared.authenticationChallengeHandler,
               handler(challenge, completionHandler) {
                return
            }

            // Forward to original delegate if available and implements the method
            if let originalDelegate = self.originalDelegate as? URLSessionTaskDelegate,
               originalDelegate.responds(to: #selector(URLSessionTaskDelegate.urlSession(_:task:didReceive:completionHandler:))) {
                originalDelegate.urlSession?(session, task: task, didReceive: challenge, completionHandler: completionHandler)
            } else {
                // Delegate the challenge to the session-level handler as fallback
                self.urlSession(session, didReceive: challenge, completionHandler: completionHandler)
            }
        }
    }
    
    public func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willBeginDelayedRequest request: URLRequest,
        completionHandler: @escaping @Sendable (URLSession.DelayedRequestDisposition, URLRequest?) -> Void
    ) {
        threadOperator?.execute { [weak self] in
            guard let self, self.session != nil else {
                completionHandler(.cancel, nil)
                return
            }
            
            Debug.print(#function)
            
            // Forward to original delegate if available and implements the method
            if let originalDelegate = self.originalDelegate as? URLSessionTaskDelegate,
               originalDelegate.responds(to: #selector(URLSessionTaskDelegate.urlSession(_:task:willBeginDelayedRequest:completionHandler:))) {
                originalDelegate.urlSession?(session, task: task, willBeginDelayedRequest: request, completionHandler: completionHandler)
            } else {
                completionHandler(.continueLoading, nil)
            }
        }
    }
    
    public func urlSession(
        _ session: URLSession,
        taskIsWaitingForConnectivity task: URLSessionTask
    ) {
        threadOperator?.execute { [weak self] in
            guard let self, self.session != nil else { return }
            
            Debug.print(#function)
            
            // Forward to original delegate if available and implements the method
            if let originalDelegate = self.originalDelegate as? URLSessionTaskDelegate,
               originalDelegate.responds(to: #selector(URLSessionTaskDelegate.urlSession(_:taskIsWaitingForConnectivity:))) {
                originalDelegate.urlSession?(session, taskIsWaitingForConnectivity: task)
            }
        }
    }
}

// MARK: - Network Reporting Data

struct NetworkReportData: Sendable {
    let url: URL?
    let method: String?
    let requestData: Data?
    let responseData: Data?
    let statusCode: String?
    let mineType: String?
    let startTime: Date
    let endTime: Date
    let error: Error?
    let requestHeaderFields: [String: String]?
    let responseHeaderFields: [String: String]?
    let requestId: String
    let cachePolicy: String

    init(
        url: URL?,
        method: String?,
        requestData: Data?,
        responseData: Data?,
        statusCode: String?,
        mineType: String?,
        startTime: Date,
        endTime: Date,
        error: Error?,
        requestHeaderFields: [String: String]?,
        responseHeaderFields: [String: String]?,
        requestId: String,
        cachePolicy: String
    ) {
        self.url = url
        self.method = method
        self.requestData = requestData
        self.responseData = responseData
        self.statusCode = statusCode
        self.mineType = mineType
        self.startTime = startTime
        self.endTime = endTime
        self.error = error
        self.requestHeaderFields = requestHeaderFields
        self.responseHeaderFields = responseHeaderFields
        self.requestId = requestId
        self.cachePolicy = cachePolicy
    }
}

private final class RewriteRuleSelectionBox: @unchecked Sendable {
    private let queue = DispatchQueue(label: "com.debugswift.http-protocol.selection-box")
    private var value: ResponseBodyRewriteRule?
    
    func set(_ newValue: ResponseBodyRewriteRule?) {
        queue.sync {
            value = newValue
        }
    }
    
    func get() -> ResponseBodyRewriteRule? {
        queue.sync { value }
    }
}
