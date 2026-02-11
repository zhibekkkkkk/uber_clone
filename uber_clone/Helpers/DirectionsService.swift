//
//  DirectionsService.swift
//  uber_clone
//
//  Created by Zhibek Yessilzhan on 04.02.2026.
//


import Foundation
import MapKit

enum DirectionsService {
    static func route(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) async -> (MKRoute?, Error?) {
        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: from))
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: to))
        request.transportType = .automobile

        let directions = MKDirections(request: request)

        do {
            let response = try await directions.calculate()
            return (response.routes.first, nil)
        } catch {
            return (nil, error)
        }
    }
}
