//
//  NetworkBreakpointGutterView.swift
//  DebugSwift
//
//  Created by Adjie Satryo Pamungkas on 18/12/26.
//

import UIKit

final class NetworkBreakpointGutterView: UIButton {
    static let expandedWidth: CGFloat = 44

    private let separatorView = UIView()
    private var onToggle: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(state: BreakpointRibbonState, onToggle: (() -> Void)?) {
        setImage(state.iconImage(), for: .normal)
        self.onToggle = onToggle
        isEnabled = onToggle != nil
    }

    func reset() {
        if image(for: .normal) != nil {
            setImage(nil, for: .normal)
        }
        onToggle = nil
        isEnabled = false
    }

    private func setup() {
        accessibilityLabel = "Toggle Breakpoint"
        accessibilityIdentifier = "DebugSwift.networkBreakpointGutter"
        addTarget(self, action: #selector(handleTap), for: .touchUpInside)

        separatorView.translatesAutoresizingMaskIntoConstraints = false
        separatorView.backgroundColor = DebugSwiftTheme.Colors.separator
        separatorView.isUserInteractionEnabled = false
        addSubview(separatorView)

        NSLayoutConstraint.activate([
            separatorView.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            separatorView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6),
            separatorView.trailingAnchor.constraint(equalTo: trailingAnchor),
            separatorView.widthAnchor.constraint(equalToConstant: 0.5)
        ])
    }

    @objc private func handleTap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        onToggle?()
    }
}
