//
//  SparklineMetricCell.swift
//  DebugSwift
//
//  Created by Matheus Gois on 08/05/26.
//

import UIKit

final class SparklineMetricCell: UITableViewCell {
    static let identifier = "SparklineMetricCell"

    private let cardView = UIView()

    private let titleLabel: UILabel = {
        let label = UILabel()
        label.font = UIFontMetrics(forTextStyle: .subheadline).scaledFont(
            for: .systemFont(ofSize: 15, weight: .medium)
        )
        label.textColor = DebugSwiftTheme.Colors.primaryText
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 0
        return label
    }()

    private let valueLabel: UILabel = {
        let label = UILabel()
        label.font = UIFontMetrics(forTextStyle: .title3).scaledFont(
            for: .monospacedDigitSystemFont(ofSize: 20, weight: .bold)
        )
        label.textAlignment = .right
        label.adjustsFontForContentSizeCategory = true
        return label
    }()

    private let sparklineView = SparklineView()

    private let peakMinLabel: UILabel = {
        let label = UILabel()
        label.font = UIFontMetrics(forTextStyle: .caption1).scaledFont(
            for: .systemFont(ofSize: 12, weight: .regular)
        )
        label.textColor = DebugSwiftTheme.Colors.secondaryText
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 0
        return label
    }()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError()
    }

    private func setupUI() {
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        selectionStyle = .none
        isAccessibilityElement = true
        titleLabel.isAccessibilityElement = false
        valueLabel.isAccessibilityElement = false
        peakMinLabel.isAccessibilityElement = false
        sparklineView.isAccessibilityElement = false

        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.backgroundColor = DebugSwiftTheme.Colors.surface
        cardView.layer.cornerRadius = DebugSwiftTheme.Radius.medium
        cardView.layer.cornerCurve = .continuous
        cardView.layer.borderWidth = 1
        cardView.layer.borderColor = DebugSwiftTheme.Colors.separator
            .resolvedColor(with: traitCollection)
            .cgColor

        let topRow = UIStackView(arrangedSubviews: [titleLabel, valueLabel])
        topRow.axis = .horizontal
        topRow.alignment = .firstBaseline
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        valueLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

        let stack = UIStackView(arrangedSubviews: [topRow, sparklineView, peakMinLabel])
        stack.axis = .vertical
        stack.spacing = DebugSwiftTheme.Spacing.small
        stack.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(cardView)
        cardView.addSubview(stack)
        NSLayoutConstraint.activate([
            cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            cardView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 3),
            cardView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -3),

            stack.topAnchor.constraint(equalTo: cardView.topAnchor, constant: DebugSwiftTheme.Spacing.medium),
            stack.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: DebugSwiftTheme.Spacing.medium),
            stack.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -DebugSwiftTheme.Spacing.medium),
            stack.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -DebugSwiftTheme.Spacing.medium),
            sparklineView.heightAnchor.constraint(equalToConstant: 40)
        ])
    }

    func configure(
        title: String,
        value: String,
        color: UIColor,
        measurements: [CGFloat],
        peakText: String
    ) {
        titleLabel.text = title
        valueLabel.text = value
        valueLabel.textColor = color
        sparklineView.color = color
        sparklineView.values = measurements
        peakMinLabel.text = peakText
        accessibilityLabel = title
        accessibilityValue = "\(value). \(peakText)"
    }
}

// MARK: - SparklineView

private final class SparklineView: UIView {
    var values: [CGFloat] = [] { didSet { setNeedsDisplay() } }
    var color: UIColor = .systemGreen { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext(), values.count >= 2 else {
            drawPlaceholder(in: rect)
            return
        }

        let maxVal = values.max() ?? 1
        guard maxVal > 0 else {
            drawPlaceholder(in: rect)
            return
        }

        let step = rect.width / CGFloat(values.count - 1)

        let linePath = UIBezierPath()
        for (i, val) in values.enumerated() {
            let x = CGFloat(i) * step
            let y = rect.height * (1 - val / maxVal)
            if i == 0 { linePath.move(to: CGPoint(x: x, y: y)) }
            else { linePath.addLine(to: CGPoint(x: x, y: y)) }
        }

        // Fill
        let fillPath = linePath.copy() as! UIBezierPath
        fillPath.addLine(to: CGPoint(x: rect.width, y: rect.height))
        fillPath.addLine(to: CGPoint(x: 0, y: rect.height))
        fillPath.close()

        ctx.saveGState()
        fillPath.addClip()
        let colors = [color.withAlphaComponent(0.3).cgColor, color.withAlphaComponent(0.0).cgColor] as CFArray
        if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
            ctx.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: rect.height), options: [])
        }
        ctx.restoreGState()

        // Line
        color.setStroke()
        linePath.lineWidth = 1.5
        linePath.lineJoinStyle = .round
        linePath.stroke()
    }

    private func drawPlaceholder(in rect: CGRect) {
        UIColor.systemGray5.withAlphaComponent(0.3).setFill()
        UIBezierPath(roundedRect: rect, cornerRadius: 4).fill()
    }
}
