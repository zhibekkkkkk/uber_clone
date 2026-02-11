//
//  CurrentLocationPicker.swift
//  uber_clone
//
//  Created by Zhibek Yessilzhan on 04.02.2026.
//

import Foundation
import CoreLocation

@MainActor
enum CurrentLocationPicker {
    static func makePlace(from coordinate: CLLocationCoordinate2D) async -> Place? {
        let geocoder = CLGeocoder()
        let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)

        do {
            let placemarks = try await geocoder.reverseGeocodeLocation(location)
            guard let pm = placemarks.first else { return nil }

            let title = pm.name
                ?? [pm.thoroughfare, pm.subThoroughfare].compactMap { $0 }.joined(separator: " ")
                ?? "Current location"

            let subtitle = [pm.locality, pm.administrativeArea, pm.country]
                .compactMap { $0 }
                .joined(separator: ", ")

            return Place(
                title: title,
                subtitle: subtitle.isEmpty ? nil : subtitle,
                coordinate: Coordinate(coordinate)
            )
        } catch {
            return nil
        }
    }
}
