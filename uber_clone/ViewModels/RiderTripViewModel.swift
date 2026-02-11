//
//  RiderTripViewModel.swift
//  uber_clone
//
//  Created by Zhibek Yessilzhan on 04.02.2026.
//

import Foundation
import MapKit
import CoreLocation

enum RiderRidePhase: Equatable {
    case idle
    case requesting
    case driverComing
    case driverWaiting
    case onTrip
    case finished
    case cancelled
}

@MainActor
final class RiderTripViewModel: ObservableObject {
    @Published private(set) var driverEtaMinutes: Int?
    @Published private(set) var driverDistanceKm: Double?
    @Published private(set) var driverName: String = "Driver"
    @Published private(set) var vehicle: Vehicle?

    @Published private(set) var pickup: Place?
    @Published private(set) var dropoff: Place?
    @Published private(set) var route: MKRoute?
    @Published private(set) var trip: Trip?
    @Published private(set) var previewEstimate: TripEstimate?
    
    @Published private(set) var phase: RiderRidePhase = .idle
    @Published private(set) var etaMinutes: Int? = nil

    private var pollTask: Task<Void, Never>?
    
    private var riderId: UUID? { MainViewModel.shared.currentUser?.id }
    private let tripService: TripService

    init(tripService: TripService = HTTPTripService(baseURL: URL(string: "http://192.168.10.4:8000")!)) {
        self.tripService = tripService
    }

    var canRequest: Bool {
        pickup != nil && dropoff != nil && previewEstimate != nil && trip == nil
    }
    
    private func phase(for trip: Trip) -> RiderRidePhase {
        switch trip.status {
        case .requested:
            return .requesting
        case .matched, .driverEnRoute:
            return .driverComing
        case .arrived:
            return .driverWaiting
        case .inProgress:
            return .onTrip
        case .completed:
            return .finished
        case .canceledByRider, .canceledByDriver, .canceledBySystem:
            return .cancelled
        }
    }
    
    func setPickup(_ place: Place) {
        pickup = place
        recalcRoute()
    }

    func setDropoff(_ place: Place) {
        dropoff = place
        recalcRoute()
    }

    func requestRide() {
        guard let pickup, let dropoff else { return }
        guard previewEstimate != nil else { return }

        stopPolling()
        self.phase = .requesting

        Task {
            do {
                guard let riderId else { return } // or set an error
                let created = try await tripService.createTrip(
                    riderId: riderId,
                    pickup: pickup,
                    dropoff: dropoff,
                    estimate: previewEstimate
                )

                self.trip = created
                self.phase = self.phase(for: created)
                startPolling(tripId: created.id)
            } catch {
                print("createTrip failed:", error.localizedDescription)
            }
        }
    }
    
    func cancelTrip() {
        guard let t = trip else { return }
        stopPolling()

        Task {
            do {
                guard let riderId else { return }
                _ = try await tripService.cancelTrip(tripId: t.id, actorRole: .rider, actorId: riderId)
            } catch {
                print("cancelTrip failed:", error.localizedDescription)
            }
            self.reset()
        }
    }

    func reset() {
        pickup = nil
        dropoff = nil
        route = nil
        trip = nil
        previewEstimate = nil
        stopPolling()
    }

    private func startPolling(tripId: UUID) {
        stopPolling()

        pollTask = Task { [weak self] in
            guard let self else { return }

            while !Task.isCancelled {
                do {
                    let updated = try await self.tripService.getTrip(tripId: tripId)
                    self.trip = updated

                    self.phase = self.phase(for: updated)

                    if let v = updated.vehicle { self.vehicle = v }

                    if updated.status == .matched || updated.status == .driverEnRoute {
                        await self.recalcDriverEtaToPickupIfPossible(updated)
                        self.etaMinutes = self.driverEtaMinutes
                    } else {
                        if let seconds = updated.estimate?.durationSeconds {
                            self.etaMinutes = max(1, seconds / 60)
                        }
                    }

                } catch {
                    print("poll failed:", error.localizedDescription)
                }

                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
    }


    private func recalcDriverEtaToPickupIfPossible(_ trip: Trip) async {
        guard let driverLoc = trip.driverLocation else { return }

        let from = driverLoc.cl
        let to = trip.pickup.coordinate.cl

        let (r, _) = await DirectionsService.route(from: from, to: to)

        if let r {
            self.driverEtaMinutes = max(1, Int(r.expectedTravelTime / 60.0))
            self.driverDistanceKm = r.distance / 1000.0
            return
        }

        // fallback if MKDirections fails
        let meters = CLLocation(latitude: from.latitude, longitude: from.longitude)
            .distance(from: CLLocation(latitude: to.latitude, longitude: to.longitude))

        let seconds = max(60, Int(Double(meters) / 7.0))
        self.driverEtaMinutes = max(1, seconds / 60)
        self.driverDistanceKm = meters / 1000.0
    }
    

    private func stopPolling() {
        pollTask?.cancel()
        pollTask = nil
    }
    
    func clearTripUI() {
        pollTask?.cancel()
        trip = nil
        phase = .idle
        etaMinutes = nil
    }


    private func recalcRoute() {
        guard let pickup, let dropoff else {
            route = nil
            previewEstimate = nil
            return
        }

        Task {
            let from = pickup.coordinate.cl
            let to = dropoff.coordinate.cl

            let (routeResult, error) = await DirectionsService.route(from: from, to: to)

            if let r = routeResult {
                self.route = r

                let price = PricingEstimator.estimateKZT(
                    distanceMeters: r.distance,
                    durationSeconds: r.expectedTravelTime
                )

                self.previewEstimate = TripEstimate(
                    distanceMeters: Int(r.distance),
                    durationSeconds: Int(r.expectedTravelTime),
                    price: price
                )
                return
            }

            self.route = nil

            let meters = Int(
                CLLocation(latitude: from.latitude, longitude: from.longitude)
                    .distance(from: CLLocation(latitude: to.latitude, longitude: to.longitude))
            )
            let seconds = max(300, Int(Double(meters) / 7.0))

            let price = PricingEstimator.estimateKZT(
                distanceMeters: Double(meters),
                durationSeconds: Double(seconds)
            )

            self.previewEstimate = TripEstimate(
                distanceMeters: meters,
                durationSeconds: seconds,
                price: price
            )

            if let error {
                print("MKDirections failed:", error.localizedDescription)
            }
        }
    }
}

