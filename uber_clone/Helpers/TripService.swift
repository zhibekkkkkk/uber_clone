//
//  TripService.swift
//  uber_clone
//
//  Created by Zhibek Yessilzhan on 09.02.2026.
//

import Foundation

enum TripServiceError: Error {
    case invalidURL
    case invalidResponse
    case unauthorized
//    case notSupported
}

protocol TripService {
    func createTrip(riderId: UUID, pickup: Place, dropoff: Place, estimate: TripEstimate?) async throws -> Trip
    func getTrip(tripId: UUID) async throws -> Trip

    func driverPollIncomingTrip(driverId: UUID) async throws -> Trip?
    func driverAcceptTrip(tripId: UUID, driverId: UUID) async throws -> Trip
    func driverCompleteTrip(tripId: UUID, driverId: UUID) async throws -> Trip
    func updateDriverLocation(tripId: UUID, driverId: UUID, coordinate: Coordinate) async throws

    // If your UI still calls cancel, either implement /trips/{id}/cancel on backend
    // or stop calling it. This throws for now to match backend.
    func cancelTrip(tripId: UUID, actorRole: UserRole, actorId: UUID) async throws -> Trip
    func driverArrived(tripId: UUID, driverId: UUID) async throws -> Trip
    func driverStartTrip(tripId: UUID, driverId: UUID) async throws -> Trip

}

struct HTTPTripService: TripService {
   
    
    let baseURL: URL
    let session: URLSession

    init(baseURL: URL, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.session = session
    }

    private var decoder: JSONDecoder {
        let d = JSONDecoder()

        return d
    }

    private var encoder: JSONEncoder {
        let e = JSONEncoder()
        return e
    }

    private func authed(_ req: inout URLRequest) async throws {
        guard let header = await TokenStore.shared.getAuthHeader() else {
            throw TripServiceError.unauthorized
        }
        req.setValue(header, forHTTPHeaderField: "Authorization")
    }

    private func readOK<T: Decodable>(_ req: URLRequest, as type: T.Type) async throws -> T {
        let (data, resp) = try await session.data(for: req)
        guard let http = resp as? HTTPURLResponse else { throw TripServiceError.invalidResponse }

        guard (200...299).contains(http.statusCode) else {
            let msg = String(data: data, encoding: .utf8) ?? "HTTP \(http.statusCode)"
            if http.statusCode == 401 { throw TripServiceError.unauthorized }
            throw NSError(domain: "TripService", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: msg])
        }
        return try decoder.decode(T.self, from: data)
    }

    
    func createTrip(riderId: UUID, pickup: Place, dropoff: Place, estimate: TripEstimate?) async throws -> Trip {
        var req = URLRequest(url: baseURL.appendingPathComponent("trips"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        try await authed(&req)

        struct Body: Codable {
            var riderId: UUID
            var pickup: Place
            var dropoff: Place
            var estimate: TripEstimate
        }

        let safeEstimate = estimate ?? TripEstimate(
            distanceMeters: 0,
            durationSeconds: 0,
            price: Money(amount: 0, currency: "KZT")
        )

        req.httpBody = try encoder.encode(
            Body(riderId: riderId, pickup: pickup, dropoff: dropoff, estimate: safeEstimate)
        )

        return try await readOK(req, as: Trip.self)
    }
    func getTrip(tripId: UUID) async throws -> Trip {
        var req = URLRequest(url: baseURL.appendingPathComponent("trips/\(tripId)"))
        try await authed(&req)
        return try await readOK(req, as: Trip.self)
    }

    func driverPollIncomingTrip(driverId: UUID) async throws -> Trip? {
        var req = URLRequest(url: baseURL.appendingPathComponent("drivers/\(driverId)/incoming"))
        try await authed(&req)

        let (data, resp) = try await session.data(for: req)
        guard let http = resp as? HTTPURLResponse else { throw TripServiceError.invalidResponse }
        guard (200...299).contains(http.statusCode) else {
            if http.statusCode == 401 { throw TripServiceError.unauthorized }
            let msg = String(data: data, encoding: .utf8) ?? "HTTP \(http.statusCode)"
            throw NSError(domain: "TripService", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: msg])
        }

        let s = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
        if s == nil || s == "" || s == "null" { return nil }

        return try decoder.decode(Trip.self, from: data)
    }

    func driverAcceptTrip(tripId: UUID, driverId: UUID) async throws -> Trip {
        var req = URLRequest(url: baseURL.appendingPathComponent("trips/\(tripId)/accept"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        try await authed(&req)

        struct Body: Codable { var driverId: UUID }
        req.httpBody = try encoder.encode(Body(driverId: driverId))

        return try await readOK(req, as: Trip.self)
    }

    func driverCompleteTrip(tripId: UUID, driverId: UUID) async throws -> Trip {
        var req = URLRequest(url: baseURL.appendingPathComponent("trips/\(tripId)/complete"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        try await authed(&req)

        struct Body: Codable { var driverId: UUID }
        req.httpBody = try encoder.encode(Body(driverId: driverId))

        return try await readOK(req, as: Trip.self)
    }

    func updateDriverLocation(tripId: UUID, driverId: UUID, coordinate: Coordinate) async throws {
        var req = URLRequest(url: baseURL.appendingPathComponent("trips/\(tripId)/driverLocation"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        try await authed(&req)

        struct Body: Codable { var driverId: UUID; var coordinate: Coordinate }
        req.httpBody = try encoder.encode(Body(driverId: driverId, coordinate: coordinate))

        _ = try await readOK(req, as: OkResponse.self)
    }

    func cancelTrip(tripId: UUID, actorRole: UserRole, actorId: UUID) async throws -> Trip {
        var req = URLRequest(url: baseURL.appendingPathComponent("trips/\(tripId)/cancel"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        try await authed(&req)

        struct Body: Codable {
            let actorRole: UserRole
            let actorId: UUID
        }

        req.httpBody = try encoder.encode(Body(actorRole: actorRole, actorId: actorId))
        return try await readOK(req, as: Trip.self)
    }
    func driverArrived(tripId: UUID, driverId: UUID) async throws -> Trip {
        var req = URLRequest(url: baseURL.appendingPathComponent("trips/\(tripId)/arrived"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        try await authed(&req)

        struct Body: Codable { var driverId: UUID }
        req.httpBody = try encoder.encode(Body(driverId: driverId))

        return try await readOK(req, as: Trip.self)
    }

    func driverStartTrip(tripId: UUID, driverId: UUID) async throws -> Trip {
        var req = URLRequest(url: baseURL.appendingPathComponent("trips/\(tripId)/start"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        try await authed(&req)

        struct Body: Codable { var driverId: UUID }
        req.httpBody = try encoder.encode(Body(driverId: driverId))

        return try await readOK(req, as: Trip.self)
    }

    private struct OkResponse: Codable { let ok: Bool }
}
