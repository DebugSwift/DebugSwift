//
//  AnalyticsEventsDemoView.swift
//  Example
//
//  Created by DebugSwift on 2026.
//

import SwiftUI
import DebugSwift

/// Logs sample analytics events into DebugSwift's Event Timeline.
/// Open DebugSwift → App → Event Timeline, pick the Analytics chip, and tap
/// an event to see its payload.
struct AnalyticsEventsDemoView: View {
    @State private var count = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Analytics Events Demo")
                .font(.title2.bold())

            Text("Each button logs an event with DebugSwift.Events.log. "
                + "Open DebugSwift → App → Event Timeline, select Analytics, then tap an event.")
                .font(.caption)
                .foregroundColor(.secondary)

            Button(action: logPurchase) {
                Label("Log analytics event", systemImage: "chart.bar.fill")
                    .frame(maxWidth: .infinity)
            }
            .analyticsEventsButtonStyle(prominent: true)

            Button(action: logScreenView) {
                Label("Log screen view", systemImage: "rectangle.on.rectangle")
                    .frame(maxWidth: .infinity)
            }
            .analyticsEventsButtonStyle(prominent: false)

            Text("Events logged: \(count)")
                .font(.footnote)
                .foregroundColor(.secondary)

            Spacer()
        }
        .padding()
        .navigationTitle("Analytics Events")
    }

    private func logPurchase() {
        count += 1
        DebugSwift.Events.log(
            name: "purchase_completed",
            source: "Example",
            properties: [
                "item_id": "sku_42",
                "value": 9.99,
                "quantity": 2,
                "is_first_purchase": true,
                "coupon": NSNull(),
                "tags": ["sale", "new"],
                "note": "say \"hi\"\nsecond line"
            ]
        )
    }

    private func logScreenView() {
        count += 1
        DebugSwift.Events.log(
            name: "screen_view",
            source: "Example",
            properties: ["screen": "AnalyticsEventsDemoView"]
        )
    }
}

private extension View {
    @ViewBuilder
    func analyticsEventsButtonStyle(prominent: Bool) -> some View {
        if #available(iOS 15.0, *) {
            if prominent {
                self.buttonStyle(.borderedProminent)
            } else {
                self.buttonStyle(.bordered)
            }
        } else {
            self.buttonStyle(.automatic)
        }
    }
}
