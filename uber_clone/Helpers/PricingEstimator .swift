//
//  PricingEstimator .swift
//  uber_clone
//
//  Created by Zhibek Yessilzhan on 04.02.2026.
//

import Foundation

enum PricingEstimator {
    static func estimateKZT(distanceMeters: Double, durationSeconds: Double) -> Money {
        let base: Decimal = 500
        let perKm: Decimal = 120
        let perMinute: Decimal = 25

        let km = Decimal(distanceMeters / 1000.0)
        let minutes = Decimal(durationSeconds / 60.0)

        let amount = base + (perKm * km) + (perMinute * minutes)
        return Money(amount: amount.rounded(0), currency: "KZT")
    }
}

private extension Decimal {
    func rounded(_ scale: Int) -> Decimal {
        var value = self
        var result = Decimal()
        NSDecimalRound(&result, &value, scale, .plain)
        return result
    }
}
