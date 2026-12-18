//
//  NetworkBreakpointMiniBarView.swift
//  DebugSwift
//
//  Created by Adjie Satryo Pamungkas on 18/12/26.
//

import UIKit

final class NetworkBreakpointMiniBarView: UIView {
    private static weak var activeBar: NetworkBreakpointMiniBarView?
    private static let progressAnimationKey = "DebugSwift.miniBar.borderProgress"

    var onExpand: (() -> Void)?
    var onExecute: (() -> Void)?
    var onCancel: (() -> Void)?
    var onAbort: (() -> Void)?

    private let blurView = UIVisualEffectView(effect: UIBlurEffect(style: .systemThickMaterialDark))
    private let borderTrackLayer = CAShapeLayer()
    private let borderProgressLayer = CAShapeLayer()
    private let ribbonImageView = UIImageView()
    private let endpointLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let chevronImageView = UIImageView()
    private let executeButton = UIButton(type: .system)

    private var currentMethod = "GET"
    private var currentPhase: BreakpointPhase = .request
    private var isModifiedSnapshot = false
    private var currentRemainingSeconds = 60
    private var totalSeconds = 60

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let outerRadius = bounds.height / 2
        layer.cornerRadius = outerRadius
        blurView.layer.cornerRadius = outerRadius

        let strokeRect = bounds.insetBy(dx: 1, dy: 1)
        let capsulePath = UIBezierPath(
            roundedRect: strokeRect,
            cornerRadius: strokeRect.height / 2
        ).cgPath
        borderTrackLayer.frame = bounds
        borderTrackLayer.path = capsulePath
        borderProgressLayer.frame = bounds
        borderProgressLayer.path = capsulePath
    }

    static func show(
        snapshot: NetworkBreakpointSheetViewController.Snapshot,
        isModified: Bool = false,
        totalSeconds: Int = 60,
        onExpand: @escaping () -> Void,
        onExecute: @escaping () -> Void,
        onCancel: (() -> Void)? = nil,
        onAbort: (() -> Void)? = nil
    ) {
        let hostView = WindowManager.window
        let bar: NetworkBreakpointMiniBarView
        let isNew: Bool

        if let existing = activeBar, existing.superview === hostView {
            bar = existing
            isNew = false
        } else {
            activeBar?.removeFromSuperview()
            bar = NetworkBreakpointMiniBarView()
            bar.translatesAutoresizingMaskIntoConstraints = false
            hostView.addSubview(bar)

            let fillWidth = bar.widthAnchor.constraint(equalTo: hostView.safeAreaLayoutGuide.widthAnchor, constant: -24)
            fillWidth.priority = .defaultHigh

            NSLayoutConstraint.activate([
                bar.leadingAnchor.constraint(greaterThanOrEqualTo: hostView.safeAreaLayoutGuide.leadingAnchor, constant: 12),
                bar.trailingAnchor.constraint(lessThanOrEqualTo: hostView.safeAreaLayoutGuide.trailingAnchor, constant: -12),
                fillWidth,
                bar.widthAnchor.constraint(lessThanOrEqualToConstant: 460),
                bar.centerXAnchor.constraint(equalTo: hostView.safeAreaLayoutGuide.centerXAnchor),
                bar.bottomAnchor.constraint(equalTo: hostView.safeAreaLayoutGuide.bottomAnchor, constant: -12)
            ])
            activeBar = bar
            isNew = true
        }

        bar.configure(snapshot: snapshot, isModified: isModified, totalSeconds: totalSeconds)
        bar.onExpand = onExpand
        bar.onExecute = onExecute
        bar.onCancel = onCancel
        bar.onAbort = onAbort
        bar.configureExecuteMenu()
        bar.isHidden = false

        guard isNew else { return }
        bar.alpha = 0
        if UIAccessibility.isReduceMotionEnabled {
            UIView.animate(withDuration: 0.2) { bar.alpha = 1 }
        } else {
            bar.transform = CGAffineTransform(translationX: 0, y: 24).scaledBy(x: 0.94, y: 0.94)
            UIView.animate(
                withDuration: 0.38,
                delay: 0,
                usingSpringWithDamping: 0.82,
                initialSpringVelocity: 0.6,
                options: [.allowUserInteraction]
            ) {
                bar.alpha = 1
                bar.transform = .identity
            }
        }
    }

    static func hide() {
        guard let bar = activeBar else { return }
        activeBar = nil
        bar.isUserInteractionEnabled = false
        bar.onExpand = nil
        bar.onExecute = nil
        bar.onCancel = nil
        bar.onAbort = nil
        bar.borderProgressLayer.removeAnimation(forKey: progressAnimationKey)

        let finish: (Bool) -> Void = { _ in bar.removeFromSuperview() }
        if UIAccessibility.isReduceMotionEnabled {
            UIView.animate(withDuration: 0.18, animations: { bar.alpha = 0 }, completion: finish)
        } else {
            UIView.animate(
                withDuration: 0.22,
                delay: 0,
                options: [.curveEaseIn],
                animations: {
                    bar.alpha = 0
                    bar.transform = CGAffineTransform(translationX: 0, y: 20).scaledBy(x: 0.94, y: 0.94)
                },
                completion: finish
            )
        }
    }

    static func updateCountdown(_ remainingSeconds: Int) {
        activeBar?.applyCountdown(remainingSeconds)
    }

    func configure(
        snapshot: NetworkBreakpointSheetViewController.Snapshot,
        isModified: Bool = false,
        totalSeconds: Int = 60
    ) {
        self.totalSeconds = max(1, totalSeconds)
        self.currentRemainingSeconds = max(0, snapshot.remainingSeconds)
        self.currentMethod = snapshot.method.uppercased()
        self.currentPhase = snapshot.phase
        self.isModifiedSnapshot = isModified

        ribbonImageView.image = BreakpointRibbonState.active.iconImage()
        endpointLabel.text = snapshot.endpoint
        updateSubtitleAndStrokeColor()
        startBorderCountdownAnimation()
    }

    private func applyCountdown(_ remainingSeconds: Int) {
        currentRemainingSeconds = max(0, remainingSeconds)
        updateSubtitleAndStrokeColor()
    }

    private func updateSubtitleAndStrokeColor() {
        var parts = [currentMethod, currentPhase.rawValue, "\(currentRemainingSeconds)s"]
        if isModifiedSnapshot {
            parts.append("Modified")
        }
        subtitleLabel.text = parts.joined(separator: " · ")
        borderProgressLayer.strokeColor = countdownStrokeColor().cgColor
    }

    private func countdownStrokeColor() -> UIColor {
        if currentRemainingSeconds <= 5 {
            return .systemRed
        } else if currentRemainingSeconds <= 10 {
            return .systemOrange
        } else {
            return DebugSwiftTheme.Colors.success
        }
    }

    private func startBorderCountdownAnimation() {
        borderProgressLayer.removeAnimation(forKey: Self.progressAnimationKey)

        let progress = CGFloat(currentRemainingSeconds) / CGFloat(totalSeconds)
        let clamped = max(0, min(1, progress))

        borderProgressLayer.strokeColor = countdownStrokeColor().cgColor
        borderProgressLayer.strokeEnd = clamped

        guard currentRemainingSeconds > 0 else { return }

        let animation = CABasicAnimation(keyPath: "strokeEnd")
        animation.fromValue = clamped
        animation.toValue = 0
        animation.duration = CFTimeInterval(currentRemainingSeconds)
        animation.fillMode = .forwards
        animation.isRemovedOnCompletion = false
        borderProgressLayer.add(animation, forKey: Self.progressAnimationKey)
    }

    private func setup() {
        overrideUserInterfaceStyle = .dark
        layer.cornerCurve = .continuous
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.38
        layer.shadowRadius = 14
        layer.shadowOffset = CGSize(width: 0, height: 6)

        blurView.translatesAutoresizingMaskIntoConstraints = false
        blurView.layer.cornerCurve = .continuous
        blurView.clipsToBounds = true
        if UIAccessibility.isReduceTransparencyEnabled {
            blurView.effect = nil
            blurView.backgroundColor = DebugSwiftTheme.Colors.elevatedSurface
        }
        addSubview(blurView)

        borderTrackLayer.fillColor = UIColor.clear.cgColor
        borderTrackLayer.strokeColor = UIColor.white.withAlphaComponent(0.14).cgColor
        borderTrackLayer.lineWidth = 1.5
        layer.addSublayer(borderTrackLayer)

        borderProgressLayer.fillColor = UIColor.clear.cgColor
        borderProgressLayer.strokeColor = DebugSwiftTheme.Colors.accent.cgColor
        borderProgressLayer.lineWidth = 2.0
        borderProgressLayer.lineCap = .round
        layer.addSublayer(borderProgressLayer)

        ribbonImageView.translatesAutoresizingMaskIntoConstraints = false
        ribbonImageView.contentMode = .scaleAspectFit

        endpointLabel.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(
            for: .monospacedSystemFont(ofSize: 12, weight: .semibold)
        )
        endpointLabel.adjustsFontForContentSizeCategory = true
        endpointLabel.textColor = .label
        endpointLabel.lineBreakMode = .byTruncatingHead

        subtitleLabel.font = UIFontMetrics(forTextStyle: .caption2).scaledFont(
            for: .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        )
        subtitleLabel.adjustsFontForContentSizeCategory = true
        subtitleLabel.textColor = .secondaryLabel

        let textStack = UIStackView(arrangedSubviews: [endpointLabel, subtitleLabel])
        textStack.axis = .vertical
        textStack.spacing = 2
        textStack.isUserInteractionEnabled = false

        let chevronConfig = UIImage.SymbolConfiguration(pointSize: 11, weight: .semibold)
        chevronImageView.image = UIImage(systemName: "chevron.up", withConfiguration: chevronConfig)
        chevronImageView.tintColor = .tertiaryLabel
        chevronImageView.setContentHuggingPriority(.required, for: .horizontal)
        chevronImageView.setContentCompressionResistancePriority(.required, for: .horizontal)
        chevronImageView.isUserInteractionEnabled = false

        let tap = UITapGestureRecognizer(target: self, action: #selector(expandTapped))
        tap.delegate = self
        blurView.contentView.addGestureRecognizer(tap)

        let swipeUp = UISwipeGestureRecognizer(target: self, action: #selector(expandTapped))
        swipeUp.direction = .up
        blurView.contentView.addGestureRecognizer(swipeUp)

        let playConfig = UIImage.SymbolConfiguration(pointSize: 11, weight: .bold)
        executeButton.translatesAutoresizingMaskIntoConstraints = false
        if #available(iOS 15.0, *) {
            var config = UIButton.Configuration.filled()
            config.title = "Execute"
            config.image = UIImage(systemName: "play.fill", withConfiguration: playConfig)
            config.imagePadding = 6
            config.baseBackgroundColor = DebugSwiftTheme.Colors.accent
            config.baseForegroundColor = .white
            config.cornerStyle = .capsule
            config.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 14, bottom: 10, trailing: 14)
            config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
                var outgoing = incoming
                outgoing.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(
                    for: .systemFont(ofSize: 13, weight: .semibold)
                )
                return outgoing
            }
            executeButton.configuration = config
        } else {
            executeButton.setImage(UIImage(systemName: "play.fill", withConfiguration: playConfig), for: .normal)
            executeButton.setTitle(" Execute", for: .normal)
            executeButton.tintColor = .white
            executeButton.setTitleColor(.white, for: .normal)
            executeButton.titleLabel?.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(
                for: .systemFont(ofSize: 13, weight: .semibold)
            )
            executeButton.titleLabel?.adjustsFontForContentSizeCategory = true
            executeButton.backgroundColor = DebugSwiftTheme.Colors.accent
            executeButton.layer.cornerRadius = 22
            executeButton.layer.cornerCurve = .continuous
            executeButton.clipsToBounds = true
            executeButton.contentEdgeInsets = UIEdgeInsets(top: 10, left: 14, bottom: 10, right: 14)
        }
        executeButton.setContentHuggingPriority(.required, for: .horizontal)
        executeButton.setContentCompressionResistancePriority(.required, for: .horizontal)
        executeButton.addTarget(self, action: #selector(executeTapped), for: .touchUpInside)

        let rowStack = UIStackView(arrangedSubviews: [ribbonImageView, textStack, chevronImageView, executeButton])
        rowStack.translatesAutoresizingMaskIntoConstraints = false
        rowStack.axis = .horizontal
        rowStack.alignment = .center
        rowStack.spacing = 8
        blurView.contentView.addSubview(rowStack)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(greaterThanOrEqualToConstant: 56),

            blurView.topAnchor.constraint(equalTo: topAnchor),
            blurView.leadingAnchor.constraint(equalTo: leadingAnchor),
            blurView.trailingAnchor.constraint(equalTo: trailingAnchor),
            blurView.bottomAnchor.constraint(equalTo: bottomAnchor),

            ribbonImageView.widthAnchor.constraint(equalToConstant: 20),
            ribbonImageView.heightAnchor.constraint(equalToConstant: 12),

            executeButton.heightAnchor.constraint(equalToConstant: 44),

            rowStack.topAnchor.constraint(equalTo: blurView.contentView.topAnchor, constant: 6),
            rowStack.bottomAnchor.constraint(equalTo: blurView.contentView.bottomAnchor, constant: -6),
            rowStack.leadingAnchor.constraint(equalTo: blurView.contentView.leadingAnchor, constant: 14),
            rowStack.trailingAnchor.constraint(equalTo: blurView.contentView.trailingAnchor, constant: -6)
        ])
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesBegan(touches, with: event)
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        UIView.animate(withDuration: 0.12) {
            self.transform = CGAffineTransform(scaleX: 0.98, y: 0.98)
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesEnded(touches, with: event)
        UIView.animate(withDuration: 0.16) { self.transform = .identity }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesCancelled(touches, with: event)
        UIView.animate(withDuration: 0.16) { self.transform = .identity }
    }

    private func configureExecuteMenu() {
        guard #available(iOS 14.0, *) else { return }
        executeButton.showsMenuAsPrimaryAction = false
        let executeAction = UIAction(title: "Execute", image: UIImage(systemName: "play.fill")) { [weak self] _ in
            self?.executeTapped()
        }
        let cancelAction = UIAction(title: "Cancel Edits", image: UIImage(systemName: "arrow.uturn.backward")) { [weak self] _ in
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            self?.onCancel?()
        }
        let abortAction = UIAction(
            title: "Abort Request",
            image: UIImage(systemName: "stop.fill"),
            attributes: .destructive
        ) { [weak self] _ in
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
            self?.onAbort?()
        }
        executeButton.menu = UIMenu(title: "Breakpoint Actions", children: [executeAction, cancelAction, abortAction])
    }

    @objc private func expandTapped() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        onExpand?()
    }

    @objc private func executeTapped() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        onExecute?()
    }
}

extension NetworkBreakpointMiniBarView: UIGestureRecognizerDelegate {
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        if let view = touch.view, view.isDescendant(of: executeButton) {
            return false
        }
        return true
    }
}
