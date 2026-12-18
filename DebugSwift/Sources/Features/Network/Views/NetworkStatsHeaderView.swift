//
//  NetworkStatsHeaderView.swift
//  DebugSwift
//

import UIKit

@MainActor
final class NetworkStatsHeaderView: UIView {
    @MainActor
    private struct Metric {
        let title: String
        let color: UIColor
        let valueLabel = UILabel()
    }

    private let metrics = [
        Metric(title: "Requests", color: DebugSwiftTheme.Colors.accent),
        Metric(title: "Success", color: DebugSwiftTheme.Colors.success),
        Metric(title: "Average", color: DebugSwiftTheme.Colors.warning),
        Metric(title: "Total", color: UIColor.systemPurple)
    ]

    private let cardView = UIView()
    private let stackView = UIStackView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(requests: Int, successRate: String, average: String, total: String) {
        let values = [String(requests), successRate, average, total]
        for (metric, value) in zip(metrics, values) {
            metric.valueLabel.text = value
            metric.valueLabel.accessibilityValue = value
        }
    }

    private func setup() {
        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.backgroundColor = DebugSwiftTheme.Colors.surface
        cardView.layer.cornerRadius = DebugSwiftTheme.Radius.medium
        cardView.layer.cornerCurve = .continuous

        stackView.translatesAutoresizingMaskIntoConstraints = false
        stackView.axis = .horizontal
        stackView.alignment = .fill
        stackView.distribution = .fillEqually

        addSubview(cardView)
        cardView.addSubview(stackView)

        for metric in metrics {
            let titleLabel = UILabel()
            titleLabel.text = metric.title
            DebugSwiftTheme.apply(
                to: titleLabel,
                textStyle: .caption2,
                color: DebugSwiftTheme.Colors.secondaryText
            )
            titleLabel.textAlignment = .center
            titleLabel.adjustsFontSizeToFitWidth = true
            titleLabel.minimumScaleFactor = 0.8
            titleLabel.isAccessibilityElement = false

            DebugSwiftTheme.apply(to: metric.valueLabel, textStyle: .callout, color: metric.color)
            metric.valueLabel.font = UIFontMetrics(forTextStyle: .callout).scaledFont(
                for: .monospacedDigitSystemFont(ofSize: 14, weight: .semibold)
            )
            metric.valueLabel.textAlignment = .center
            metric.valueLabel.adjustsFontForContentSizeCategory = true
            metric.valueLabel.adjustsFontSizeToFitWidth = true
            metric.valueLabel.minimumScaleFactor = 0.75
            metric.valueLabel.accessibilityLabel = metric.title

            let metricStack = UIStackView(arrangedSubviews: [metric.valueLabel, titleLabel])
            metricStack.axis = .vertical
            metricStack.alignment = .fill
            metricStack.spacing = 2
            stackView.addArrangedSubview(metricStack)
        }

        NSLayoutConstraint.activate([
            cardView.topAnchor.constraint(equalTo: topAnchor),
            cardView.leadingAnchor.constraint(equalTo: leadingAnchor),
            cardView.trailingAnchor.constraint(equalTo: trailingAnchor),
            cardView.bottomAnchor.constraint(equalTo: bottomAnchor),
            stackView.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 8),
            stackView.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 4),
            stackView.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -4),
            stackView.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -8)
        ])

        accessibilityIdentifier = "DebugSwift.networkStats"
    }
}
