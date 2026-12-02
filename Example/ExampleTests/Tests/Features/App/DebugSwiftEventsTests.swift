//
//  DebugSwiftEventsTests.swift
//  DebugSwift
//
//  Created by DebugSwift on 2026.
//

import XCTest
@testable import DebugSwift

final class DebugSwiftEventsTests: XCTestCase {

    private let subscriber = EventBusSubscriber.shared
    private var received: [DebugEvent] = []
    private let receivedLock = NSLock()

    override func setUp() {
        super.setUp()
        subscriber.unsubscribeAll()
        subscriber.bus.clear()
        DebugSwift.Events.isEnabled = true
        received = []
        subscriber.subscribe { [weak self] event in
            guard let self else { return }
            receivedLock.lock()
            received.append(event)
            receivedLock.unlock()
        }
    }

    override func tearDown() {
        subscriber.unsubscribeAll()
        subscriber.bus.clear()
        DebugSwift.Events.isEnabled = true
        super.tearDown()
    }

    // MARK: - DebugEvent: source compatibility

    func testDebugEvent_legacyInit_defaultsNewFieldsToEmpty() {
        // Given / When
        let event = DebugEvent(timestamp: Date(), domain: .app, summary: "Legacy")

        // Then
        XCTAssertNil(event.title)
        XCTAssertNil(event.source)
        XCTAssertTrue(event.properties.isEmpty)
        XCTAssertEqual(event.summary, "Legacy")
    }

    func testDebugEvent_newInit_storesOptionalFields() {
        // Given / When
        let event = DebugEvent(
            timestamp: Date(),
            domain: .analytics,
            summary: "S · n",
            title: "n",
            source: "S",
            properties: ["k": "v"]
        )

        // Then
        XCTAssertEqual(event.title, "n")
        XCTAssertEqual(event.source, "S")
        XCTAssertEqual(event.properties, ["k": "v"])
    }

    // MARK: - Events.log: publishing

    func testLog_publishesOneAnalyticsEvent() {
        // When
        DebugSwift.Events.log(name: "purchase_completed", source: "Firebase", properties: ["item_id": "sku_42"])

        // Then
        XCTAssertEqual(subscriber.bus.events.count, 1)
        let event = subscriber.bus.events[0]
        XCTAssertEqual(event.domain, .analytics)
        XCTAssertEqual(event.title, "purchase_completed")
        XCTAssertEqual(event.source, "Firebase")
        XCTAssertEqual(event.summary, "Firebase · purchase_completed")
        XCTAssertEqual(event.properties, ["item_id": "sku_42"])
    }

    func testLog_withoutSource_usesNameAsSummary() {
        // When
        DebugSwift.Events.log(name: "app_open")

        // Then
        XCTAssertEqual(subscriber.bus.events.first?.summary, "app_open")
        XCTAssertNil(subscriber.bus.events.first?.source)
    }

    func testLog_notifiesListeners() {
        // When
        DebugSwift.Events.log(name: "tap", source: "Test")

        // Then
        XCTAssertEqual(received.count, 1)
        XCTAssertEqual(received.first?.title, "tap")
    }

    // MARK: - Events.log: property stringification

    func testLog_stringifiesValues() {
        // When
        DebugSwift.Events.log(
            name: "e",
            source: "S",
            properties: [
                "string": "text",
                "int": 3,
                "double": 9.99,
                "bool_true": true,
                "bool_false": false,
                "null": NSNull(),
                "nil": Optional<Int>.none as Any
            ]
        )

        // Then
        let props = subscriber.bus.events.first?.properties
        XCTAssertEqual(props?["string"], "text")
        XCTAssertEqual(props?["int"], "3")
        XCTAssertEqual(props?["double"], "9.99")
        XCTAssertEqual(props?["bool_true"], "true")
        XCTAssertEqual(props?["bool_false"], "false")
        XCTAssertEqual(props?["null"], "null")
        XCTAssertEqual(props?["nil"], "null")
    }

    func testLog_nestedDictionary_isSortedJSON() {
        // When
        DebugSwift.Events.log(
            name: "e",
            source: "S",
            properties: ["nested": ["b": 2, "a": ["x": 1]] as [String: Any]]
        )

        // Then
        XCTAssertEqual(subscriber.bus.events.first?.properties["nested"], #"{"a":{"x":1},"b":2}"#)
    }

    // MARK: - Events.log: isEnabled

    func testLog_whenDisabled_doesNothing() {
        // Given
        DebugSwift.Events.isEnabled = false

        // When
        DebugSwift.Events.log(name: "ignored", source: "S")

        // Then
        XCTAssertTrue(subscriber.bus.events.isEmpty)
        XCTAssertTrue(received.isEmpty)
    }

    // MARK: - Filtering and search

    func testFilter_byAnalyticsDomainAndTextSearch_findsEventByNameAndPropertyValue() {
        // Given
        DebugSwift.Events.log(name: "purchase_completed", source: "Firebase", properties: ["item_id": "sku_42"])
        subscriber.publish(DebugEvent(timestamp: Date(), domain: .app, summary: "App became active"))

        // Then
        XCTAssertEqual(subscriber.bus.filtered(by: .analytics).count, 1)
        XCTAssertEqual(subscriber.bus.filtered(by: "purchase").count, 1)
        // Property values are searchable too.
        XCTAssertEqual(subscriber.bus.filtered(by: "sku_42").count, 1)
        XCTAssertEqual(subscriber.bus.filtered(by: "sku_42").first?.domain, .analytics)
    }

    // MARK: - Concurrency

    func testLog_concurrentCalls_keepEveryEvent() {
        // Given
        let total = 500
        let done = expectation(description: "all logged")
        done.expectedFulfillmentCount = total

        // When
        for index in 0..<total {
            DispatchQueue.global().async {
                DebugSwift.Events.log(name: "event_\(index)", source: "S", properties: ["i": index])
                done.fulfill()
            }
        }
        wait(for: [done], timeout: 10)

        // Then — listeners are notified on main, so drain it before counting.
        let drained = expectation(description: "main drained")
        DispatchQueue.main.async { drained.fulfill() }
        wait(for: [drained], timeout: 5)

        XCTAssertEqual(subscriber.bus.events.count, total)
        receivedLock.lock()
        XCTAssertEqual(received.count, total)
        receivedLock.unlock()
    }

    func testPublish_fromBackgroundQueue_notifiesListenersOnMain() {
        // Given
        let notified = expectation(description: "listener on main")
        subscriber.unsubscribeAll()
        subscriber.subscribe { _ in
            XCTAssertTrue(Thread.isMainThread)
            notified.fulfill()
        }

        // When
        DispatchQueue.global().async {
            DebugSwift.Events.log(name: "bg", source: "S")
        }

        // Then
        wait(for: [notified], timeout: 5)
    }
}
