//
//  MeasurementLineView.swift
//  HyperionSwift
//
//  Created by Matheus Gois on 02/01/25.
//

import Foundation
import UIKit

@MainActor
class MeasurementsView: UIView {
    private let styleManager = StyleManager()
    private lazy var measurementLabelFactory = MeasurementElementsFactory(styleManager: styleManager)
    private lazy var measurementManager = MeasurementManager(
        delegate: delegate,
        measurementFactory: measurementLabelFactory,
        styleManager: styleManager
    )

    private weak var delegate: MeasurementViewDelegate?

    private var selectedTarget: MeasurementTarget?
    private var selectedTargetCandidates: [MeasurementTarget] = []
    private var compareTarget: MeasurementTarget?

    required init(delegate: MeasurementViewDelegate?) {
        super.init(frame: .zero)
        self.delegate = delegate
        setup()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        setupGestures()
        measurementManager.setup()
        
        // Make sure this view can receive touches but is transparent
        backgroundColor = UIColor.clear
        isUserInteractionEnabled = true
    }

    public func viewSelected(_ selection: UIView) {
        handleTargetSelection(.view(selection), candidates: [])
    }

    private func setupGestures() {
        let tap = UITapGestureRecognizer(target: self, action: #selector(tapGesture(_:)))
        // Only capture taps, don't interfere with scrolling
        tap.cancelsTouchesInView = true
        tap.delaysTouchesBegan = false
        tap.delaysTouchesEnded = false
        addGestureRecognizer(tap)
        
        isUserInteractionEnabled = true
    }

    @objc private func tapGesture(_ tapGesture: UITapGestureRecognizer) {
        guard let attachedWindow = delegate?.attachedWindow else {
            measurementManager.reset()
            return
        }

        let point = tapGesture.location(in: self)
        // Convert the tap point to the attached window's coordinate system
        let pointInAttachedWindow = convert(point, to: attachedWindow)
        let targets = ViewHelper.findTargets(in: attachedWindow, intersectingPoint: pointInAttachedWindow)

        handleTargetSelection(targets.first, candidates: targets)
    }

    private func handleTargetSelection(_ selection: MeasurementTarget?, candidates: [MeasurementTarget]) {
        guard let selection else {
            selectedTarget = nil
            selectedTargetCandidates = []
            compareTarget = nil
            measurementManager.clearAllStyling()
            return
        }

        if selection == compareTarget {
            compareTarget = nil
            measurementManager.clearCompareStyling()
        } else if selectedTarget == nil {
            selectedTarget = selection
            selectedTargetCandidates = candidates
            measurementManager.clearSelectedStyling()
            measurementManager.addBorder(in: self, forSelected: selectedTarget)
        } else if selection == selectedTarget {
            selectedTarget = nil
            selectedTargetCandidates = []
            compareTarget = nil
            measurementManager.clearCompareStyling()
            measurementManager.clearSelectedStyling()
        } else {
            compareTarget = selection
            measurementManager.clearCompareStyling()
            measurementManager.addBorder(in: self, forCompare: compareTarget)
        }

        displayMeasurementViews(for: selectedTarget, comparedTo: resolvedComparisonTarget())
    }

    func interactionViewWillTransition(to _: CGSize, with _: UIViewControllerTransitionCoordinator) {
        measurementManager.clearAllStyling()
    }

    func interactionViewDidTransition(to _: CGSize) {
        if let selectedTarget {
            measurementManager.addBorder(in: self, forSelected: selectedTarget)
            if let compareTarget {
                measurementManager.addBorder(in: self, forCompare: compareTarget)
            }
            displayMeasurementViews(for: selectedTarget, comparedTo: resolvedComparisonTarget())
        }
    }

    private func resolvedComparisonTarget() -> MeasurementTarget? {
        if let compareTarget {
            return compareTarget
        }
        guard let selectedTarget else { return nil }
        return ViewHelper.enclosingTarget(
            for: selectedTarget,
            candidates: selectedTargetCandidates,
            in: self,
            attachedWindow: delegate?.attachedWindow
        )
    }

    private func displayMeasurementViews(for selectedTarget: MeasurementTarget?, comparedTo compareTarget: MeasurementTarget?) {

        measurementManager.clearMeasurementViews()

        guard let selectedTarget else { return }

        let attachedWindow = delegate?.attachedWindow
        let globalSelectedRect = selectedTarget.rect(in: self, attachedWindow: attachedWindow)
        let globalComparisonViewRect = compareTarget?.rect(in: self, attachedWindow: attachedWindow)

        let targetsToMeasure: (MeasurementTarget, MeasurementTarget)
        if measurementManager.frame(globalSelectedRect, insideFrame: globalComparisonViewRect) {
            targetsToMeasure = (selectedTarget, compareTarget ?? selectedTarget)
        } else {
            targetsToMeasure = (compareTarget ?? selectedTarget, selectedTarget)
        }

        placeMeasurements(for: targetsToMeasure)
    }

    private func placeMeasurements(for targets: (MeasurementTarget, MeasurementTarget)) {
        let (target1, target2) = targets

        measurementManager.placeTopMeasurementBetweenSelectedView(in: self, target1, comparisonTarget: target2)
        measurementManager.placeBottomMeasurementBetweenSelectedView(in: self, target1, comparisonTarget: target2)
        measurementManager.placeLeftMeasurementBetweenSelectedView(in: self, target1, comparisonTarget: target2)
        measurementManager.placeRightMeasurementBetweenSelectedView(in: self, target1, comparisonTarget: target2)
    }
}
