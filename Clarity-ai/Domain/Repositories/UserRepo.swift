//
//  UserRepo.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 11/09/25.
//

import Foundation


protocol UserRepositoryProtocol {
    func getUserProfile(userID: String) async throws -> User
    func updateUserProfile(username: String, email: String) async throws -> User
    func getUserUsageStats(userID: String) async throws -> UsageStats
    func refreshUserData() async throws -> User
}


final class UserRepository: UserRepositoryProtocol {
    private let httpClient: HTTPClient
    private let authRepository: AuthRepositoryProtocol
    
    init(httpClient: HTTPClient = .shared, authRepository: AuthRepositoryProtocol = AuthRepository()) {
        self.httpClient = httpClient
        self.authRepository = authRepository
    }
    
    func getUserProfile(userID: String) async throws -> User {
        let endpoint = UserEndpoint.getProfile(userID: userID)
        let resource = endpoint.resource(for: GetProfileResponse.self)
        
        do {
            let response = try await httpClient.load(resource)
            
            if let user = authRepository.getUser(), user.id == userID {
                updateCachedUser(response.user)
            }
            
            return response.user
        } catch let error as NetworkError {
            switch error {
            case .unauthorized:
                authRepository.clearUserSession()
                throw NetworkError.unauthorized
            default:
                throw error
            }
        }
    }
    
    func updateUserProfile(username: String, email: String) async throws -> User {
        guard !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw NetworkError.badRequest
        }
        
        guard isValidEmail(email) else {
            throw NetworkError.badRequest
        }
        
        let endpoint = UserEndpoint.updateProfile(username: username, email: email)
        let resource = endpoint.resource(for: UpdateProfileResponse.self)
        
        do {
            let response = try await httpClient.load(resource)
            updateCachedUser(response.user)
            
            if response.user.email != email {
                Keychain.shared.save(response.user.email, for: "user_email")
            }
            
            return response.user
        } catch let error as NetworkError {
            switch error {
            case .errorResponse(let errorResponse):
                if let message = errorResponse.message {
                    if message.contains("already exists") || message.contains("email") {
                        throw NetworkError.userAlreadyExists
                    }
                }
                throw error
            case .unauthorized:
                authRepository.clearUserSession()
                throw NetworkError.unauthorized
            default:
                throw error
            }
        }
    }
    
    func getUserUsageStats(userID: String) async throws -> UsageStats {
        let endpoint = UserEndpoint.getUserUsage(userID: userID)
        let resource = endpoint.resource(for: GetUsageResponse.self)
        
        do {
            let response = try await httpClient.load(resource)
            return response.usage
        } catch let error as NetworkError {
            switch error {
            case .unauthorized:
                authRepository.clearUserSession()
                throw NetworkError.unauthorized
            default:
                if let user = authRepository.getUser(), user.id == userID {
                    return usageStats(from: user)
                }
                throw error
            }
        }
    }
    
    func refreshUserData() async throws -> User {
        guard let user = authRepository.getUser() else {
            throw NetworkError.unauthorized
        }
        
        return try await getUserProfile(userID: user.id)
    }
    
    // MARK: - Private Methods
    private func updateCachedUser(_ user: User) {
        do {
            let encoder = JSONEncoder()
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS'Z'"
            formatter.timeZone = TimeZone(secondsFromGMT: 0)
            encoder.dateEncodingStrategy = .formatted(formatter)
            encoder.keyEncodingStrategy = .convertToSnakeCase
            
            let userData = try encoder.encode(user)
            UserDefaults.standard.set(userData, forKey: "user")
            
            NotificationCenter.default.post(
                name: NSNotification.Name("UserDataUpdated"),
                object: user
            )
        } catch {
            print("Failed to update cached user: \(error)")
        }
    }
    
    private func isValidEmail(_ email: String) -> Bool {
        let emailRegex = "^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}$"
        let predicate = NSPredicate(format: "SELF MATCHES %@", emailRegex)
        return predicate.evaluate(with: email)
    }
    
    private func usageStats(from user: User) -> UsageStats {
        let plan = UserPlan(rawValue: user.plan) ?? .free
        let dailyLimit = plan.dailyLimit
        let currentUsage = Int64(user.apiUsageCount) ?? 0
        let resetDate = user.apiUsageResetDate
        
        let usagePercentage: Double
        if dailyLimit > 0 {
            usagePercentage = min(100.0, max(0.0, (Double(currentUsage) / Double(dailyLimit)) * 100.0))
        } else {
            usagePercentage = 0.0
        }
        
        let remainingRequests = max(0, dailyLimit - currentUsage)
        let timeUntilReset = max(0, resetDate.timeIntervalSinceNow)
        
        return UsageStats(
            currentUsage: currentUsage,
            dailyLimit: dailyLimit,
            resetDate: resetDate,
            usagePercentage: usagePercentage,
            remainingRequests: remainingRequests,
            timeUntilReset: timeUntilReset
        )
    }
}

// MARK: - Repository Extensions
extension UserRepository {
    func getUserUsageStats() async throws -> UsageStats {
        guard let user = authRepository.getUser() else {
            throw NetworkError.unauthorized
        }
        return try await getUserUsageStats(userID: user.id)
    }
    
    func updateCurrentUserProfile(username: String, email: String) async throws -> User {
        guard (authRepository.getUser()) != nil else {
            throw NetworkError.unauthorized
        }
        return try await updateUserProfile(username: username, email: email)
    }
    
    func canMakeAPIRequest() async throws -> Bool {
        let stats = try await getUserUsageStats()
        return stats.remainingRequests > 0
    }
}

