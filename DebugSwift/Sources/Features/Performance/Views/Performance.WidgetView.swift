//
//  Performance.WidgetView.swift
//  DebugSwift
//
//  Created by Matheus Gois on 15/12/23.
//  Copyright © 2023 apple. All rights reserved.
//

import UIKit

enum PerformanceSection: Int {
    case cpu
    case memory
    case fps
    case leaks
}

final class PerformanceWidgetView: TopLevelViewWrapper, UIGestureRecognizerDelegate {
    private enum Layout {
        static let compactSize = CGSize(width: 208, height: 44)
        static let expandedHeight: CGFloat = 78
        static let expandedMaximumWidth: CGFloat = 280
        static let toggleButtonSize: CGFloat = 22
        static let toggleSymbolPointSize: CGFloat = 7.5
        static let edgePadding: CGFloat = 12
        static let topClearance: CGFloat = 60
        static let bottomClearance: CGFloat = 108
        static let defaultBottomOffset: CGFloat = 128
        static let positionXKey = "debugswift.performance.widget.centerX"
        static let positionYKey = "debugswift.performance.widget.centerY"
        static let expandedKey = "debugswift.performance.widget.expanded"
    }

    private let compactContentStack = UIStackView()
    private let expandedContentStack = UIStackView()
    private let expandedHeaderStack = UIStackView()
    private let primaryMetricsStack = UIStackView()
    private let secondaryMetricsStack = UIStackView()
    private let compactSummaryLabel = UILabel()
    private let expandedTitleLabel = UILabel()
    private let compactDragHandle = UIImageView(image: UIImage(systemName: "line.3.horizontal"))
    private let expandedDragHandle = UIImageView(image: UIImage(systemName: "line.3.horizontal"))
    private let compactToggleButton = UIButton(type: .system)
    private let expandedToggleButton = UIButton(type: .system)

    private lazy var cpuValueLabel = makeMetricLabel()
    private lazy var memoryValueLabel = makeMetricLabel()
    private lazy var fpsValueLabel = makeMetricLabel()
    private lazy var leaksValueLabel = makeMetricLabel()
    private lazy var diskValueLabel = makeMetricLabel()
    private lazy var panGestureRecognizer = UIPanGestureRecognizer(
        target: self,
        action: #selector(handlePan(_:))
    )

    weak var delegate: PerformanceWidgetViewDelegate?

    private var isExpanded = false
    private var hasConfiguredContent = false
    private var hasRestoredExpansionState = false
    private var hasRestoredPosition = false
    private var isPanGestureAttached = false

    func updateValues(
        cpu: CGFloat,
        memory: CGFloat?,
        memoryMetric: DebugSwift.Performance.Memory.Metric,
        fps: CGFloat,
        leaks: CGFloat
    ) {
        let formattedMemory = memory.map { value in
            value >= 1024 ? String(format: "%.1f GB", value / 1024) : String(format: "%.0f MB", value)
        } ?? "—"

        cpuValueLabel.text = String(format: "CPU: %.1f%%", cpu)
        memoryValueLabel.text = "\(memoryMetric.hudTitle): \(formattedMemory)"
        fpsValueLabel.text = String(format: "FPS: %.0f", fps)
        leaksValueLabel.text = String(format: "Leaks: %.0f", leaks)

        let diskIO = DiskIOMonitor.shared
        let kb = diskIO.writeBytesPerSecond / 1024
        let diskText: String
        if kb < 1 { diskText = "0K" }
        else if kb < 1024 { diskText = String(format: "%.0fK", kb) }
        else { diskText = String(format: "%.1fM", kb / 1024) }
        diskValueLabel.text = "DSK: \(diskText)"

        compactSummaryLabel.text = String(format: "CPU %.1f%% · %@ %@", cpu, memoryMetric.hudTitle, formattedMemory)
        compactSummaryLabel.accessibilityLabel = "CPU \(String(format: "%.1f percent", Double(cpu))), \(memoryMetric.hudTitle) \(formattedMemory)"
    }

    override func showWidgetWindow() {
        super.showWidgetWindow()
        guard let container = superview else { return }

        if !hasRestoredExpansionState {
            isExpanded = UserDefaults.standard.object(forKey: Layout.expandedKey) as? Bool ?? false
            hasRestoredExpansionState = true
        }
        if !hasConfiguredContent {
            setupContent()
            hasConfiguredContent = true
        }

        if !isPanGestureAttached {
            WindowManager.window.addGestureRecognizer(panGestureRecognizer)
            isPanGestureAttached = true
        }

        let size = widgetSize(in: container)
        bounds.size = size
        if !hasRestoredPosition {
            center = restoredCenter(in: container) ?? defaultCenter(in: container)
            hasRestoredPosition = true
        }
        center = clampedCenter(center, size: size, in: container)
        updateContentVisibility()
        updateToggleAccessibility()
    }

    override func removeWidgetWindow() {
        if isPanGestureAttached {
            WindowManager.window.removeGestureRecognizer(panGestureRecognizer)
            isPanGestureAttached = false
        }
        super.removeWidgetWindow()
    }

    private func setupContent() {
        backgroundColor = UIColor.black.withAlphaComponent(0.9)
        layer.borderWidth = 1 / UIScreen.main.scale
        layer.borderColor = UIColor.white.withAlphaComponent(0.32).cgColor
        layer.cornerRadius = 16
        layer.cornerCurve = .continuous
        clipsToBounds = true

        setupCompactContent()
        setupExpandedContent()

        compactContentStack.translatesAutoresizingMaskIntoConstraints = false
        expandedContentStack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(compactContentStack)
        addSubview(expandedContentStack)

        NSLayoutConstraint.activate([
            compactContentStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            compactContentStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            compactContentStack.topAnchor.constraint(equalTo: topAnchor, constant: 5),
            compactContentStack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -5),

            expandedContentStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            expandedContentStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            expandedContentStack.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            expandedContentStack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8)
        ])

        panGestureRecognizer.delegate = self
        panGestureRecognizer.cancelsTouchesInView = false
    }

    private func setupCompactContent() {
        compactDragHandle.tintColor = UIColor.white.withAlphaComponent(0.5)
        compactDragHandle.contentMode = .scaleAspectFit
        compactDragHandle.isAccessibilityElement = true
        compactDragHandle.accessibilityLabel = "Move performance HUD"
        compactDragHandle.accessibilityHint = "Drag to reposition the HUD."
        compactDragHandle.widthAnchor.constraint(equalToConstant: 12).isActive = true
        compactDragHandle.heightAnchor.constraint(equalToConstant: 12).isActive = true

        compactSummaryLabel.font = .monospacedSystemFont(ofSize: 10, weight: .medium)
        compactSummaryLabel.textColor = UIColor.white.withAlphaComponent(0.94)
        compactSummaryLabel.adjustsFontForContentSizeCategory = true
        compactSummaryLabel.lineBreakMode = .byTruncatingTail
        compactSummaryLabel.text = "CPU — · RSS —"
        compactSummaryLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        configureToggleButton(compactToggleButton, symbolName: "chevron.up")

        compactContentStack.axis = .horizontal
        compactContentStack.alignment = .center
        compactContentStack.spacing = 8
        compactContentStack.addArrangedSubview(compactDragHandle)
        compactContentStack.addArrangedSubview(compactSummaryLabel)
        compactContentStack.addArrangedSubview(compactToggleButton)
    }

    private func setupExpandedContent() {
        expandedTitleLabel.text = "LIVE PERFORMANCE"
        expandedTitleLabel.font = .systemFont(ofSize: 9, weight: .bold)
        expandedTitleLabel.textColor = UIColor.white.withAlphaComponent(0.62)
        expandedTitleLabel.adjustsFontForContentSizeCategory = true
        expandedTitleLabel.accessibilityTraits = .header

        expandedDragHandle.tintColor = UIColor.white.withAlphaComponent(0.5)
        expandedDragHandle.contentMode = .scaleAspectFit
        expandedDragHandle.isAccessibilityElement = true
        expandedDragHandle.accessibilityLabel = "Move performance HUD"
        expandedDragHandle.accessibilityHint = "Drag anywhere on this panel to reposition it."
        expandedDragHandle.widthAnchor.constraint(equalToConstant: 14).isActive = true
        expandedDragHandle.heightAnchor.constraint(equalToConstant: 12).isActive = true

        configureToggleButton(expandedToggleButton, symbolName: "chevron.down")

        expandedHeaderStack.axis = .horizontal
        expandedHeaderStack.alignment = .center
        expandedHeaderStack.spacing = 8
        expandedHeaderStack.addArrangedSubview(expandedTitleLabel)
        expandedHeaderStack.addArrangedSubview(expandedDragHandle)
        expandedHeaderStack.addArrangedSubview(expandedToggleButton)

        primaryMetricsStack.axis = .horizontal
        primaryMetricsStack.alignment = .center
        primaryMetricsStack.distribution = .equalSpacing
        primaryMetricsStack.spacing = 10
        primaryMetricsStack.addArrangedSubview(cpuValueLabel)
        primaryMetricsStack.addArrangedSubview(memoryValueLabel)

        secondaryMetricsStack.axis = .horizontal
        secondaryMetricsStack.alignment = .center
        secondaryMetricsStack.distribution = .equalSpacing
        secondaryMetricsStack.spacing = 10
        secondaryMetricsStack.addArrangedSubview(fpsValueLabel)
        if !DebugSwift.App.shared.disableMethods.contains(.leaksDetector) {
            secondaryMetricsStack.addArrangedSubview(leaksValueLabel)
        }
        secondaryMetricsStack.addArrangedSubview(diskValueLabel)

        expandedContentStack.axis = .vertical
        expandedContentStack.alignment = .fill
        expandedContentStack.spacing = 6
        expandedContentStack.addArrangedSubview(expandedHeaderStack)
        expandedContentStack.addArrangedSubview(primaryMetricsStack)
        expandedContentStack.addArrangedSubview(secondaryMetricsStack)
    }

    private func configureToggleButton(_ button: UIButton, symbolName: String) {
        button.translatesAutoresizingMaskIntoConstraints = false
        let symbolConfiguration = UIImage.SymbolConfiguration(
            pointSize: Layout.toggleSymbolPointSize,
            weight: .regular
        )
        button.setImage(UIImage(systemName: symbolName, withConfiguration: symbolConfiguration), for: .normal)
        button.tintColor = .white
        button.widthAnchor.constraint(equalToConstant: Layout.toggleButtonSize).isActive = true
        button.heightAnchor.constraint(equalToConstant: Layout.toggleButtonSize).isActive = true
        button.addTarget(self, action: #selector(toggleExpansion), for: .touchUpInside)
        button.accessibilityIdentifier = "DebugSwift.performance.hud.toggle"
        button.accessibilityHint = "Shows or hides the live performance metrics."
    }

    private func makeMetricLabel() -> UILabel {
        let label = UILabel()
        label.font = .monospacedSystemFont(ofSize: 10, weight: .medium)
        label.textColor = UIColor.white.withAlphaComponent(0.94)
        label.adjustsFontForContentSizeCategory = true
        label.lineBreakMode = .byTruncatingTail
        label.setContentHuggingPriority(.required, for: .horizontal)
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return label
    }

    @objc private func toggleExpansion() {
        isExpanded.toggle()
        UserDefaults.standard.set(isExpanded, forKey: Layout.expandedKey)
        updateToggleAccessibility()
        updatePresentation(animated: true)
    }

    private func updateToggleAccessibility() {
        compactToggleButton.accessibilityLabel = "Expand performance HUD"
        compactToggleButton.accessibilityHint = "Shows CPU, memory, FPS, leak, and disk metrics."
        expandedToggleButton.accessibilityLabel = "Collapse performance HUD"
        expandedToggleButton.accessibilityHint = "Reduces the HUD to a compact CPU and memory summary."
    }

    private func updatePresentation(animated: Bool) {
        guard let container = superview else { return }

        let size = widgetSize(in: container)
        let targetCenter = clampedCenter(center, size: size, in: container)
        if animated {
            compactContentStack.isHidden = false
            expandedContentStack.isHidden = false
            UIView.animate(withDuration: 0.22, delay: 0, options: [.beginFromCurrentState, .curveEaseInOut]) {
                self.bounds.size = size
                self.center = targetCenter
                self.compactContentStack.alpha = self.isExpanded ? 0 : 1
                self.expandedContentStack.alpha = self.isExpanded ? 1 : 0
                self.layoutIfNeeded()
            } completion: { _ in
                self.updateContentVisibility()
            }
        } else {
            bounds.size = size
            center = targetCenter
            updateContentVisibility()
            layoutIfNeeded()
        }
    }

    private func updateContentVisibility() {
        compactContentStack.isHidden = isExpanded
        expandedContentStack.isHidden = !isExpanded
        compactContentStack.alpha = isExpanded ? 0 : 1
        expandedContentStack.alpha = isExpanded ? 1 : 0
    }

    private func widgetSize(in container: UIView) -> CGSize {
        guard isExpanded else { return Layout.compactSize }
        return CGSize(
            width: min(Layout.expandedMaximumWidth, max(220, container.bounds.width - Layout.edgePadding * 2)),
            height: Layout.expandedHeight
        )
    }

    private func defaultCenter(in container: UIView) -> CGPoint {
        let bottomOffset = max(Layout.defaultBottomOffset, container.safeAreaInsets.bottom + 100)
        return CGPoint(x: container.bounds.midX, y: container.bounds.maxY - bottomOffset)
    }

    private func restoredCenter(in container: UIView) -> CGPoint? {
        let defaults = UserDefaults.standard
        guard defaults.object(forKey: Layout.positionXKey) != nil,
              defaults.object(forKey: Layout.positionYKey) != nil
        else {
            return nil
        }
        return CGPoint(x: defaults.double(forKey: Layout.positionXKey), y: defaults.double(forKey: Layout.positionYKey))
    }

    private func clampedCenter(_ point: CGPoint, size: CGSize, in container: UIView) -> CGPoint {
        let bounds = container.bounds
        let horizontalInset = max(Layout.edgePadding, container.safeAreaInsets.left + 8)
        let rightInset = max(Layout.edgePadding, container.safeAreaInsets.right + 8)
        let minimumX = bounds.minX + horizontalInset + size.width / 2
        let maximumX = max(minimumX, bounds.maxX - rightInset - size.width / 2)

        let topInset = max(Layout.topClearance, container.safeAreaInsets.top + 12)
        let bottomInset = max(Layout.bottomClearance, container.safeAreaInsets.bottom + 64)
        let minimumY = bounds.minY + topInset + size.height / 2
        let maximumY = max(minimumY, bounds.maxY - bottomInset - size.height / 2)

        return CGPoint(
            x: min(max(point.x, minimumX), maximumX),
            y: min(max(point.y, minimumY), maximumY)
        )
    }

    private func savePosition() {
        UserDefaults.standard.set(Double(center.x), forKey: Layout.positionXKey)
        UserDefaults.standard.set(Double(center.y), forKey: Layout.positionYKey)
    }

    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        guard let container = superview else { return }

        switch gesture.state {
        case .changed:
            let translation = gesture.translation(in: container)
            center = clampedCenter(
                CGPoint(x: center.x + translation.x, y: center.y + translation.y),
                size: bounds.size,
                in: container
            )
            gesture.setTranslation(.zero, in: container)
        case .ended, .cancelled, .failed:
            savePosition()
        default:
            break
        }
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard gestureRecognizer === panGestureRecognizer else { return true }
        let point = touch.location(in: self)
        guard bounds.contains(point) else { return false }
        if !compactToggleButton.isHidden && compactToggleButton.frame.contains(point) { return false }
        if !expandedToggleButton.isHidden && expandedToggleButton.frame.contains(point) { return false }
        return true
    }
}

@MainActor
protocol PerformanceWidgetViewDelegate: AnyObject {
    func performanceWidgetView(
        _ performanceWidgetView: PerformanceWidgetView, didTapOnSection section: PerformanceSection
    )
}
