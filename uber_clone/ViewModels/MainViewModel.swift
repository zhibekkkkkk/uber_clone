//
//  MainViewModel.swift
//  uber_clone
//
//  Created by Zhibek Yessilzhan on 09.02.2026.
//


import Foundation

actor TokenStore {
    static let shared = TokenStore()
    private var header: String?

    func setAccessToken(_ token: String?) {
        if let t = token, !t.isEmpty {
            header = "Bearer \(t)"
        } else {
            header = nil
        }
    }

    func getAuthHeader() -> String? { header }
}

@MainActor
final class MainViewModel: ObservableObject {
    static let shared = MainViewModel()

    // MARK: - Auth inputs
    @Published var phone: String = ""
    @Published var password: String = ""

    // Signup inputs
    @Published var fullName: String = ""
    @Published var email: String = ""                 // optional
    @Published var role: UserRole = .rider    // used for signup + UI

    // MARK: - State
    @Published private(set) var isLoggedIn: Bool = false
    @Published private(set) var currentUser: AppUser?
    @Published private(set) var accessToken: String?

    // MARK: - Errors
    @Published var showError: Bool = false
    @Published var errorMessage: String = ""

    // Backend
    private let baseURL = URL(string: "http://192.168.10.4:8000")!

    // Storage keys
    private let userKey = "currentUser"
    private let tokenKey = "accessToken"

    private init() {
        restore()

        #if DEBUG
        if currentUser == nil {
            phone = "+77001112233"       // rider demo
            password = "123456"
            fullName = "Test User"
            role = .rider
        }
        #endif
    }

    // MARK: - Actions

    func login() {
        let ph = phone.trimmingCharacters(in: .whitespacesAndNewlines)
        let pw = password.trimmingCharacters(in: .whitespacesAndNewlines)

        if ph.isEmpty { fail("Enter phone."); return }
        if pw.isEmpty { fail("Enter password."); return }

        Task {
            do {
                let res = try await loginRequest(phone: ph, password: pw)
                applyAuth(user: res.user, token: res.accessToken)
            } catch {
                fail(readable(error))
            }
        }
    }

    func signUp() {
        let ph = phone.trimmingCharacters(in: .whitespacesAndNewlines)
        let pw = password.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = fullName.trimmingCharacters(in: .whitespacesAndNewlines)
        let em = email.trimmingCharacters(in: .whitespacesAndNewlines)

        if name.isEmpty { fail("Enter full name."); return }
        if ph.isEmpty { fail("Enter phone."); return }
        if pw.count < 4 { fail("Password is too short."); return }

        Task {
            do {
                let res = try await signUpRequest(
                    fullName: name,
                    role: role,
                    phone: ph,
                    email: em.isEmpty ? nil : em,
                    password: pw
                )
                applyAuth(user: res.user, token: res.accessToken)
            } catch {
                fail(readable(error))
            }
        }
    }

    func logout() {
        UserDefaults.standard.removeObject(forKey: userKey)
        UserDefaults.standard.removeObject(forKey: tokenKey)

        currentUser = nil
        accessToken = nil
        isLoggedIn = false

        Task { await TokenStore.shared.setAccessToken(nil) }
    }

    // MARK: - Networking DTOs

    private struct LoginRequestBody: Codable {
        let phone: String
        let password: String
    }

    private struct SignUpRequestBody: Codable {
        let role: UserRole
        let fullName: String
        let phone: String
        let email: String?
        let password: String
    }

    private struct AuthResponseBody: Codable {
        let user: AppUser
        let accessToken: String
    }

    private func loginRequest(phone: String, password: String) async throws -> AuthResponseBody {
        var req = URLRequest(url: baseURL.appendingPathComponent("auth/login"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONEncoder().encode(LoginRequestBody(phone: phone, password: password))

        return try await send(req, decodeAs: AuthResponseBody.self)
    }

    private func signUpRequest(fullName: String, role: UserRole, phone: String, email: String?, password: String) async throws -> AuthResponseBody {
        var req = URLRequest(url: baseURL.appendingPathComponent("auth/signup"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONEncoder().encode(
            SignUpRequestBody(role: role, fullName: fullName, phone: phone, email: email, password: password)
        )

        return try await send(req, decodeAs: AuthResponseBody.self)
    }

    private func send<T: Decodable>(_ req: URLRequest, decodeAs: T.Type) async throws -> T {
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse else { throw URLError(.badServerResponse) }

        guard (200...299).contains(http.statusCode) else {
            let msg = String(data: data, encoding: .utf8) ?? "HTTP \(http.statusCode)"
            throw NSError(domain: "API", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: msg])
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(T.self, from: data)
    }

    // MARK: - Apply + Persist

    private func applyAuth(user: AppUser, token: String) {
        currentUser = user
        accessToken = token
        isLoggedIn = true

        // keep UI role aligned too
        role = user.role
        fullName = user.fullName
        phone = user.phone ?? phone
        email = user.email ?? email

        persist(user: user, token: token)
        Task { await TokenStore.shared.setAccessToken(token) }
    }

    private func persist(user: AppUser, token: String) {
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601

        if let userData = try? enc.encode(user) {
            UserDefaults.standard.set(userData, forKey: userKey)
        }
        UserDefaults.standard.set(token, forKey: tokenKey)
    }

    private func restore() {
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601

        if let token = UserDefaults.standard.string(forKey: tokenKey) {
            accessToken = token
            Task { await TokenStore.shared.setAccessToken(token) }
        }

        if let data = UserDefaults.standard.data(forKey: userKey),
           let u = try? dec.decode(AppUser.self, from: data) {
            currentUser = u
            role = u.role
            fullName = u.fullName
            phone = u.phone ?? phone
            email = u.email ?? email
        }

        isLoggedIn = (currentUser != nil && accessToken != nil)
    }

    private func fail(_ msg: String) {
        errorMessage = msg
        showError = true
    }

    private func readable(_ error: Error) -> String {
        let msg = (error as NSError).localizedDescription
        return msg.isEmpty ? "Request failed." : msg
    }
}
