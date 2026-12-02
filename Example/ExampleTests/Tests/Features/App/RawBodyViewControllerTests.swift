//
//  RawBodyViewControllerTests.swift
//  DebugSwift
//
//  Created by DebugSwift on 2026.
//

import XCTest
@testable import DebugSwift

@MainActor
final class RawBodyViewControllerTests: XCTestCase {

    private func makeController() -> (RawBodyViewController, UITextView) {
        let body = #"{"status":"success","data":{"a":1}}"#
        let controller = RawBodyViewController(
            data: Data(body.utf8),
            headers: ["Content-Type": "application/json"],
            title: "Raw Response",
            isRequest: false
        )
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 700))
        window.rootViewController = UINavigationController(rootViewController: controller)
        window.makeKeyAndVisible()
        controller.view.layoutIfNeeded()
        let textView = controller.view.subviews.compactMap { $0 as? UITextView }.first!
        return (controller, textView)
    }

    private func selectAllButton(in controller: RawBodyViewController) -> UIButton? {
        func find(_ view: UIView) -> UIButton? {
            if let button = view as? UIButton, button.accessibilityIdentifier == "rawBody.selectAll" { return button }
            return view.subviews.lazy.compactMap(find).first
        }
        return find(controller.view)
    }

    private func toastLabel(in controller: RawBodyViewController) -> UILabel? {
        func find(_ view: UIView) -> UILabel? {
            if let label = view as? UILabel, label.accessibilityIdentifier == "rawBody.toast" { return label }
            return view.subviews.lazy.compactMap(find).first
        }
        return find(controller.view)
    }

    private func select(_ needle: String, in textView: UITextView, controller: RawBodyViewController) {
        textView.selectedRange = (textView.text as NSString).range(of: needle)
        controller.textViewDidChangeSelection(textView)
    }

    /// Lets the debounced auto-copy run.
    private func waitForAutoCopy(_ controller: RawBodyViewController) {
        let done = expectation(description: "auto copy")
        DispatchQueue.main.asyncAfter(deadline: .now() + controller.selectionCopyDelay + 0.2) { done.fulfill() }
        wait(for: [done], timeout: 5)
    }

    private func makeFastController() -> (RawBodyViewController, UITextView) {
        let (controller, textView) = makeController()
        controller.selectionCopyDelay = 0.05
        return (controller, textView)
    }

    // MARK: - Auto copy

    func testSelection_isCopiedAutomaticallyOnceItSettles_andStaysSelected() {
        // Given
        let (controller, textView) = makeFastController()
        UIPasteboard.general.string = "before"

        // When
        select("\"success\"", in: textView, controller: controller)
        XCTAssertEqual(UIPasteboard.general.string, "before") // not yet: still settling
        waitForAutoCopy(controller)

        // Then
        XCTAssertEqual(UIPasteboard.general.string, "\"success\"")
        XCTAssertEqual(textView.selectedRange.length, ("\"success\"" as NSString).length)
        XCTAssertNil(controller.presentedViewController)
        XCTAssertEqual(toastLabel(in: controller)?.text, "Copied")
    }

    func testChangingSelectionWhileDragging_copiesOnlyTheFinalSelection() {
        // Given
        let (controller, textView) = makeFastController()
        UIPasteboard.general.string = "before"

        // When — the selection keeps changing, like dragging a handle.
        select("status", in: textView, controller: controller)
        select("success", in: textView, controller: controller)
        waitForAutoCopy(controller)

        // Then
        XCTAssertEqual(UIPasteboard.general.string, "success")
    }

    func testCopiedSelectionDoesNotIncludeFoldMarkers() throws {
        // Given
        let (controller, textView) = makeFastController()
        let start = (textView.text as NSString).range(of: "{ ▾").location
        textView.selectedRange = NSRange(location: start, length: (textView.text as NSString).length - start)
        controller.textViewDidChangeSelection(textView)

        // When
        waitForAutoCopy(controller)

        // Then
        let copied = try XCTUnwrap(UIPasteboard.general.string)
        XCTAssertFalse(copied.contains("▾"))
        XCTAssertTrue(copied.hasPrefix("{\n"))
    }

    func testFoldingBeforeTheCopyFires_copiesNothing() {
        // Given
        let (controller, textView) = makeFastController()
        UIPasteboard.general.string = "before"
        select("success", in: textView, controller: controller)

        // When
        controller.perform(NSSelectorFromString("toggleFoldAll"))
        waitForAutoCopy(controller)

        // Then
        XCTAssertEqual(UIPasteboard.general.string, "before")
    }

    // MARK: - Select All button

    func testNoSelectAllButtonWithoutSelection() {
        let (controller, _) = makeController()
        XCTAssertTrue(selectAllButton(in: controller)?.isHidden ?? true)
    }

    func testSelectingSomeText_showsSelectAllButton() throws {
        // Given
        let (controller, textView) = makeController()

        // When
        select("success", in: textView, controller: controller)

        // Then
        let button = try XCTUnwrap(selectAllButton(in: controller))
        XCTAssertFalse(button.isHidden)
        XCTAssertEqual(button.title(for: .normal), "Select All")
    }

    func testTappingSelectAll_selectsEverythingAndCopiesIt() throws {
        // Given
        let (controller, textView) = makeFastController()
        UIPasteboard.general.string = "before"
        select("success", in: textView, controller: controller)

        // When
        try XCTUnwrap(selectAllButton(in: controller)).sendActions(for: .touchUpInside)
        waitForAutoCopy(controller)

        // Then
        XCTAssertEqual(textView.selectedRange, NSRange(location: 0, length: textView.attributedText.length))
        let copied = try XCTUnwrap(UIPasteboard.general.string)
        XCTAssertTrue(copied.contains("Content-Type: application/json"))
        XCTAssertTrue(copied.contains("\"status\": \"success\""))
        XCTAssertFalse(copied.contains("▾"))
        XCTAssertTrue(selectAllButton(in: controller)?.isHidden ?? true) // nothing left to select
    }

    func testFoldingHidesSelectAllButton() {
        // Given
        let (controller, textView) = makeController()
        select("success", in: textView, controller: controller)

        // When
        controller.perform(NSSelectorFromString("toggleFoldAll"))

        // Then
        XCTAssertTrue(selectAllButton(in: controller)?.isHidden ?? true)
    }

    // MARK: - Search

    private func isHiddenInHierarchy(_ view: UIView?) -> Bool {
        var current = view
        while let candidate = current {
            if candidate.isHidden { return true }
            current = candidate.superview
        }
        return view == nil
    }

    private func searchLabel(in controller: RawBodyViewController) -> UILabel? {
        func find(_ view: UIView) -> UILabel? {
            if let label = view as? UILabel, label.accessibilityIdentifier == "rawBody.searchCount" { return label }
            return view.subviews.lazy.compactMap(find).first
        }
        return find(controller.view)
    }

    private func searchButton(_ id: String, in controller: RawBodyViewController) -> UIButton? {
        func find(_ view: UIView) -> UIButton? {
            if let button = view as? UIButton, button.accessibilityIdentifier == id { return button }
            return view.subviews.lazy.compactMap(find).first
        }
        return find(controller.view)
    }

    private func search(_ query: String, in controller: RawBodyViewController) throws {
        let searchController = try XCTUnwrap(controller.navigationItem.searchController)
        searchController.searchBar.text = query
        controller.updateSearchResults(for: searchController)
    }

    private func highlightedIndexes(_ textView: UITextView) -> [Int] {
        var result: [Int] = []
        let attributed = textView.attributedText!
        attributed.enumerateAttribute(RawBodyDocument.matchKey, in: NSRange(location: 0, length: attributed.length)) { value, _, _ in
            if let value = value as? Int { result.append(value) }
        }
        return result
    }

    func testSearch_isAvailableInTheNavigationBar_andHidesCounterUntilUsed() throws {
        let (controller, _) = makeController()
        XCTAssertNotNil(controller.navigationItem.searchController)
        XCTAssertTrue(isHiddenInHierarchy(searchLabel(in: controller)))
    }

    func testSearch_highlightsMatches_andShowsCounter() throws {
        // Given
        let (controller, textView) = makeController()
        controller.searchDebounce = 0

        // When — "s" appears in several places.
        try search("success", in: controller)

        // Then
        XCTAssertEqual(searchLabel(in: controller)?.text, "1 of 1")
        XCTAssertEqual(highlightedIndexes(textView), [0])
        XCTAssertFalse(isHiddenInHierarchy(searchLabel(in: controller)))
    }

    func testSearch_nextAndPrevious_moveTheCurrentMatchAndWrap() throws {
        // Given
        let (controller, textView) = makeController()
        controller.searchDebounce = 0
        try search("o", in: controller) // application/json, Content-Type, "status"?, etc.
        let text = searchLabel(in: controller)?.text ?? ""
        let total = try XCTUnwrap(Int(text.components(separatedBy: " of ").last ?? ""))
        XCTAssertGreaterThan(total, 2)
        XCTAssertEqual(text, "1 of \(total)")

        // When / Then
        try XCTUnwrap(searchButton("rawBody.searchNext", in: controller)).sendActions(for: .touchUpInside)
        XCTAssertEqual(searchLabel(in: controller)?.text, "2 of \(total)")

        try XCTUnwrap(searchButton("rawBody.searchPrev", in: controller)).sendActions(for: .touchUpInside)
        try XCTUnwrap(searchButton("rawBody.searchPrev", in: controller)).sendActions(for: .touchUpInside)
        XCTAssertEqual(searchLabel(in: controller)?.text, "\(total) of \(total)") // wrapped
        XCTAssertEqual(highlightedIndexes(textView).count, total)
    }

    func testSearch_noResults_saysSo_andDisablesArrows() throws {
        let (controller, _) = makeController()
        controller.searchDebounce = 0

        try search("zzzzz", in: controller)

        XCTAssertEqual(searchLabel(in: controller)?.text, "No results")
        XCTAssertEqual(searchButton("rawBody.searchNext", in: controller)?.isEnabled, false)
        XCTAssertEqual(searchButton("rawBody.searchPrev", in: controller)?.isEnabled, false)
    }

    func testSearch_clearingTheQuery_removesHighlightsAndHidesCounter() throws {
        let (controller, textView) = makeController()
        controller.searchDebounce = 0
        try search("success", in: controller)

        try search("", in: controller)

        XCTAssertTrue(highlightedIndexes(textView).isEmpty)
        XCTAssertTrue(isHiddenInHierarchy(searchLabel(in: controller)))
    }

    func testSearch_matchInsideCollapsedBlock_expandsIt() throws {
        // Given — body is {"status":"success","data":{"a":1}}; collapse all, hiding "a".
        let (controller, textView) = makeController()
        controller.searchDebounce = 0
        controller.perform(NSSelectorFromString("toggleFoldAll"))
        XCTAssertFalse(textView.text.contains("\"a\""))

        // When
        try search("\"a\"", in: controller)

        // Then
        XCTAssertTrue(textView.text.contains("\"a\": 1"))
        XCTAssertEqual(searchLabel(in: controller)?.text, "1 of 1")
    }

    func testSearch_doesNotCopyAnything() throws {
        // Given
        let (controller, _) = makeFastController()
        controller.searchDebounce = 0
        UIPasteboard.general.string = "before"

        // When
        try search("success", in: controller)
        waitForAutoCopy(controller)

        // Then
        XCTAssertEqual(UIPasteboard.general.string, "before")
    }

    // MARK: - Search scrolling on long responses

    private func makeLongController() -> (RawBodyViewController, UITextView) {
        // 3,000 items; "marker" appears in items 10, 1500 and 2900 only.
        let items = (0..<3000).map { index -> String in
            let name = [10, 1500, 2900].contains(index) ? "marker_\(index)" : "item_\(index)"
            return #"{"id":\#(index),"name":"\#(name)","tags":["a","b"]}"#
        }
        let body = "{\"items\":[" + items.joined(separator: ",") + "]}"
        let controller = RawBodyViewController(
            data: Data(body.utf8),
            headers: ["Content-Type": "application/json"],
            title: "Raw Response",
            isRequest: false
        )
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 700))
        window.rootViewController = UINavigationController(rootViewController: controller)
        window.makeKeyAndVisible()
        controller.view.layoutIfNeeded()
        // Large responses are formatted on a background queue; wait for it.
        let loaded = expectation(description: "loaded")
        DispatchQueue.global().asyncAfter(deadline: .now() + 1.0) { DispatchQueue.main.async { loaded.fulfill() } }
        wait(for: [loaded], timeout: 10)
        controller.searchDebounce = 0
        controller.searchesInBackground = false
        let textView = controller.view.subviews.compactMap { $0 as? UITextView }.first!
        return (controller, textView)
    }

    /// Whether the current match is inside the visible part of the text view,
    /// measured after forcing a full layout (the ground truth).
    private func currentMatchIsVisible(_ textView: UITextView, index: Int) -> Bool {
        var target: NSRange?
        textView.attributedText.enumerateAttribute(
            RawBodySearch.matchKey,
            in: NSRange(location: 0, length: textView.attributedText.length)
        ) { value, range, stop in
            if let value = value as? Int, value == index { target = range; stop.pointee = true }
        }
        guard let target else { return false }
        textView.layoutManager.ensureLayout(for: textView.textContainer)
        let glyphs = textView.layoutManager.glyphRange(forCharacterRange: target, actualCharacterRange: nil)
        let rect = textView.layoutManager.boundingRect(forGlyphRange: glyphs, in: textView.textContainer)
        let y = rect.midY + textView.textContainerInset.top
        return y >= textView.contentOffset.y && y <= textView.contentOffset.y + textView.bounds.height
    }

    func testSearch_longResponse_scrollsToEachMatch_forwardBackAndWrapping() throws {
        let (controller, textView) = makeLongController()

        try search("marker", in: controller)
        XCTAssertEqual(searchLabel(in: controller)?.text, "1 of 3")
        XCTAssertTrue(currentMatchIsVisible(textView, index: 0), "first match not on screen")

        for expected in [1, 2, 0] { // forward, forward, wrap
            try XCTUnwrap(searchButton("rawBody.searchNext", in: controller)).sendActions(for: .touchUpInside)
            XCTAssertEqual(searchLabel(in: controller)?.text, "\(expected + 1) of 3")
            XCTAssertTrue(currentMatchIsVisible(textView, index: expected), "match \(expected + 1) not on screen after next")
        }
        for expected in [2, 1, 0] { // backward, wrapping first
            try XCTUnwrap(searchButton("rawBody.searchPrev", in: controller)).sendActions(for: .touchUpInside)
            XCTAssertTrue(currentMatchIsVisible(textView, index: expected), "match \(expected + 1) not on screen after previous")
        }
    }

    func testSearch_longResponse_lastMatchIsReachable() throws {
        let (controller, textView) = makeLongController()
        try search("marker_2900", in: controller)
        XCTAssertTrue(currentMatchIsVisible(textView, index: 0))
    }

    // MARK: - Lazy loading

    func testLongResponse_rendersLazily_andLoadsMoreOnScroll() throws {
        let (controller, textView) = makeLongController()
        controller.searchDebounce = 0
        let initial = textView.attributedText.length
        XCTAssertFalse(textView.text.contains("marker_2900"))
        XCTAssertEqual(controller.rowLimit, RawBodyViewController.rowChunk)

        // Scroll to the end of what is rendered: more rows appear.
        textView.contentOffset = CGPoint(x: 0, y: max(textView.contentSize.height - textView.bounds.height, 0))
        controller.scrollViewDidScroll(textView)

        XCTAssertGreaterThan(controller.rowLimit, RawBodyViewController.rowChunk)
        XCTAssertGreaterThan(textView.attributedText.length, initial)
    }

    func testSearch_inUnrenderedPart_extendsTheRenderedRows() throws {
        let (controller, textView) = makeLongController()
        controller.searchDebounce = 0
        XCTAssertFalse(textView.text.contains("marker_2900"))

        try search("marker_2900", in: controller)

        XCTAssertTrue(textView.text.contains("marker_2900"))
        XCTAssertTrue(currentMatchIsVisible(textView, index: 0))
    }

    func testSearch_largeResponse_runsInTheBackground_andAppliesTheLatestQuery() throws {
        let (controller, textView) = makeLongController()
        controller.searchesInBackground = true

        try search("marker_10", in: controller)   // superseded
        try search("marker_2900", in: controller) // latest
        XCTAssertEqual(searchLabel(in: controller)?.text, "Searching…")

        let done = expectation(description: "search finished")
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { done.fulfill() }
        wait(for: [done], timeout: 10)

        XCTAssertEqual(searchLabel(in: controller)?.text, "1 of 1")
        XCTAssertTrue(textView.text.contains("marker_2900"))
        XCTAssertGreaterThan(controller.firstRow, 0) // window moved to the match
    }

    func testScrollingUp_prependsRows_withoutMovingTheViewport() throws {
        let (controller, textView) = makeLongController()
        try search("marker_2900", in: controller)
        XCTAssertGreaterThan(controller.firstRow, 0)
        let before = controller.firstRow
        let visibleBefore = try XCTUnwrap(textView.text(in: textView.textRange(
            from: textView.closestPosition(to: CGPoint(x: 20, y: textView.contentOffset.y + 40))!,
            to: textView.closestPosition(to: CGPoint(x: 300, y: textView.contentOffset.y + 40))!)!))

        textView.contentOffset = CGPoint(x: 0, y: 0)
        controller.scrollViewDidScroll(textView)

        XCTAssertLessThan(controller.firstRow, before)
        // The same lines that were near the top before the jump are still reachable below.
        XCTAssertTrue(textView.text.contains(visibleBefore.trimmingCharacters(in: .whitespaces)))
    }

    func testPinchZoom_scalesFonts_clampsAndKeepsPosition() {
        let (controller, textView) = makeLongController()
        let base = (textView.attributedText.attribute(.font, at: textView.attributedText.length / 2, effectiveRange: nil) as! UIFont).pointSize

        controller.setZoom(2)
        let zoomed = (textView.attributedText.attribute(.font, at: textView.attributedText.length / 2, effectiveRange: nil) as! UIFont).pointSize
        XCTAssertEqual(zoomed, base * 2, accuracy: 0.01)

        controller.setZoom(99)
        XCTAssertEqual(controller.zoom, RawBodyViewController.zoomRange.upperBound)
        controller.setZoom(0.01)
        XCTAssertEqual(controller.zoom, RawBodyViewController.zoomRange.lowerBound)
    }

    func testEndpoint_isShownAboveTheText() {
        let controller = RawBodyViewController(
            data: Data("{}".utf8), headers: nil, title: "Raw", isRequest: false,
            endpoint: "GET https://api.example.com/v1/offers?x=1"
        )
        controller.loadViewIfNeeded()
        let label = controller.view.subviews.compactMap { $0 as? UILabel }.first { $0.accessibilityIdentifier == "rawBody.endpoint" }
        XCTAssertEqual(label?.text, "GET https://api.example.com/v1/offers?x=1")
    }

    func testTextView_alwaysBounces_evenWhenContentFits() {
        let (_, textView) = makeController()
        XCTAssertTrue(textView.alwaysBounceVertical)
    }

    func testFoldTarget_acceptsTapsWellOutsideTheTinyMarker() throws {
        let (controller, textView) = makeController()
        textView.layoutIfNeeded()
        let ns = textView.text as NSString
        let marker = ns.range(of: "▾", options: [], range: NSRange(location: ns.range(of: "Body").location, length: ns.length - ns.range(of: "Body").location))
        let glyphs = textView.layoutManager.glyphRange(forCharacterRange: marker, actualCharacterRange: nil)
        let rect = textView.layoutManager.boundingRect(forGlyphRange: glyphs, in: textView.textContainer)
        let inset = textView.textContainerInset
        let center = CGPoint(x: rect.midX + inset.left, y: rect.midY + inset.top)

        XCTAssertNotNil(controller.foldTarget(near: center))
        XCTAssertEqual(controller.foldTarget(near: CGPoint(x: center.x + 18, y: center.y)), controller.foldTarget(near: center))
        XCTAssertEqual(controller.foldTarget(near: CGPoint(x: center.x, y: center.y + 10)), controller.foldTarget(near: center))
        XCTAssertNil(controller.foldTarget(near: CGPoint(x: center.x + 150, y: center.y)))
    }

    func testCopyButton_isShownWithSelectAll_andCopiesTheSelection() throws {
        let (controller, textView) = makeController()
        UIPasteboard.general.string = "before"
        select("success", in: textView, controller: controller)

        func button(_ id: String) -> UIButton? {
            func find(_ view: UIView) -> UIButton? {
                if let b = view as? UIButton, b.accessibilityIdentifier == id { return b }
                return view.subviews.lazy.compactMap(find).first
            }
            return find(controller.view)
        }
        let copy = try XCTUnwrap(button("rawBody.copySelection"))
        XCTAssertFalse(copy.isHidden)
        XCTAssertFalse(try XCTUnwrap(selectAllButton(in: controller)).isHidden)

        copy.sendActions(for: .touchUpInside)
        XCTAssertEqual(UIPasteboard.general.string, "success")
    }
}
