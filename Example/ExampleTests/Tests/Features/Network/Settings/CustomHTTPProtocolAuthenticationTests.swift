//
//  NetworkAuthenticationChallengeHandlerTests.swift
//  ExampleTests
//
//  Created by Giovanna Micher on 08/12/26.
//

@testable import DebugSwift
import Foundation
import XCTest

final class CustomHTTPProtocolAuthenticationTests: XCTestCase {
    private var recorder: Recorder!
    // The registry stores delegates weakly, so this test retains its delegate for the duration of each case.
    // swiftlint:disable:next weak_delegate
    private var delegate: RecordingDelegate!
    private var loadingProtocol: CustomHTTPProtocol?

    override func setUp() {
        super.setUp()
        recorder = Recorder()
        delegate = RecordingDelegate(recorder: recorder)
    }

    override func tearDown() {
        loadingProtocol = nil
        delegate = nil
        DebugSwift.Network.shared.authenticationChallengeHandler = nil
        URLSessionDelegateRegistry.shared.cleanup()
        super.tearDown()
    }

    // MARK: - Return value

    func testHandlerReturningTrueAnswersChallengeAndSkipsDelegate() {
        URLSessionDelegateRegistry.shared.register(delegate: delegate)
        setHandler(handles: true)

        sendSessionChallenge(to: startProtocol())

        XCTAssertEqual(recorder.calls, ["handler"])
        XCTAssertEqual(recorder.dispositions, [.useCredential])
    }

    func testHandlerReturningFalseContinuesWithRegisteredDelegate() {
        URLSessionDelegateRegistry.shared.register(delegate: delegate)
        setHandler(handles: false)

        sendSessionChallenge(to: startProtocol())

        XCTAssertEqual(recorder.calls, ["handler", "delegate"])
        XCTAssertEqual(recorder.dispositions, [.cancelAuthenticationChallenge])
    }

    func testHandlerReturningFalsePerformsDefaultHandling() {
        setHandler(handles: false)

        sendSessionChallenge(to: startProtocol())

        XCTAssertEqual(recorder.calls, ["handler"])
        XCTAssertEqual(recorder.dispositions, [.performDefaultHandling])
    }

    func testWithoutHandlerForwardsToRegisteredDelegate() {
        URLSessionDelegateRegistry.shared.register(delegate: delegate)

        sendSessionChallenge(to: startProtocol())

        XCTAssertEqual(recorder.calls, ["delegate"])
        XCTAssertEqual(recorder.dispositions, [.cancelAuthenticationChallenge])
    }

    // MARK: - Global property

    func testAssigningHandlerAgainReplacesThePreviousOne() {
        setHandler(named: "first", handles: true)
        setHandler(named: "second", handles: true)

        sendSessionChallenge(to: startProtocol())

        XCTAssertEqual(recorder.calls, ["second"])
        XCTAssertEqual(recorder.dispositions, [.useCredential])
    }

    func testHandlerIsCalledForEveryChallenge() {
        setHandler(handles: true)
        let urlProtocol = startProtocol()

        sendSessionChallenge(to: urlProtocol)
        sendSessionChallenge(to: urlProtocol)

        XCTAssertEqual(recorder.calls, ["handler", "handler"])
        XCTAssertEqual(recorder.dispositions, [.useCredential, .useCredential])
    }

    // MARK: - Helpers

    /// A handler that answers with `.useCredential` when `handles` is true, and declines otherwise
    private func setHandler(named name: String = "handler", handles: Bool) {
        let capturedRecorder: Recorder = recorder
        DebugSwift.Network.shared.authenticationChallengeHandler = { _, completion in
            capturedRecorder.calls.append(name)
            if handles { completion(.useCredential, nil) }
            return handles
        }
    }

    /// Challenges are only processed after loading starts. Register delegates before calling this.
    private func startProtocol() -> CustomHTTPProtocol {
        let request = URLRequest(url: URL(string: "https://localhost:1/")!)
        let urlProtocol = CustomHTTPProtocol(request: request, cachedResponse: nil, client: nil)
        urlProtocol.startLoading()
        loadingProtocol = urlProtocol
        return urlProtocol
    }

    private func sendSessionChallenge(to urlProtocol: CustomHTTPProtocol) {
        let capturedRecorder: Recorder = recorder
        urlProtocol.urlSession(.shared, didReceive: makeChallenge()) { disposition, _ in
            capturedRecorder.dispositions.append(disposition)
        }
    }

    private func makeChallenge() -> URLAuthenticationChallenge {
        URLAuthenticationChallenge(
            protectionSpace: URLProtectionSpace(
                host: "example.com",
                port: 443,
                protocol: "https",
                realm: nil,
                authenticationMethod: NSURLAuthenticationMethodClientCertificate
            ),
            proposedCredential: nil,
            previousFailureCount: 0,
            failureResponse: nil,
            error: nil,
            sender: ChallengeSender()
        )
    }
}

// MARK: - Mock Classes

/// Everything here runs synchronously on the test thread
private final class Recorder: @unchecked Sendable {
    var calls: [String] = []
    var dispositions: [URLSession.AuthChallengeDisposition] = []
}

/// Answers with `.cancelAuthenticationChallenge`, so its answer can't be mistaken for the default one
private final class RecordingDelegate: NSObject, URLSessionDelegate {
    private let recorder: Recorder

    init(recorder: Recorder) {
        self.recorder = recorder
    }

    func urlSession(
        _: URLSession,
        didReceive _: URLAuthenticationChallenge,
        completionHandler: @Sendable (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        recorder.calls.append("delegate")
        completionHandler(.cancelAuthenticationChallenge, nil)
    }
}

private final class ChallengeSender: NSObject, URLAuthenticationChallengeSender {
    func use(_: URLCredential, for _: URLAuthenticationChallenge) {
        // The test sender does not need to act on credentials.
    }

    func continueWithoutCredential(for _: URLAuthenticationChallenge) {
        // The test sender does not need to act on credentials.
    }

    func cancel(_: URLAuthenticationChallenge) {
        // Cancellation is only recorded through the challenge disposition.
    }
}
