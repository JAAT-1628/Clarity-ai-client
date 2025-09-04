//
//  UserUseCase.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 11/09/25.
//

import Foundation

// MARK: - UserUseCase Protocol
protocol UserUseCaseProtocol {
    func updateProfile(username: String, email: String) async throws -> User
    func getUserUsageStats() async throws -> UsageStats
    func refreshUserData() async throws -> User
    func canMakeAPIRequest() async throws -> Bool
    func getRemainingRequests() async throws -> Int64
    func getTimeUntilReset() async throws -> TimeInterval
}

final class UserUseCase: UserUseCaseProtocol {
    private let authRepository: AuthRepositoryProtocol
    private let userRepository: UserRepositoryProtocol
    
    init(authRepository: AuthRepositoryProtocol = AuthRepository(), userRepository: UserRepositoryProtocol = UserRepository()) {
        self.authRepository = authRepository
        self.userRepository = userRepository
    }
    
    func updateProfile(username: String, email: String) async throws -> User {
        guard let user = authRepository.getUser() else {
            throw UserUseCaseError.notLoggedIn
        }
        
        try validateProfileInputs(username: username, email: email, currentUser: user)
        
        do {
            let updatedUser = try await userRepository.updateUserProfile(
                username: username.trimmingCharacters(in: .whitespacesAndNewlines),
                email: email.trimmingCharacters(in: .whitespacesAndNewlines)
            )
            return updatedUser
        } catch {
            throw mapNetworkError(error)
        }
    }
    
    func getUserUsageStats() async throws -> UsageStats {
        guard let user = authRepository.getUser() else {
            throw UserUseCaseError.notLoggedIn
        }
        
        do {
            let usageStats = try await userRepository.getUserUsageStats(userID: user.id)
            return usageStats
        } catch let error as NetworkError {
            switch error {
            case .unauthorized:
                throw UserUseCaseError.sessionExpired
            case .noInternetConnection:
                return try UsageStats(from: user as! Decoder)
            default:
                throw mapNetworkError(error)
            }
        } catch {
            throw mapNetworkError(error)
        }
    }
    
    func refreshUserData() async throws -> User {
        guard (authRepository.getUser()) != nil else {
            throw UserUseCaseError.notLoggedIn
        }
        
        do {
            let refreshedUser = try await userRepository.refreshUserData()
            return refreshedUser
        } catch let error as NetworkError {
            switch error {
            case .unauthorized:
                authRepository.clearUserSession()
                throw UserUseCaseError.sessionExpired
            default:
                throw mapNetworkError(error)
            }
        } catch {
            throw mapNetworkError(error)
        }
    }
    
    func canMakeAPIRequest() async throws -> Bool {
        let stats = try await getUserUsageStats()
        return stats.remainingRequests > 0
    }
    
    func getRemainingRequests() async throws -> Int64 {
        let stats = try await getUserUsageStats()
        return stats.remainingRequests
    }
    
    func getTimeUntilReset() async throws -> TimeInterval {
        let stats = try await getUserUsageStats()
        return stats.timeUntilReset
    }
    
    // MARK: - Reusable Validation Methods
    private func validateProfileInputs(username: String, email: String, currentUser: User) throws {
        let trimmedUsername = username.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        
        if trimmedUsername == currentUser.username && trimmedEmail == currentUser.email {
            throw UserUseCaseError.noChanges
        }
        
        try validateUsername(trimmedUsername)
        try validateEmail(trimmedEmail)
    }
    
    private func validateUsername(_ username: String) throws {
        guard !username.isEmpty else {
            throw UserUseCaseError.emptyUsername
        }
        
        guard username.count >= 3 else {
            throw UserUseCaseError.usernameTooShort
        }
        
        guard username.count <= 50 else {
            throw UserUseCaseError.usernameTooLong
        }
        
        guard isValidUsername(username) else {
            throw UserUseCaseError.invalidUsernameFormat
        }
    }
    
    private func validateEmail(_ email: String) throws {
        guard !email.isEmpty else {
            throw UserUseCaseError.emptyEmail
        }
        
        guard isValidEmail(email) else {
            throw UserUseCaseError.invalidEmailFormat
        }
    }
    
    // MARK: - Reusable Helper Methods
    private func isValidUsername(_ username: String) -> Bool {
        let usernameRegex = "^[a-zA-Z0-9_-]+$"
        return NSPredicate(format: "SELF MATCHES %@", usernameRegex).evaluate(with: username)
    }
    
    private func isValidEmail(_ email: String) -> Bool {
        let emailRegex = "^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}$"
        return NSPredicate(format: "SELF MATCHES %@", emailRegex).evaluate(with: email)
    }
    
    private func mapNetworkError(_ error: Error) -> Error {
        if let networkError = error as? NetworkError {
            switch networkError {
            case .userAlreadyExists:
                return UserUseCaseError.emailAlreadyExists
            case .badRequest:
                return UserUseCaseError.invalidInput
            case .unauthorized:
                return UserUseCaseError.sessionExpired
            case .noInternetConnection:
                return UserUseCaseError.noInternetConnection
            case .serverError:
                return UserUseCaseError.serverError
            default:
                return UserUseCaseError.unknownError(networkError.localizedDescription)
            }
        }
        return UserUseCaseError.unknownError(error.localizedDescription)
    }
    
    // MARK: - Private Helper Methods
    private func getProfileChanges(oldUser: User, newUser: User) -> [String: Any] {
        var changes: [String: Any] = [:]
        
        if oldUser.username != newUser.username {
            changes["username_changed"] = true
        }
        
        if oldUser.email != newUser.email {
            changes["email_changed"] = true
        }
        
        return changes
    }
}

// MARK: - UserUseCase Errors
enum UserUseCaseError: Error, LocalizedError {
    // Profile errors
    case notLoggedIn
    case sessionExpired
    case noChanges
    case emptyUsername
    case emptyEmail
    case usernameTooShort
    case usernameTooLong
    case invalidUsernameFormat
    case invalidEmailFormat
    case emailAlreadyExists
    
    // General errors
    case invalidInput
    case noInternetConnection
    case serverError
    case unknownError(String)
    
    var errorDescription: String? {
        switch self {
        case .notLoggedIn:
            return "Please log in to continue"
        case .sessionExpired:
            return "Your session has expired. Please log in again"
        case .noChanges:
            return "No changes were made to your profile"
        case .emptyUsername:
            return "Username cannot be empty"
        case .emptyEmail:
            return "Email cannot be empty"
        case .usernameTooShort:
            return "Username must be at least 3 characters"
        case .usernameTooLong:
            return "Username cannot exceed 50 characters"
        case .invalidUsernameFormat:
            return "Username can only contain letters, numbers, underscores, and hyphens"
        case .invalidEmailFormat:
            return "Please enter a valid email address"
        case .emailAlreadyExists:
            return "This email is already associated with another account"
        case .invalidInput:
            return "Please check your input and try again"
        case .noInternetConnection:
            return "No internet connection available"
        case .serverError:
            return "Server error. Please try again later"
        case .unknownError(let message):
            return "An error occurred: \(message)"
        }
    }
    
    var recoverySuggestion: String? {
        switch self {
        case .sessionExpired:
            return "Please log in again to continue"
        case .emailAlreadyExists:
            return "Try using a different email address"
        case .noInternetConnection:
            return "Check your internet connection and try again"
        case .serverError:
            return "Wait a moment and try again"
        default:
            return "Please try again"
        }
    }
}
