//
//  PaymentService.swift
//  uber_clone
//
//  Created by Zhibek Yessilzhan on 09.02.2026.
//

import Foundation

protocol PaymentService {
    func list() async throws -> [PaymentModel]
    func add(name: String, cardNumber: String, month: String, year: String) async throws
    func remove(id: Int) async throws
}

// MARK: - Mock (works offline)
struct MockPaymentService: PaymentService {
    private static var storage: [PaymentModel] = [
        PaymentModel(dict: [
            "pay_id": 1,
            "name": "Card1",
            "card_number": "4444444444444444",
            "card_year": "2026",
            "card_month": "02",
            "is_default": 1
        ]),
        PaymentModel(dict: [
            "pay_id": 2,
            "name": "Card2",
            "card_number": "4444444444448888",
            "card_year": "2028",
            "card_month": "06",
            "is_default": 0
        ])
    ]

    func list() async throws -> [PaymentModel] {
        Self.storage
    }

    func add(name: String, cardNumber: String, month: String, year: String) async throws {
        let nextId = (Self.storage.map(\.id).max() ?? 0) + 1
        let model = PaymentModel(dict: [
            "pay_id": nextId,
            "name": name,
            "card_number": cardNumber,
            "card_year": year,
            "card_month": month
        ])
        Self.storage.insert(model, at: 0)
    }

    func remove(id: Int) async throws {
        Self.storage.removeAll { $0.id == id }
    }
}

// MARK: - HTTP (use Postman mock server)
struct HTTPPaymentService: PaymentService {
    let baseURL: URL
    let session: URLSession = .shared

    // Endpoints you can mirror in Postman:
    // GET    /payment_methods
    // POST   /payment_methods
    // DELETE /payment_methods/{id}

    func list() async throws -> [PaymentModel] {
        var req = URLRequest(url: baseURL.appendingPathComponent("payment_methods"))
        req.httpMethod = "GET"

        let (data, _) = try await session.data(for: req)
        let obj = try JSONSerialization.jsonObject(with: data) as? [Any] ?? []
        return obj.compactMap { item in
            PaymentModel(dict: item as? NSDictionary ?? [:])
        }
    }

    func add(name: String, cardNumber: String, month: String, year: String) async throws {
        var req = URLRequest(url: baseURL.appendingPathComponent("payment_methods"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "name": name,
            "card_number": cardNumber,
            "card_month": month,
            "card_year": year
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        _ = try await session.data(for: req)
    }

    func remove(id: Int) async throws {
        var req = URLRequest(url: baseURL.appendingPathComponent("payment_methods/\(id)"))
        req.httpMethod = "DELETE"
        _ = try await session.data(for: req)
    }
}
