//
//  ViewHelperTests.swift
//  DebugSwift
//
//  Created by Renogy_YX on 2026/11/4.
//

import SwiftUI
import UIKit
import XCTest
@testable import DebugSwift

/// Reproduces full-screen system containers using UIKit's public hit-testing behavior across iOS versions.
@MainActor
final class ViewHelperTests: XCTestCase {
    private func makeRoot() -> UIView {
        UIView(frame: CGRect(x: 0, y: 0, width: 320, height: 640))
    }

    private func addLabel(to view: UIView, frame: CGRect) -> UILabel {
        let label = UILabel(frame: frame)
        label.text = "Measurement target"
        view.addSubview(label)
        return label
    }

    func testFullScreenPassThroughContainerDoesNotMaskBusinessLabel() {
        let root = makeRoot()
        let label = addLabel(to: root, frame: CGRect(x: 20, y: 120, width: 120, height: 30))
        let overlay = PassThroughMeasurementTestView(frame: root.bounds)
        root.addSubview(overlay)

        let selected = ViewHelper.findSubviews(in: root, intersectingPoint: CGPoint(x: 40, y: 135))

        XCTAssertTrue(selected.first === label)
        XCTAssertFalse(selected.contains { $0 === overlay })
    }

    func testNestedPassThroughContainersDoNotMaskBusinessLabel() {
        let root = makeRoot()
        let label = addLabel(to: root, frame: CGRect(x: 20, y: 120, width: 120, height: 30))
        let container = PassThroughMeasurementTestView(frame: root.bounds)
        container.addSubview(PassThroughMeasurementTestView(frame: container.bounds))
        root.addSubview(container)

        XCTAssertTrue(ViewHelper.findSubviews(in: root, intersectingPoint: CGPoint(x: 40, y: 135)).first === label)
    }

    func testVisibleDecorationInsidePassThroughContainerRemainsInspectable() {
        let root = makeRoot()
        let overlay = PassThroughMeasurementTestView(frame: root.bounds)
        let label = addLabel(to: overlay, frame: CGRect(x: 20, y: 120, width: 120, height: 30))
        root.addSubview(overlay)

        let selected = ViewHelper.findSubviews(in: root, intersectingPoint: CGPoint(x: 40, y: 135))

        XCTAssertTrue(selected.first === label)
        XCTAssertFalse(selected.contains { $0 === overlay })
    }

    func testDisabledContainerAndLabelRemainInspectable() {
        let root = makeRoot()
        let container = UIView(frame: root.bounds)
        container.isUserInteractionEnabled = false
        root.addSubview(container)
        let label = addLabel(to: container, frame: CGRect(x: 20, y: 120, width: 120, height: 30))

        XCTAssertTrue(ViewHelper.findSubviews(in: root, intersectingPoint: CGPoint(x: 40, y: 135)).first === label)
    }

    func testInteractiveOverlayRemainsInFront() {
        let root = makeRoot()
        _ = addLabel(to: root, frame: root.bounds)
        let overlay = UIView(frame: root.bounds)
        let button = UIButton(frame: CGRect(x: 20, y: 120, width: 120, height: 30))
        overlay.addSubview(button)
        root.addSubview(overlay)

        XCTAssertTrue(ViewHelper.findSubviews(in: root, intersectingPoint: CGPoint(x: 40, y: 135)).first === button)
    }

    func testHiddenAndTransparentBranchesAreExcluded() {
        let root = makeRoot()
        let label = addLabel(to: root, frame: root.bounds)
        let hidden = UIView(frame: root.bounds)
        _ = addLabel(to: hidden, frame: hidden.bounds)
        hidden.isHidden = true
        root.addSubview(hidden)
        let transparent = UIView(frame: root.bounds)
        _ = addLabel(to: transparent, frame: transparent.bounds)
        transparent.alpha = 0.005
        root.addSubview(transparent)

        XCTAssertTrue(ViewHelper.findSubviews(in: root, intersectingPoint: CGPoint(x: 40, y: 135)).first === label)
    }

    func testChildrenOutsideClippingAncestorAreExcluded() {
        let root = makeRoot()
        let label = addLabel(to: root, frame: root.bounds)
        let container = UIView(frame: CGRect(x: 0, y: 0, width: 50, height: 50))
        container.clipsToBounds = true
        _ = addLabel(to: container, frame: CGRect(x: 100, y: 100, width: 40, height: 40))
        root.addSubview(container)

        XCTAssertTrue(ViewHelper.findSubviews(in: root, intersectingPoint: CGPoint(x: 110, y: 110)).first === label)
    }

    func testVisibleOverflowOutsideNonClippingAncestorRemainsInspectable() {
        let root = makeRoot()
        let container = UIView(frame: CGRect(x: 0, y: 0, width: 50, height: 50))
        let label = addLabel(to: container, frame: CGRect(x: 100, y: 100, width: 40, height: 40))
        root.addSubview(container)

        XCTAssertTrue(ViewHelper.findSubviews(in: root, intersectingPoint: CGPoint(x: 110, y: 110)).first === label)
    }

    func testRotatedViewDoesNotSelectEmptyCornerOfBoundingFrame() {
        let root = makeRoot()
        let label = addLabel(to: root, frame: CGRect(x: 70, y: 70, width: 30, height: 30))
        let rotated = UIView(frame: CGRect(x: 100, y: 100, width: 100, height: 100))
        rotated.transform = CGAffineTransform(rotationAngle: .pi / 4)
        root.addSubview(rotated)
        let point = CGPoint(x: 82, y: 82)

        XCTAssertFalse(ViewHelper.view(rotated, surroundsPoint: point, relativeTo: root))
        XCTAssertTrue(ViewHelper.findSubviews(in: root, intersectingPoint: point).first === label)
    }

    func testScrolledBoundsStillSelectChildLabel() {
        let root = makeRoot()
        let scroll = UIScrollView(frame: CGRect(x: 20, y: 100, width: 200, height: 100))
        scroll.contentSize = CGSize(width: 200, height: 500)
        scroll.contentOffset = CGPoint(x: 0, y: 80)
        let label = addLabel(to: scroll, frame: CGRect(x: 0, y: 100, width: 100, height: 20))
        root.addSubview(scroll)

        XCTAssertTrue(ViewHelper.findSubviews(in: root, intersectingPoint: CGPoint(x: 30, y: 125)).first === label)
    }

    func testMeasurementOverlaySubtreeIsExcluded() {
        let root = makeRoot()
        let label = addLabel(to: root, frame: root.bounds)
        let overlay = MeasurementsView(delegate: nil)
        overlay.frame = root.bounds
        _ = addLabel(to: overlay, frame: overlay.bounds)
        root.addSubview(overlay)

        XCTAssertTrue(ViewHelper.findSubviews(in: root, intersectingPoint: CGPoint(x: 40, y: 135)).first === label)
    }

    func testPassThroughContainerWithTransparentHitTestableChildDoesNotMaskContent() {
        let root = makeRoot()
        let label = addLabel(to: root, frame: CGRect(x: 20, y: 120, width: 120, height: 30))
        let floatingBarContainer = PassThroughMeasurementTestView(frame: root.bounds)
        let floatingBarHostingView = UIView(frame: floatingBarContainer.bounds)
        floatingBarContainer.addSubview(floatingBarHostingView)
        root.addSubview(floatingBarContainer)

        let point = CGPoint(x: 40, y: 135)
        let selectedViews = ViewHelper.findSubviews(in: root, intersectingPoint: point)
        let selectedTargets = ViewHelper.findTargets(in: root, intersectingPoint: point)

        XCTAssertTrue(selectedViews.first === label)
        XCTAssertFalse(selectedViews.contains { $0 === floatingBarHostingView })
        XCTAssertEqual(selectedTargets.first, .view(label))
        XCTAssertFalse(selectedTargets.contains(.view(floatingBarHostingView)))
    }

    func testPassThroughContainerWithNonInteractiveBackdropDoesNotMaskContent() {
        let root = makeRoot()
        let label = addLabel(to: root, frame: CGRect(x: 20, y: 120, width: 120, height: 30))
        let passThrough = PassThroughMeasurementTestView(frame: root.bounds)
        let backdrop = UIView(frame: CGRect(x: 0, y: 0, width: 320, height: 170))
        backdrop.isUserInteractionEnabled = false
        passThrough.addSubview(backdrop)
        root.addSubview(passThrough)

        let point = CGPoint(x: 40, y: 135)
        XCTAssertTrue(ViewHelper.findSubviews(in: root, intersectingPoint: point).first === label)
        XCTAssertEqual(ViewHelper.findTargets(in: root, intersectingPoint: point).first, .view(label))
    }

    func testFindTargetsSelectsRenderedNonViewSublayersAndEnclosingContainer() {
        let root = makeRoot()
        let buttonLayer = CALayer()
        buttonLayer.frame = CGRect(x: 32, y: 160, width: 256, height: 52)
        buttonLayer.backgroundColor = UIColor.systemBlue.cgColor
        root.layer.addSublayer(buttonLayer)

        let textLayer = CATextLayer()
        textLayer.frame = CGRect(x: 100, y: 176, width: 120, height: 20)
        textLayer.string = "Log Info"
        root.layer.addSublayer(textLayer)

        let textPoint = CGPoint(x: 140, y: 186)
        let textCandidates = ViewHelper.findTargets(in: root, intersectingPoint: textPoint)
        XCTAssertEqual(textCandidates.first, .layer(textLayer, hostView: root))
        let enclosingForText = ViewHelper.enclosingTarget(
            for: .layer(textLayer, hostView: root),
            candidates: textCandidates,
            in: root,
            attachedWindow: nil
        )
        XCTAssertEqual(enclosingForText, .layer(buttonLayer, hostView: root))

        let buttonPaddingPoint = CGPoint(x: 50, y: 186)
        let buttonCandidates = ViewHelper.findTargets(in: root, intersectingPoint: buttonPaddingPoint)
        XCTAssertEqual(buttonCandidates.first, .layer(buttonLayer, hostView: root))
        let enclosingForButton = ViewHelper.enclosingTarget(
            for: .layer(buttonLayer, hostView: root),
            candidates: buttonCandidates,
            in: root,
            attachedWindow: nil
        )
        XCTAssertEqual(enclosingForButton, .view(root))
    }

    func testEnclosingTargetSkipsIdenticalSizeWrapper() {
        let root = makeRoot()
        let wrapper = UIView(frame: CGRect(x: 20, y: 120, width: 120, height: 30))
        root.addSubview(wrapper)
        let label = addLabel(to: wrapper, frame: wrapper.bounds)

        let candidates = ViewHelper.findTargets(in: root, intersectingPoint: CGPoint(x: 40, y: 135))
        let enclosing = ViewHelper.enclosingTarget(
            for: .view(label),
            candidates: candidates,
            in: root,
            attachedWindow: nil
        )

        XCTAssertEqual(enclosing, .view(root))
    }

    func testSwiftUIHostingControllerInNavigationControllerMeasuresButtons() {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let hostingController = UIHostingController(rootView: MeasurementSwiftUITestView())
        let navController = UINavigationController(rootViewController: hostingController)
        window.rootViewController = navController
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        window.layoutIfNeeded()

        let probeX: CGFloat = 56
        var buttonRects: [CGRect] = []
        var seenTargets: [MeasurementTarget] = []

        for y in stride(from: CGFloat(140), through: CGFloat(600), by: 10) {
            let targets = ViewHelper.findTargets(in: window, intersectingPoint: CGPoint(x: probeX, y: y))
            guard let top = targets.first,
                  let rect = top.rect(in: window, attachedWindow: window),
                  rect.width > 200,
                  rect.width < window.bounds.width - 10,
                  rect.height >= 40,
                  rect.height <= 80 else {
                continue
            }
            if !seenTargets.contains(top) {
                seenTargets.append(top)
                buttonRects.append(rect)
            }
        }

        XCTAssertGreaterThanOrEqual(buttonRects.count, 2)
        if buttonRects.count >= 2 {
            let sorted = buttonRects.sorted { $0.minY < $1.minY }
            let spacing = sorted[1].minY - sorted[0].maxY
            XCTAssertEqual(spacing, 12.0, accuracy: 1.0)
        }
    }

    func testMeasurementManagerResetPreservesAttachedWindowSublayers() {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 640))
        let contentView = UIView(frame: window.bounds)
        window.addSubview(contentView)
        let originalCount = window.layer.sublayers?.count ?? 0
        XCTAssertGreaterThan(originalCount, 0)

        let delegate = MockMeasurementViewDelegate(attachedWindow: window)
        let styleManager = StyleManager()
        let factory = MeasurementElementsFactory(styleManager: styleManager)
        let manager = MeasurementManager(delegate: delegate, measurementFactory: factory, styleManager: styleManager)

        manager.reset()

        XCTAssertEqual(window.layer.sublayers?.count, originalCount)
        XCTAssertTrue(window.layer.sublayers?.contains(contentView.layer) == true)
    }
}

/// Simulates a full-screen floating navigation container that lets touches pass through empty areas.
private final class PassThroughMeasurementTestView: UIView {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? { nil }
}

@MainActor
private final class MockMeasurementViewDelegate: MeasurementViewDelegate {
    weak var attachedWindow: UIWindow?

    init(attachedWindow: UIWindow?) {
        self.attachedWindow = attachedWindow
    }
}

private struct MeasurementSwiftUITestView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Button(action: {}) {
                    Text("Button One")
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(Color.blue)
                        .foregroundColor(.white)
                        .cornerRadius(10)
                }

                Button(action: {}) {
                    Text("Button Two")
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(Color.green)
                        .foregroundColor(.white)
                        .cornerRadius(10)
                }
            }
            .padding(.horizontal, 32)
            .padding(.top, 40)
        }
        .navigationTitle("Measure Test")
    }
}
