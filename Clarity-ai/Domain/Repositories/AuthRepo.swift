//
//  AuthRepo.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 11/09/25.
//

import Foundation

protocol AuthRepositoryProtocol {
    func register(username: String, email: String, password: String) async throws -> AuthResponse
    func login(email: String, password: String) async throws -> AuthResponse
    func logout() async throws
    func getUser() -> User?
    func saveUserSession(_ response: AuthResponse)
    func clearUserSession()
    func isLoggedIn() -> Bool
}

final class AuthRepository: AuthRepositoryProtocol {
    private let httpClient: HTTPClient
    
    init(httpClient: HTTPClient = .shared) {
        self.httpClient = httpClient
    }
    
    func register(username: String, email: String, password: String) async throws -> AuthResponse {
        guard !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw NetworkError.badRequest
        }
        
        guard isValidEmail(email) else {
            throw NetworkError.badRequest
        }
        
        guard password.count >= 8 else {
            throw NetworkError.badRequest
        }
        
        let endpoint = AuthEndpoint.register(
            username: username.trimmingCharacters(in: .whitespacesAndNewlines),
            email: email.trimmingCharacters(in: .whitespacesAndNewlines),
            password: password
        )
        let resource = endpoint.resource(for: AuthResponse.self)
        
        do {
            let response = try await httpClient.load(resource)
            saveUserSession(response)

            NotificationCenter.default.post(
                name: NSNotification.Name("UserDidRegister"),
                object: response.user
            )
            
            return response
        } catch let error as NetworkError {
            switch error {
            case .errorResponse(let errorResponse):
                if let message = errorResponse.message, message.contains("already exists") {
                    throw NetworkError.userAlreadyExists
                }
                throw error
            default:
                throw error
            }
        }
    }
    
    func login(email: String, password: String) async throws -> AuthResponse {
        guard isValidEmail(email) else {
            throw NetworkError.invalidCredentials
        }
        
        guard !password.isEmpty else {
            throw NetworkError.invalidCredentials
        }
        
        let endpoint = AuthEndpoint.login(
            email: email.trimmingCharacters(in: .whitespacesAndNewlines),
            password: password
        )
        let resource = endpoint.resource(for: AuthResponse.self)
        
        do {
            let response = try await httpClient.load(resource)
            saveUserSession(response)
            
            NotificationCenter.default.post(
                name: NSNotification.Name("UserDidLogin"),
                object: response.user
            )
            
            return response
        } catch let error as NetworkError {
            switch error {
            case .errorResponse(let errorResponse):
                if let message = errorResponse.message,
                   message.contains("invalid") || message.contains("password") || message.contains("not found") {
                    throw NetworkError.invalidCredentials
                }
                throw error
            case .unauthorized:
                throw NetworkError.invalidCredentials
            default:
                throw error
            }
        }
    }
    
    func logout() async throws {
        if let user = getUser() {
            NotificationCenter.default.post(
                name: NSNotification.Name("UserDidLogout"),
                object: user
            )
        }
        
        clearUserSession()
    }
    
    func getUser() -> User? {
        guard let userData = UserDefaults.standard.data(forKey: "user") else {
            return nil
        }
        
        do {
            let decoder = JSONDecoder()
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS'Z'"
            formatter.timeZone = TimeZone(secondsFromGMT: 0)
            decoder.dateDecodingStrategy = .formatted(formatter)
            decoder.keyDecodingStrategy = .convertFromSnakeCase
            
            return try decoder.decode(User.self, from: userData)
        } catch {
            UserDefaults.standard.removeObject(forKey: "user")
            return nil
        }
    }
    
    func saveUserSession(_ response: AuthResponse) {
        Keychain.shared.save(response.token, for: "auth_token")
        Keychain.shared.save(response.user.email, for: "user_email")
    
        do {
            let encoder = JSONEncoder()
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS'Z'"
            formatter.timeZone = TimeZone(secondsFromGMT: 0)
            encoder.dateEncodingStrategy = .formatted(formatter)
            encoder.keyEncodingStrategy = .convertToSnakeCase
            
            let userData = try encoder.encode(response.user)
            UserDefaults.standard.set(userData, forKey: "user")
            UserDefaults.standard.set(Date(), forKey: "lastLoginDate")
            UserDefaults.standard.set(response.user.plan, forKey: "user_plan")
            UserDefaults.standard.set(response.user.id, forKey: "user_id")
            
        } catch {
            print("Failed to save user data: \(error)")
        }
    }
    
    func clearUserSession() {
        Keychain.shared.deleteAll()
        UserDefaults.standard.removeObject(forKey: "user")
        UserDefaults.standard.removeObject(forKey: "lastLoginDate")
        UserDefaults.standard.removeObject(forKey: "user_plan")
        UserDefaults.standard.removeObject(forKey: "user_id")
    }
    
    func isLoggedIn() -> Bool {
        guard let token = Keychain.shared.get("auth_token"), !token.isEmpty else {
            return false
        }
        
        guard getUser() != nil else {
            return false
        }
        
        return true
    }
    
    // MARK: - Token Management
    func getAuthToken() -> String? {
        return Keychain.shared.get("auth_token")
    }
    
    func hasValidSession() -> Bool {
        return isLoggedIn()
    }
    
    // MARK: - Private Methods
    private func isValidEmail(_ email: String) -> Bool {
        let emailRegex = "^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}$"
        let predicate = NSPredicate(format: "SELF MATCHES %@", emailRegex)
        return predicate.evaluate(with: email)
    }
}

