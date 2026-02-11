//
//  Models.swift
//  uber_clone
//
//  Created by Zhibek Yessilzhan on 04.02.2026.
//

import Foundation
import CoreLocation

// MARK: - Common

enum UserRole: String, Codable {
    case rider
    case driver
}

struct AppUser: Codable, Identifiable, Equatable {
    let id: UUID
    var role: UserRole
    var fullName: String
    var phone: String?
    var email: String?
    var createdAt: Date
}

struct Coordinate: Codable, Equatable {
    var lat: Double
    var lon: Double
    
    init(lat: Double, lon: Double) {
        self.lat = lat
        self.lon = lon
    }
    
    init(_ cl: CLLocationCoordinate2D) {
        self.lat = cl.latitude
        self.lon = cl.longitude
    }
    
    var cl: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }
}

struct Place: Codable, Equatable {
    var title: String
    var subtitle: String?
    var coordinate: Coordinate
}

struct Money: Codable, Equatable {
    var amount: Decimal
    var currency: String         // "KZT"
}


// MARK: - Location Updates (for polling or WS)


