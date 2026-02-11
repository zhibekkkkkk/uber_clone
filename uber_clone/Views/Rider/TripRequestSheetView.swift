//
//  TripRequestSheetView.swift
//  uber_clone
//
//  Created by Zhibek Yessilzhan on 04.02.2026.
//

import SwiftUI

struct TripRequestSheetView: View {
    let pickup: Place?
    let dropoff: Place?
    let estimate: TripEstimate?
    let isEnabled: Bool
    let canRequest: Bool

    let onSelectPickup: () -> Void
    let onSelectDropoff: () -> Void
    let onRequestRide: () -> Void
    let onUseCurrentLocation: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            Button(action: onSelectPickup) {
                row(title: "Pickup", value: pickup?.title ?? "Set pickup")
            }
            .disabled(!isEnabled)
            
            if pickup == nil {
                            Button(action: onUseCurrentLocation) {
                                HStack {
                                    Image(systemName: "location.fill")
                                    Text("Use current location")
                                    Spacer()
                                }
                                .font(.system(size: 14, weight: .semibold))
                                .padding(12)
                                .background(.thinMaterial)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .disabled(!isEnabled)
                        }

            
            Button(action: onSelectDropoff) {
                row(title: "Destination", value: dropoff?.title ?? "Set destination")
            }
            .disabled(!isEnabled)

            if let estimate {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Estimated").font(.caption).foregroundStyle(.secondary)
                        Text("\(formatTime(estimate.durationSeconds)) • \(formatDistance(estimate.distanceMeters))")
                            .font(.subheadline)
                    }
                    Spacer()
                    Text(formatMoney(estimate.price))
                        .font(.system(size: 18, weight: .semibold))
                }
                .padding(14)
                .background(.thinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }

            Button(action: onRequestRide) {
                Text("Request ride")
                    .font(.system(size: 17, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(canRequest ? Color.accentColor : Color.secondary.opacity(0.25))
                    .foregroundStyle(canRequest ? .white : .secondary)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .disabled(!canRequest)
        }
        .padding(12)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .opacity(isEnabled ? 1 : 0.92)
    }

    private func row(title: String, value: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.caption).foregroundStyle(.secondary)
                Text(value).foregroundStyle(.primary)
            }
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(.secondary)
        }
        .padding(14)
        .background(.thinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func formatDistance(_ meters: Int) -> String {
        if meters < 1000 { return "\(meters)m" }
        let km = Double(meters) / 1000.0
        return String(format: "%.1fkm", km)
    }

    private func formatTime(_ seconds: Int) -> String {
        let minutes = max(1, seconds / 60)
        if minutes < 60 { return "\(minutes) min" }
        let h = minutes / 60
        let m = minutes % 60
        return "\(h)h \(m)m"
    }

    private func formatMoney(_ money: Money?) -> String {
        guard let money else { return "—" }
        let ns = NSDecimalNumber(decimal: money.amount)
        return "\(ns.stringValue) \(money.currency)"
    }
}

