//
//  CameraController.swift
//  uber_clone
//
//  Created by Zhibek Yessilzhan on 04.02.2026.
//

import Foundation
import MapKit

final class RiderMapCoordinator: NSObject, MKMapViewDelegate {

    private var didInitialCenter = false

    private var pickupAnnotation: MKPointAnnotation?
    private var dropoffAnnotation: MKPointAnnotation?
    private var driverAnnotation: MKPointAnnotation?
    private var routeOverlay: MKOverlay?

    func apply(
        map: MKMapView,
        user: CLLocationCoordinate2D?,
        pickup: Place?,
        dropoff: Place?,
        route: MKRoute?,
        driver: CLLocationCoordinate2D?
    ) {
        if didInitialCenter == false, let user {
            didInitialCenter = true
            let region = MKCoordinateRegion(
                center: user,
                latitudinalMeters: 2200,
                longitudinalMeters: 2200
            )
            map.setRegion(region, animated: true)
        }

        updatePin(map: map, kind: .pickup, place: pickup)
        updatePin(map: map, kind: .dropoff, place: dropoff)
        updateDriver(map: map, coordinate: driver)

        if let route {
            if let existing = routeOverlay { map.removeOverlay(existing) }
            routeOverlay = route.polyline
            map.addOverlay(route.polyline, level: .aboveRoads)
        } else if let existing = routeOverlay {
            map.removeOverlay(existing)
            routeOverlay = nil
        }

        zoomToFit(map: map, route: route, pickup: pickup, dropoff: dropoff)
    }

    private enum PinKind { case pickup, dropoff }

    private func updatePin(map: MKMapView, kind: PinKind, place: Place?) {
        switch kind {
        case .pickup:
            if let place {
                let ann = pickupAnnotation ?? MKPointAnnotation()
                ann.title = "Pickup"
                ann.subtitle = place.title
                ann.coordinate = place.coordinate.cl

                if pickupAnnotation == nil {
                    pickupAnnotation = ann
                    map.addAnnotation(ann)
                } else {
                    pickupAnnotation?.coordinate = ann.coordinate
                    pickupAnnotation?.subtitle = ann.subtitle
                }
            } else if let ann = pickupAnnotation {
                map.removeAnnotation(ann)
                pickupAnnotation = nil
            }

        case .dropoff:
            if let place {
                let ann = dropoffAnnotation ?? MKPointAnnotation()
                ann.title = "Destination"
                ann.subtitle = place.title
                ann.coordinate = place.coordinate.cl

                if dropoffAnnotation == nil {
                    dropoffAnnotation = ann
                    map.addAnnotation(ann)
                } else {
                    dropoffAnnotation?.coordinate = ann.coordinate
                    dropoffAnnotation?.subtitle = ann.subtitle
                }
            } else if let ann = dropoffAnnotation {
                map.removeAnnotation(ann)
                dropoffAnnotation = nil
            }
        }
    }

    private func updateDriver(map: MKMapView, coordinate: CLLocationCoordinate2D?) {
        guard let coordinate else {
            if let ann = driverAnnotation {
                map.removeAnnotation(ann)
                driverAnnotation = nil
            }
            return
        }

        let ann = driverAnnotation ?? MKPointAnnotation()
        ann.title = "Driver"
        ann.coordinate = coordinate

        if driverAnnotation == nil {
            driverAnnotation = ann
            map.addAnnotation(ann)
        } else {
            driverAnnotation?.coordinate = coordinate
        }
    }

    private func zoomToFit(map: MKMapView, route: MKRoute?, pickup: Place?, dropoff: Place?) {
        var rect = MKMapRect.null

        if let route {
            rect = rect.union(route.polyline.boundingMapRect)
        }

        if let pickup {
            rect = rect.union(pointRect(for: pickup.coordinate.cl))
        }

        if let dropoff {
            rect = rect.union(pointRect(for: dropoff.coordinate.cl))
        }

        guard rect.isNull == false else { return }

        if rect.size.width < 500 || rect.size.height < 500 {
            rect = rect.insetBy(dx: -2000, dy: -2000)
        }

        map.setVisibleMapRect(
            rect,
            edgePadding: UIEdgeInsets(top: 120, left: 40, bottom: 260, right: 40),
            animated: true
        )
    }

    private func pointRect(for coordinate: CLLocationCoordinate2D) -> MKMapRect {
        let point = MKMapPoint(coordinate)
        return MKMapRect(x: point.x, y: point.y, width: 0.1, height: 0.1)
    }


    func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
        let r = MKPolylineRenderer(overlay: overlay)
        r.lineWidth = 6
        r.strokeColor = UIColor.systemBlue
        r.lineJoin = .round
        r.lineCap = .round
        return r
    }
}
