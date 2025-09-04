//
// AuthUseCase.swift
// ClarityAI
//
// Created by Riptik Jhajhria on 11/09/25.
//

import Foundation

// MARK: - AuthUseCase Protocol
protocol AuthUseCaseProtocol {
    func register(username: String, email: String, password: String) async throws -> User
    func login(email: String, password: String) async throws -> User
    func logout() async throws
    func validateSession() -> Bool
    func getUser() -> User?
}

final class AuthUseCase: AuthUseCaseProtocol {
    private let authRepository: AuthRepositoryProtocol
    private let userRepository: UserRepositoryProtocol
    
    init(authRepository: AuthRepositoryProtocol = AuthRepository(), userRepository: UserRepositoryProtocol = UserRepository()) {
        self.authRepository = authRepository
        self.userRepository = userRepository
    }
    
    func register(username: String, email: String, password: String) async throws -> User {
        try validateRegistrationInputs(username: username, email: email, password: password)
        
        do {
            let authResponse = try await authRepository.register(
                username: username.trimmingCharacters(in: .whitespacesAndNewlines),
                email: email.trimmingCharacters(in: .whitespacesAndNewlines),
                password: password
            )
            
            let updatedUser = try await userRepository.getUserProfile(userID: authResponse.user.id)
            
            return updatedUser
        } catch {
            throw mapNetworkError(error)
        }
    }
    
    func login(email: String, password: String) async throws -> User {
        try validateLoginInputs(email: email, password: password)
        
        do {
            let authResponse = try await authRepository.login(
                email: email.trimmingCharacters(in: .whitespacesAndNewlines),
                password: password
            )
            
            let updatedUser = try await userRepository.getUserProfile(userID: authResponse.user.id)
            
            return updatedUser
        } catch {
            throw mapNetworkError(error)
        }
    }
    
    func logout() async throws {
        do {
            try await authRepository.logout()
            await cleanupUserSession()
        } catch {
            authRepository.clearUserSession()
            await cleanupUserSession()
            throw AuthUseCaseError.logoutFailed(error.localizedDescription)
        }
    }
    
    func validateSession() -> Bool {
        return authRepository.isLoggedIn()
    }
    
    func getUser() -> User? {
        return authRepository.getUser()
    }
    
    // MARK: - Validation Methods
    
    private func validateRegistrationInputs(username: String, email: String, password: String) throws {
        try validateUsername(username)
        try validateEmail(email)
        try validatePassword(password, isRegistration: true)
    }
    
    private func validateLoginInputs(email: String, password: String) throws {
        try validateEmail(email)
        try validatePassword(password, isRegistration: false)
    }
    
    private func validateUsername(_ username: String) throws {
        let trimmed = username.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard !trimmed.isEmpty else {
            throw AuthUseCaseError.emptyUsername
        }
        
        guard trimmed.count >= 3 else {
            throw AuthUseCaseError.usernameTooShort
        }
        
        guard trimmed.count <= 50 else {
            throw AuthUseCaseError.usernameTooLong
        }
    }
    
    private func validateEmail(_ email: String) throws {
        let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard !trimmed.isEmpty else {
            throw AuthUseCaseError.emptyEmail
        }
        
        guard isValidEmail(trimmed) else {
            throw AuthUseCaseError.invalidEmailFormat
        }
    }
    
    private func validatePassword(_ password: String, isRegistration: Bool) throws {
        guard !password.isEmpty else {
            throw AuthUseCaseError.emptyPassword
        }
        
        let minLength = isRegistration ? 8 : 1
        guard password.count >= minLength else {
            throw AuthUseCaseError.passwordTooShort
        }
        
        guard password.count <= 128 else {
            throw AuthUseCaseError.passwordTooLong
        }
        
        if isRegistration && !isStrongPassword(password) {
            throw AuthUseCaseError.passwordTooWeak
        }
    }
    
    // MARK: - Helper Methods
    private func isValidEmail(_ email: String) -> Bool {
        let emailRegex = "^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}$"
        return NSPredicate(format: "SELF MATCHES %@", emailRegex).evaluate(with: email)
    }
    
    private func isStrongPassword(_ password: String) -> Bool {
        let hasUppercase = password.range(of: "[A-Z]", options: .regularExpression) != nil
        let hasLowercase = password.range(of: "[a-z]", options: .regularExpression) != nil
        let hasNumber = password.range(of: "[0-9]", options: .regularExpression) != nil
        
        return hasUppercase && hasLowercase && hasNumber
    }
    
    private func mapNetworkError(_ error: Error) -> Error {
        if let networkError = error as? NetworkError {
            switch networkError {
            case .userAlreadyExists:
                return AuthUseCaseError.emailAlreadyExists
            case .invalidCredentials:
                return AuthUseCaseError.invalidCredentials
            case .badRequest:
                return AuthUseCaseError.invalidInput
            case .noInternetConnection:
                return AuthUseCaseError.noInternetConnection
            case .serverError:
                return AuthUseCaseError.serverError
            case .unauthorized:
                return AuthUseCaseError.invalidCredentials
            default:
                return AuthUseCaseError.unknownError(networkError.localizedDescription)
            }
        }
        return AuthUseCaseError.unknownError(error.localizedDescription)
    }
    
    // MARK: - Private Helper Methods
    private func cleanupUserSession() async {
        UserDefaults.standard.removeObject(forKey: "recentSearches")
        UserDefaults.standard.removeObject(forKey: "uploadQueue")
        
        await clearTemporaryFiles()
        
        print("User session cleanup completed")
    }
    
    private func clearTemporaryFiles() async {
        let tempDirectory = NSTemporaryDirectory()
        let fileManager = FileManager.default
        
        do {
            let tempFiles = try fileManager.contentsOfDirectory(atPath: tempDirectory)
            for file in tempFiles {
                if file.hasPrefix("clarity_temp_") {
                    let filePath = (tempDirectory as NSString).appendingPathComponent(file)
                    try fileManager.removeItem(atPath: filePath)
                }
            }
        } catch {
            print("Failed to clear temp files: \(error)")
        }
    }
}

// MARK: - AuthUseCase Errors
enum AuthUseCaseError: Error, LocalizedError {
    // Username errors
    case emptyUsername
    case usernameTooShort
    case usernameTooLong
    
    // Email errors
    case emptyEmail
    case invalidEmailFormat
    case emailAlreadyExists
    
    // Password errors
    case emptyPassword
    case passwordTooShort
    case passwordTooLong
    case passwordTooWeak
    
    // Auth errors
    case invalidCredentials
    case invalidInput
    case noInternetConnection
    case serverError
    case logoutFailed(String)
    case unknownError(String)
    
    var errorDescription: String? {
        switch self {
        case .emptyUsername:
            return "Username is required"
        case .usernameTooShort:
            return "Username must be at least 3 characters"
        case .usernameTooLong:
            return "Username cannot exceed 50 characters"
        case .emptyEmail:
            return "Email address is required"
        case .invalidEmailFormat:
            return "Please enter a valid email address"
        case .emailAlreadyExists:
            return "An account with this email already exists"
        case .emptyPassword:
            return "Password is required"
        case .passwordTooShort:
            return "Password must be at least 6 characters"
        case .passwordTooLong:
            return "Password cannot exceed 128 characters"
        case .passwordTooWeak:
            return "Password must contain at least one uppercase letter, one lowercase letter, and one number"
        case .invalidCredentials:
            return "Invalid email or password"
        case .invalidInput:
            return "Please check your input and try again"
        case .noInternetConnection:
            return "No internet connection available"
        case .serverError:
            return "Server error. Please try again later"
        case .logoutFailed(let message):
            return "Logout failed: \(message)"
        case .unknownError(let message):
            return "An error occurred: \(message)"
        }
    }
    
    var recoverySuggestion: String? {
        switch self {
        case .emailAlreadyExists:
            return "Try logging in instead, or use a different email address"
        case .passwordTooWeak:
            return "Include uppercase letters, lowercase letters, and numbers"
        case .invalidCredentials:
            return "Double-check your email and password"
        case .noInternetConnection:
            return "Check your internet connection and try again"
        case .serverError:
            return "Wait a moment and try again"
        default:
            return "Please try again"
        }
    }
}
