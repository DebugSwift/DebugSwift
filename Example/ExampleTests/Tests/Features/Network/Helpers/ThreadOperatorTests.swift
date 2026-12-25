@testable import DebugSwift
import Foundation
import XCTest

final class ThreadOperatorTests: XCTestCase {
    func testDelegateCanEnqueueCallbacksBeforeLoadingThreadRunsThem() {
        let dispatcher = ThreadOperator()
        let loadingThread = Thread.current
        let callbacks = (1...3).map { expectation(description: "Callback \($0)") }
        let submitted = DispatchSemaphore(value: 0)

        DispatchQueue.global(qos: .userInteractive).async {
            for callback in callbacks {
                dispatcher.execute {
                    XCTAssertTrue(Thread.current === loadingThread)
                    callback.fulfill()
                }
            }
            submitted.signal()
        }

        // Do not pump the loading run loop until all three submissions have returned.
        XCTAssertEqual(submitted.wait(timeout: .now() + 2), .success)
        wait(for: callbacks, timeout: 2, enforceOrder: true)
    }

    func testStoppedLoadRejectsResponseAndRedirect() throws {
        let url = try XCTUnwrap(URL(string: "https://localhost:1/"))
        let request = URLRequest(url: url)
        let loader = CustomHTTPProtocol(request: request, cachedResponse: nil, client: nil)
        let task = URLSession.shared.dataTask(with: request)
        let redirect = try XCTUnwrap(HTTPURLResponse(url: url, statusCode: 302, httpVersion: nil, headerFields: nil))
        let responseDecision = expectation(description: "Cancel response")
        let redirectDecision = expectation(description: "Decline redirect")

        loader.startLoading()
        loader.stopLoading()
        loader.urlSession(.shared, dataTask: task, didReceive: redirect) { disposition in
            XCTAssertEqual(disposition, .cancel)
            responseDecision.fulfill()
        }
        loader.urlSession(.shared, task: task, willPerformHTTPRedirection: redirect, newRequest: request) { location in
            XCTAssertNil(location)
            redirectDecision.fulfill()
        }
        wait(for: [responseDecision, redirectDecision], timeout: 2)
    }
}
