//
//  CustomHTTPProtocolBreakpointPrecedenceTests.swift
//  ExampleTests
//

@testable import DebugSwift
import Foundation
import XCTest

@MainActor
final class CustomHTTPProtocolBreakpointPrecedenceTests: XCTestCase {
    private let testURLString = "http://127.0.0.1:1/breakpoint-precedence-test"

    private var originalEnabledBetaFeatures: [DebugSwiftBetaFeature] = []
    private var originalBetaEnabled = false
    private var originalGlobalEnabled = false
    private var originalBreakpointRules: [NetworkBreakpointRule] = []
    private var originalDelayConfig = RequestDelayConfig()
    private var originalFailureConfig = NetworkFailureConfig()
    private var originalRewriteConfig = ResponseBodyRewriteConfig()
    private var originalShortCircuitEnabled = true
    private var originalMultipleMatchEnabled = false

    private var activeProtocols: [CustomHTTPProtocol] = []

    override func setUp() {
        super.setUp()
        CustomHTTPProtocol.clearCache()

        originalEnabledBetaFeatures = FeatureHandling.enabledBetaFeatures
        originalBetaEnabled = NetworkBreakpointManager.shared.isBetaEnabled
        originalGlobalEnabled = NetworkBreakpointManager.shared.isGlobalEnabled
        originalBreakpointRules = NetworkBreakpointManager.shared.rules

        let injection = NetworkInjectionManager.shared
        originalDelayConfig = injection.getDelayConfig()
        originalFailureConfig = injection.getFailureConfig()
        originalRewriteConfig = injection.getRewriteConfig()
        originalShortCircuitEnabled = injection.isRewriteShortCircuitEnabled()
        originalMultipleMatchEnabled = injection.isRewriteMultipleMatchEnabled()

        resetToCleanState()
    }

    override func tearDown() async throws {
        for proto in activeProtocols {
            proto.stopLoading()
        }
        activeProtocols.removeAll()

        await drainPendingMainActorTasks()
        HttpDatasource.shared.removeAll()
        EventBusSubscriber.shared.clearEvents()

        FeatureHandling.enabledBetaFeatures = originalEnabledBetaFeatures
        NetworkBreakpointManager.shared.setBetaEnabled(originalBetaEnabled)
        NetworkBreakpointManager.shared.setRules(originalBreakpointRules)
        NetworkBreakpointManager.shared.isGlobalEnabled = originalGlobalEnabled

        let injection = NetworkInjectionManager.shared
        injection.setDelayConfig(originalDelayConfig)
        injection.setFailureConfig(originalFailureConfig)
        injection.setRewriteConfig(originalRewriteConfig)
        injection.setRewriteShortCircuitEnabled(originalShortCircuitEnabled)
        injection.setRewriteMultipleMatchEnabled(originalMultipleMatchEnabled)

        CustomHTTPProtocol.clearCache()
        try await super.tearDown()
    }

    // MARK: - Baseline Control

    func testWithoutMatchingBreakpointInjectionPipelineStillRuns() throws {
        let request = try makeRequest()
        let injection = NetworkInjectionManager.shared

        // 1. Delay executes when no breakpoint matches
        injection.setDelayConfig(
            RequestDelayConfig(isEnabled: true, fixedDelay: 0.15, urlPatterns: [testURLString])
        )
        injection.setFailureConfig(
            NetworkFailureConfig(
                isEnabled: true,
                failureRate: 1.0,
                failureType: .httpError(statusCode: 503),
                urlPatterns: [testURLString]
            )
        )

        let failureClient = RecordingURLProtocolClient()
        let failureStart = CFAbsoluteTimeGetCurrent()
        _ = startProtocol(for: request, client: failureClient)
        let failureElapsed = CFAbsoluteTimeGetCurrent() - failureStart

        XCTAssertGreaterThanOrEqual(failureElapsed, 0.12)
        XCTAssertEqual(failureClient.httpStatusCodes, [503])
        XCTAssertEqual(failureClient.didFinishLoadingCount, 1)

        // 2. Short-circuit rewrite executes when no breakpoint or failure matches
        injection.setDelayConfig(RequestDelayConfig())
        injection.setFailureConfig(NetworkFailureConfig())
        injection.setRewriteShortCircuitEnabled(true)
        injection.setRewriteConfig(
            ResponseBodyRewriteConfig(
                isEnabled: true,
                rules: [
                    ResponseBodyRewriteRule(
                        urlPattern: testURLString,
                        responseBody: #"{"mock":true}"#,
                        responseStatusCode: 201
                    )
                ]
            )
        )

        let rewriteClient = RecordingURLProtocolClient()
        _ = startProtocol(for: request, client: rewriteClient)

        XCTAssertEqual(rewriteClient.httpStatusCodes, [201])
        XCTAssertEqual(rewriteClient.combinedDataString, #"{"mock":true}"#)
        XCTAssertEqual(rewriteClient.didFinishLoadingCount, 1)
    }

    // MARK: - Response-Only Breakpoint Precedence

    func testResponseOnlyBreakpointTakesPrecedenceOverDelayInjection() throws {
        enableBreakpoints(rules: [
            NetworkBreakpointRule(
                urlPattern: testURLString,
                breakOnRequest: false,
                breakOnResponse: true
            )
        ])
        NetworkInjectionManager.shared.setDelayConfig(
            RequestDelayConfig(isEnabled: true, fixedDelay: 0.5, urlPatterns: [testURLString])
        )

        let client = RecordingURLProtocolClient()
        let start = CFAbsoluteTimeGetCurrent()
        let proto = startProtocol(for: try makeRequest(), client: client)
        let elapsed = CFAbsoluteTimeGetCurrent() - start
        proto.stopLoading()

        XCTAssertLessThan(
            elapsed,
            0.25,
            "Response-only breakpoint should bypass overlapping Delay Injection"
        )
    }

    func testResponseOnlyBreakpointTakesPrecedenceOverHTTPFailureInjection() throws {
        enableBreakpoints(rules: [
            NetworkBreakpointRule(
                urlPattern: testURLString,
                breakOnRequest: false,
                breakOnResponse: true
            )
        ])
        NetworkInjectionManager.shared.setFailureConfig(
            NetworkFailureConfig(
                isEnabled: true,
                failureRate: 1.0,
                failureType: .httpError(statusCode: 503),
                urlPatterns: [testURLString]
            )
        )

        let client = RecordingURLProtocolClient()
        let proto = startProtocol(for: try makeRequest(), client: client)
        let statusCodes = client.httpStatusCodes
        let finishCount = client.didFinishLoadingCount
        proto.stopLoading()

        XCTAssertTrue(
            statusCodes.isEmpty,
            "Response-only breakpoint should bypass overlapping HTTP Failure Injection"
        )
        XCTAssertEqual(finishCount, 0)
    }

    func testResponseOnlyBreakpointTakesPrecedenceOverNetworkFailureInjection() throws {
        enableBreakpoints(rules: [
            NetworkBreakpointRule(
                urlPattern: testURLString,
                breakOnRequest: false,
                breakOnResponse: true
            )
        ])
        NetworkInjectionManager.shared.setFailureConfig(
            NetworkFailureConfig(
                isEnabled: true,
                failureRate: 1.0,
                failureType: .timeout,
                urlPatterns: [testURLString]
            )
        )

        let client = RecordingURLProtocolClient()
        let proto = startProtocol(for: try makeRequest(), client: client)
        let errorCodes = client.failedErrorCodes
        proto.stopLoading()

        XCTAssertFalse(
            errorCodes.contains(NSURLErrorTimedOut),
            "Response-only breakpoint should bypass overlapping network Failure Injection"
        )
    }

    func testResponseOnlyBreakpointTakesPrecedenceOverShortCircuitRewrite() throws {
        enableBreakpoints(rules: [
            NetworkBreakpointRule(
                urlPattern: testURLString,
                breakOnRequest: false,
                breakOnResponse: true
            )
        ])
        NetworkInjectionManager.shared.setRewriteShortCircuitEnabled(true)
        NetworkInjectionManager.shared.setRewriteConfig(
            ResponseBodyRewriteConfig(
                isEnabled: true,
                rules: [
                    ResponseBodyRewriteRule(
                        urlPattern: testURLString,
                        responseBody: #"{"mock":true}"#,
                        responseStatusCode: 201
                    )
                ]
            )
        )

        let client = RecordingURLProtocolClient()
        let proto = startProtocol(for: try makeRequest(), client: client)
        let statusCodes = client.httpStatusCodes
        let body = client.combinedDataString
        let finishCount = client.didFinishLoadingCount
        proto.stopLoading()

        XCTAssertTrue(
            statusCodes.isEmpty,
            "Response-only breakpoint should bypass overlapping short-circuit Rewrite rules"
        )
        XCTAssertTrue(body.isEmpty)
        XCTAssertEqual(finishCount, 0)
    }

    func testResponseOnlyBreakpointTakesPrecedenceOverNonShortCircuitRewrite() throws {
        let request = try makeRequest()
        let url = try XCTUnwrap(request.url)
        let serverResponse = try XCTUnwrap(
            HTTPURLResponse(
                url: url,
                statusCode: 200,
                httpVersion: "HTTP/1.1",
                headerFields: ["Content-Type": "application/json"]
            )
        )
        let dummyTask = URLSession.shared.dataTask(with: request)

        NetworkInjectionManager.shared.setRewriteShortCircuitEnabled(false)
        NetworkInjectionManager.shared.setRewriteConfig(
            ResponseBodyRewriteConfig(
                isEnabled: true,
                rules: [
                    ResponseBodyRewriteRule(
                        urlPattern: testURLString,
                        responseBody: #"{"mock":true}"#,
                        responseStatusCode: 201
                    )
                ]
            )
        )

        // Control: without a matching breakpoint, non-short-circuit rewrite overrides the response status.
        let controlClient = RecordingURLProtocolClient()
        let controlProto = startProtocol(for: request, client: controlClient)
        var controlDisposition: URLSession.ResponseDisposition?
        controlProto.urlSession(.shared, dataTask: dummyTask, didReceive: serverResponse) { disposition in
            controlDisposition = disposition
        }
        controlProto.stopLoading()

        XCTAssertEqual(controlDisposition, .allow)
        XCTAssertEqual(controlClient.httpStatusCodes, [201])

        // Precedence: with a matching response-only breakpoint, rewrite is skipped and response is buffered.
        enableBreakpoints(rules: [
            NetworkBreakpointRule(
                urlPattern: testURLString,
                breakOnRequest: false,
                breakOnResponse: true
            )
        ])

        let breakpointClient = RecordingURLProtocolClient()
        let breakpointProto = startProtocol(for: request, client: breakpointClient)
        var breakpointDisposition: URLSession.ResponseDisposition?
        breakpointProto.urlSession(.shared, dataTask: dummyTask, didReceive: serverResponse) { disposition in
            breakpointDisposition = disposition
        }
        breakpointProto.stopLoading()

        XCTAssertEqual(breakpointDisposition, .allow)
        XCTAssertTrue(
            breakpointClient.httpStatusCodes.isEmpty,
            "Response-only breakpoint should buffer the server response instead of applying non-short-circuit Rewrite"
        )
    }

    // MARK: - Request Breakpoint & Disabled Rule

    func testRequestBreakpointTakesPrecedenceOverOverlappingInjectionRules() async throws {
        enableBreakpoints(rules: [
            NetworkBreakpointRule(
                urlPattern: testURLString,
                breakOnRequest: true,
                breakOnResponse: false
            )
        ])
        NetworkInjectionManager.shared.setDelayConfig(
            RequestDelayConfig(isEnabled: true, fixedDelay: 0.5, urlPatterns: [testURLString])
        )
        NetworkInjectionManager.shared.setFailureConfig(
            NetworkFailureConfig(
                isEnabled: true,
                failureRate: 1.0,
                failureType: .httpError(statusCode: 503),
                urlPatterns: [testURLString]
            )
        )
        NetworkInjectionManager.shared.setRewriteShortCircuitEnabled(true)
        NetworkInjectionManager.shared.setRewriteConfig(
            ResponseBodyRewriteConfig(
                isEnabled: true,
                rules: [
                    ResponseBodyRewriteRule(
                        urlPattern: testURLString,
                        responseBody: #"{"mock":true}"#,
                        responseStatusCode: 201
                    )
                ]
            )
        )

        let client = RecordingURLProtocolClient()
        let start = CFAbsoluteTimeGetCurrent()
        let proto = startProtocol(for: try makeRequest(), client: client)
        let elapsed = CFAbsoluteTimeGetCurrent() - start
        proto.stopLoading()
        await Task.yield()

        XCTAssertLessThan(elapsed, 0.25)
        XCTAssertTrue(client.httpStatusCodes.isEmpty)
        XCTAssertTrue(client.combinedDataString.isEmpty)
        XCTAssertEqual(client.didFinishLoadingCount, 0)
    }

    func testDisabledBreakpointRuleDoesNotBypassInjectionPipeline() throws {
        enableBreakpoints(rules: [
            NetworkBreakpointRule(
                urlPattern: testURLString,
                isEnabled: false,
                breakOnRequest: false,
                breakOnResponse: true
            )
        ])
        NetworkInjectionManager.shared.setRewriteShortCircuitEnabled(true)
        NetworkInjectionManager.shared.setRewriteConfig(
            ResponseBodyRewriteConfig(
                isEnabled: true,
                rules: [
                    ResponseBodyRewriteRule(
                        urlPattern: testURLString,
                        responseBody: #"{"mock":true}"#,
                        responseStatusCode: 201
                    )
                ]
            )
        )

        let client = RecordingURLProtocolClient()
        _ = startProtocol(for: try makeRequest(), client: client)

        XCTAssertEqual(client.httpStatusCodes, [201])
        XCTAssertEqual(client.combinedDataString, #"{"mock":true}"#)
        XCTAssertEqual(client.didFinishLoadingCount, 1)
    }

    // MARK: - Settings UI Documentation

    func testInjectionSettingsFooterDocumentsBreakpointPrecedence() throws {
        enableBreakpoints(rules: [])

        let settingsController = NetworkInjectionSettingsController()
        let breakpointSection = settingsController.numberOfSections(in: settingsController.tableView) - 1
        let footer = try XCTUnwrap(
            settingsController.tableView(
                settingsController.tableView,
                titleForFooterInSection: breakpointSection
            )
        )

        XCTAssertTrue(footer.localizedCaseInsensitiveContains("precedence"))
        XCTAssertTrue(footer.localizedCaseInsensitiveContains("delay"))
        XCTAssertTrue(footer.localizedCaseInsensitiveContains("failure"))
        XCTAssertTrue(footer.localizedCaseInsensitiveContains("rewrite"))
    }

    // MARK: - Helpers

    private func drainPendingMainActorTasks() async {
        // First turn drains direct @MainActor report/cancellation tasks queued by stopLoading();
        // second turn drains follow-up @MainActor cleanup enqueued by session cancellation.
        await flushMainQueueTurn()
        await flushMainQueueTurn()
    }

    private func flushMainQueueTurn() async {
        await Task.yield()
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async {
                continuation.resume()
            }
        }
    }

    private func resetToCleanState() {
        FeatureHandling.enabledBetaFeatures = []
        NetworkBreakpointManager.shared.setBetaEnabled(false)
        NetworkBreakpointManager.shared.setRules([])

        let injection = NetworkInjectionManager.shared
        injection.setDelayConfig(RequestDelayConfig())
        injection.setFailureConfig(NetworkFailureConfig())
        injection.setRewriteConfig(ResponseBodyRewriteConfig())
        injection.setRewriteShortCircuitEnabled(true)
        injection.setRewriteMultipleMatchEnabled(false)
    }

    private func enableBreakpoints(rules: [NetworkBreakpointRule]) {
        FeatureHandling.enabledBetaFeatures = [.networkBreakpoints]
        NetworkBreakpointManager.shared.setBetaEnabled(true)
        NetworkBreakpointManager.shared.setRules(rules)
        NetworkBreakpointManager.shared.isGlobalEnabled = true
    }

    private func makeRequest() throws -> URLRequest {
        let url = try XCTUnwrap(URL(string: testURLString))
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        return request
    }

    @discardableResult
    private func startProtocol(
        for request: URLRequest,
        client: RecordingURLProtocolClient
    ) -> CustomHTTPProtocol {
        let proto = CustomHTTPProtocol(request: request, cachedResponse: nil, client: client)
        activeProtocols.append(proto)
        proto.startLoading()
        return proto
    }
}

// MARK: - Recording URLProtocolClient

private final class RecordingURLProtocolClient: NSObject, URLProtocolClient, @unchecked Sendable {
    private let lock = NSLock()
    private var _receivedResponses: [URLResponse] = []
    private var _loadedData: [Data] = []
    private var _didFinishLoadingCount = 0
    private var _failedErrors: [Error] = []

    var httpStatusCodes: [Int] {
        lock.withLock {
            _receivedResponses.compactMap { ($0 as? HTTPURLResponse)?.statusCode }
        }
    }

    var combinedDataString: String {
        lock.withLock {
            let combined = _loadedData.reduce(into: Data()) { $0.append($1) }
            return String(data: combined, encoding: .utf8) ?? ""
        }
    }

    var didFinishLoadingCount: Int {
        lock.withLock { _didFinishLoadingCount }
    }

    var failedErrorCodes: [Int] {
        lock.withLock { _failedErrors.map { ($0 as NSError).code } }
    }

    func urlProtocol(
        _: URLProtocol,
        wasRedirectedTo _: URLRequest,
        redirectResponse _: URLResponse
    ) {}

    func urlProtocol(
        _: URLProtocol,
        cachedResponseIsValid _: CachedURLResponse
    ) {}

    func urlProtocol(
        _: URLProtocol,
        didReceive response: URLResponse,
        cacheStoragePolicy _: URLCache.StoragePolicy
    ) {
        lock.withLock { _receivedResponses.append(response) }
    }

    func urlProtocol(_: URLProtocol, didLoad data: Data) {
        lock.withLock { _loadedData.append(data) }
    }

    func urlProtocolDidFinishLoading(_: URLProtocol) {
        lock.withLock { _didFinishLoadingCount += 1 }
    }

    func urlProtocol(_: URLProtocol, didFailWithError error: Error) {
        lock.withLock { _failedErrors.append(error) }
    }

    func urlProtocol(_: URLProtocol, didReceive _: URLAuthenticationChallenge) {}

    func urlProtocol(_: URLProtocol, didCancel _: URLAuthenticationChallenge) {}
}
