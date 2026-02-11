//
//  DriverViewModel.swift
//  uber_clone
//
//  Created by Zhibek Yessilzhan on 09.02.2026.
//

import Foundation
import MapKit
import CoreLocation

enum DriverUIState: Equatable {
    case searching
    case incomingRequest
    case toPickup
    case onTrip
    case completed
}

@MainActor
final class DriverTripViewModel: ObservableObject {

    @Published private(set) var state: DriverUIState = .searching
    @Published private(set) var incomingTrip: Trip?
    @Published private(set) var activeTrip: Trip?
    @Published private(set) var completedTrip: Trip?

    @Published private(set) var route: MKRoute?
    @Published private(set) var etaMinutes: Int?
    @Published private(set) var distanceKm: Double?
    
    private var waitTimer: Timer?
    @Published private(set) var waitSecondsRemaining: Int? = nil
    private var waitEndDate: Date? = nil
    private var activePollTask: Task<Void, Never>?

    private var driverId: UUID? { MainViewModel.shared.currentUser?.id }
    private let tripService: TripService

    private var incomingPollTask: Task<Void, Never>?
    
    init(tripService: TripService = HTTPTripService(baseURL: URL(string: "http://192.168.10.4:8000")!)) {
        self.tripService = tripService
    }


    func startSearching() {
        stopActivePolling()
        resetActiveTripUI()

        state = .searching
        incomingTrip = nil
        activeTrip = nil
        completedTrip = nil
        route = nil
        etaMinutes = nil
        distanceKm = nil
        startIncomingPolling()
    }

    func declineIncoming() {
        guard let t = incomingTrip else {
            state = .searching
            startIncomingPolling()
            return
        }

        Task {
            do {
                guard let driverId else { return }
                _ = try await tripService.cancelTrip(tripId: t.id, actorRole: .driver, actorId: driverId)
            } catch {
                print("decline failed:", error.localizedDescription)
            }

            incomingTrip = nil
            route = nil
            etaMinutes = nil
            distanceKm = nil
            state = .searching
            startIncomingPolling()
        }
    }
    

    func acceptIncoming() {
        guard let t = incomingTrip else { return }
        stopIncomingPolling()

        Task {
            do {
                guard let driverId else { return }
                let accepted = try await tripService.driverAcceptTrip(tripId: t.id, driverId: driverId)

                self.incomingTrip = nil
                self.activeTrip = accepted
                self.state = .toPickup
                self.startActivePolling(tripId: accepted.id)
            } catch {
                print("accept failed:", error.localizedDescription)
                self.startSearching()
            }
        }
    }


    func dropOffPressed() {
        guard let t = activeTrip else { return }

        Task {
            do {
                guard let driverId else { return }
                let done = try await tripService.driverCompleteTrip(tripId: t.id, driverId: driverId)
                self.completedTrip = done
                self.activeTrip = nil
                self.state = .completed
                self.route = nil
                self.etaMinutes = nil
                self.distanceKm = nil
            } catch {
                print("complete failed:", error.localizedDescription)
            }
        }
    }

    func doneAfterCompletion() {
        completedTrip = nil
        startSearching()
    }

    func onDriverLocationChanged(_ coord: CLLocationCoordinate2D?) {
        guard let coord else { return }

        if let t = activeTrip {
            Task {
                guard let driverId else { return }
                try? await tripService.updateDriverLocation(tripId: t.id, driverId: driverId, coordinate: Coordinate(coord))
            }

            switch state {
            case .toPickup:
                recalcEtaToPickup(from: coord)
            case .onTrip:
                recalcEtaToDropoff(from: coord)
            default:
                break
            }
        }
    }


    private func startActivePolling(tripId: UUID) {
        activePollTask?.cancel()
        activePollTask = Task { [weak self] in
            guard let self else { return }

            while !Task.isCancelled {
                do {
                    let updated = try await self.tripService.getTrip(tripId: tripId)
                    self.activeTrip = updated

                    if updated.status == .canceledByRider || updated.status == .canceledByDriver || updated.status == .canceledBySystem {
                        self.stopActivePolling()
                        self.resetActiveTripUI()
                        self.waitTimer?.invalidate()
                        self.waitTimer = nil
                        self.waitSecondsRemaining = nil
                        self.waitEndDate = nil

                        self.state = .searching
                        self.activeTrip = nil
                        self.startIncomingPolling()
                        
                        return
                    }

                    if updated.status == .completed {
                        self.completedTrip = updated
                        self.activeTrip = nil
                        self.state = .completed
                        return
                    }
                } catch {
                    print("active poll failed:", error.localizedDescription)
                }

                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
    }

    private func stopActivePolling() {
        activePollTask?.cancel()
        activePollTask = nil
    }


    private func startIncomingPolling() {
        stopIncomingPolling()

        incomingPollTask = Task { [weak self] in
            guard let self else { return }

            while !Task.isCancelled {
                do {
                    guard let driverId else { return }
                    let polled = try await tripService.driverPollIncomingTrip(driverId: driverId)

                    if let trip = polled {
                        if self.incomingTrip?.id != trip.id {
                            self.incomingTrip = trip
                            self.state = .incomingRequest
                            await self.recalcPreviewRouteForIncoming(trip)
                        }
                    } else {
                        // No incoming anymore (rider canceled or someone accepted)
                        if self.state == .incomingRequest {
                            self.incomingTrip = nil
                            self.route = nil
                            self.etaMinutes = nil
                            self.distanceKm = nil
                            self.state = .searching
                        }
                    }
                } catch {
                    print("poll incoming failed:", error.localizedDescription)
                }

                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
    }


    private func stopIncomingPolling() {
        incomingPollTask?.cancel()
        incomingPollTask = nil
    }

    private func recalcPreviewRouteForIncoming(_ trip: Trip) async {
        let from = trip.pickup.coordinate.cl
        let to = trip.dropoff.coordinate.cl
        let (r, _) = await DirectionsService.route(from: from, to: to)
        route = r
        if let r {
            etaMinutes = max(1, Int(r.expectedTravelTime / 60.0))
            distanceKm = r.distance / 1000.0
        }
    }

    func recalcEtaToDropoff(from driverCoord: CLLocationCoordinate2D) {
        guard let trip = activeTrip else { return }

        Task {
            let to = trip.dropoff.coordinate.cl
            let (r, _) = await DirectionsService.route(from: driverCoord, to: to)

            await MainActor.run {
                self.route = r

                if let r {
                    self.etaMinutes = max(1, Int(r.expectedTravelTime / 60.0))
                    self.distanceKm = r.distance / 1000.0
                    return
                }

                let meters = CLLocation(latitude: driverCoord.latitude, longitude: driverCoord.longitude)
                    .distance(from: CLLocation(latitude: to.latitude, longitude: to.longitude))

                let seconds = max(300, Int(Double(meters) / 7.0))
                self.etaMinutes = max(1, seconds / 60)
                self.distanceKm = meters / 1000.0
            }
        }
    }
    func recalcEtaToPickup(from driverCoord: CLLocationCoordinate2D) {
        guard let trip = activeTrip else { return }

        Task {
            let to = trip.pickup.coordinate.cl
            let (r, _) = await DirectionsService.route(from: driverCoord, to: to)

            await MainActor.run {
                self.route = r

                if let r {
                    self.etaMinutes = max(1, Int(r.expectedTravelTime / 60.0))
                    self.distanceKm = r.distance / 1000.0
                    return
                }

                let meters = CLLocation(latitude: driverCoord.latitude, longitude: driverCoord.longitude)
                    .distance(from: CLLocation(latitude: to.latitude, longitude: to.longitude))

                let seconds = max(300, Int(Double(meters) / 7.0))
                self.etaMinutes = max(1, seconds / 60)
                self.distanceKm = meters / 1000.0
            }
        }
    }
    func arrivedAtPickupPressed() {
        guard let t = activeTrip, let driverId else { return }

        Task {
            do {
                _ = try await tripService.driverArrived(tripId: t.id, driverId: driverId)
            } catch {
                print("arrived failed:", error.localizedDescription)
            }
        }

        startWaitTimer(seconds: 180)
    }

    private func startWaitTimer(seconds: Int) {
        waitTimer?.invalidate()
        waitEndDate = Date().addingTimeInterval(TimeInterval(seconds))
        waitSecondsRemaining = seconds

        waitTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            guard let end = self.waitEndDate else { return }

            let remaining = Int(end.timeIntervalSinceNow.rounded(.down))
            Task { @MainActor in
                self.waitSecondsRemaining = max(0, remaining)
                if remaining <= 0 {
                    self.waitTimer?.invalidate()
                    self.waitTimer = nil
                }
            }
        }
    }
    private func resetActiveTripUI() {
        route = nil
        etaMinutes = nil
        distanceKm = nil

        waitTimer?.invalidate()
        waitTimer = nil
        waitSecondsRemaining = nil
        waitEndDate = nil
    }
    
    func startTripPressed() {
        guard let t = activeTrip, let driverId else { return }

        Task {
            do {
                let started = try await tripService.driverStartTrip(tripId: t.id, driverId: driverId)
                self.activeTrip = started
                self.state = .onTrip

                // clear wait UI if any
                self.waitTimer?.invalidate()
                self.waitTimer = nil
                self.waitSecondsRemaining = nil
                self.waitEndDate = nil
            } catch {
                print("start trip failed:", error.localizedDescription)
            }
        }
    }


}
