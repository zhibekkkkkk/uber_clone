//
//  RiderMapView.swift
//  uber_clone
//
//  Created by Zhibek Yessilzhan on 04.02.2026.
//

import SwiftUI
import MapKit

struct RiderMapView: UIViewRepresentable {

    let userCoordinate: CLLocationCoordinate2D?
    let pickup: Place?
    let dropoff: Place?
    let route: MKRoute?
    let driverCoordinate: CLLocationCoordinate2D?

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        map.showsUserLocation = true
        map.pointOfInterestFilter = .includingAll
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        context.coordinator.apply(
            map: map,
            user: userCoordinate,
            pickup: pickup,
            dropoff: dropoff,
            route: route,
            driver: driverCoordinate
        )
    }

    func makeCoordinator() -> RiderMapCoordinator {
        RiderMapCoordinator()
    }
}
