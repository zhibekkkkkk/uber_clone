//
//  TripCompletedDriverView.swift
//  uber_clone
//
//  Created by Zhibek Yessilzhan on 09.02.2026.
//

import Foundation
import SwiftUI

struct DriverTripCompleteView: View {
    let totalEarned: Money
    let paymentMethodTitle: String

    let distanceMeters: Int
    let durationSeconds: Int

    let breakdown: [FareBreakdownLine]

    var onDone: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Trip Completed")
                    .font(.system(size: 28, weight: .bold))

                VStack(alignment: .leading, spacing: 8) {
                    Text("You have earned")
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)

                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(formatMoney(totalEarned))
                            .font(.system(size: 34, weight: .bold))
                            .foregroundStyle(.green)

                        Text(paymentMethodTitle)
                            .font(.system(size: 13, weight: .semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.green.opacity(0.12))
                            .foregroundStyle(.green)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                        Spacer()
                    }
                }
            }
                .padding(.top, 18)
                .padding(.horizontal, 20)

            Divider()
                .padding(.top, 16)

            metrics
                .padding(.top, 16)
                .padding(.horizontal, 20)

            Divider()
                .padding(.vertical, 16)

            breakdownSection
                .padding(.horizontal, 20)

            Spacer(minLength: 18)

            Button(action: onDone) {
                Text("Done")
                    .font(.system(size: 17, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
            .padding(.horizontal, 20)
            .padding(.bottom, 18)
        }
        .background(Color(.systemBackground))
    }

 

    private var metrics: some View {
        VStack(alignment: .leading, spacing: 18) {
            metricBlock(title: "Distance Travelled", value: formatDistance(distanceMeters))
            metricBlock(title: "Total Duration", value: formatDuration(durationSeconds))
        }
    }

    private func metricBlock(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 14))
                .foregroundStyle(.secondary)

            Text(value)
                .font(.system(size: 30, weight: .bold))
        }
    }

    private var breakdownSection: some View {
        VStack(spacing: 10) {
            ForEach(breakdown) { line in
                HStack {
                    Text(line.title)
                        .font(.system(size: 15))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(formatMoney(line.amount))
                        .font(.system(size: 15, weight: .semibold))
                }
            }

            Divider()
                .padding(.vertical, 8)

            HStack {
                Text("Total Fare")
                    .font(.system(size: 16, weight: .bold))
                Spacer()
                Text(formatMoney(totalEarned))
                    .font(.system(size: 16, weight: .bold))
            }
        }
    }

    private func formatMoney(_ money: Money) -> String {
        let ns = NSDecimalNumber(decimal: money.amount)
        return "\(money.currency) \(ns.stringValue)"
    }

    private func formatDistance(_ meters: Int) -> String {
        let km = Double(meters) / 1000.0
        return String(format: "%.1f Kms", km)
    }

    private func formatDuration(_ seconds: Int) -> String {
        let minutes = max(1, seconds / 60)
        let h = minutes / 60
        let m = minutes % 60
        if h == 0 { return "\(m) mins" }
        return "\(h) hr \(m) mins"
    }
}

#Preview {
    DriverTripCompleteView(
        totalEarned: Money(amount: Decimal(string: "1278.00") ?? 1278, currency: "₹"),
        paymentMethodTitle: "Cash Payment",
        distanceMeters: 12_200,
        durationSeconds: 75 * 60,
        breakdown: [
            .init(title: "Trip Fare", amount: Money(amount: 1048, currency: "₹")),
            .init(title: "GST (12%)", amount: Money(amount: Decimal(string: "230.04") ?? 230.04, currency: "₹")),
            .init(title: "Round off (-)", amount: Money(amount: Decimal(string: "0.04") ?? 0.04, currency: "₹"))
        ],
        onDone: {}
    )
}
