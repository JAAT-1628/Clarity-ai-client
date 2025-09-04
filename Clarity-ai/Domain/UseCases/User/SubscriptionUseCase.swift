//
//  SubscriptionUseCase.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 27/09/25.
//

import Foundation

protocol SubscriptionUseCaseProtocol {
    func getCurrentSubscription() async throws -> GetSubscriptionResponse
    func upgradeToplan(_ plan: UserPlan) async throws -> String
    func cancelSubscription() async throws -> String
    func getSubscriptionStatus() -> SubscriptionInfo
    func canUpgradeTo(_ plan: UserPlan) -> Bool
    func validatePlanUpgrade(_ targetPlan: UserPlan) -> PlanUpgradeError?
}

final class SubscriptionUseCase: SubscriptionUseCaseProtocol {
    private let subscriptionRepository: SubscriptionRepository
    private let authRepository: AuthRepositoryProtocol
    
    init(subscriptionRepository: SubscriptionRepository = SubscriptionRepository(), authRepository: AuthRepositoryProtocol = AuthRepository()) {
        self.subscriptionRepository = subscriptionRepository
        self.authRepository = authRepository
    }
    
    func getCurrentSubscription() async throws -> GetSubscriptionResponse {
        guard authRepository.isLoggedIn() else {
            throw SubscriptionError.userNotAuthenticated
        }
        
        do {
            let subscription = try await subscriptionRepository.getUserSubscription()
            return subscription
        } catch let error as NetworkError {
            switch error {
            case .unauthorized:
                authRepository.clearUserSession()
                throw SubscriptionError.userNotAuthenticated
            case .noInternetConnection:
                throw SubscriptionError.noInternetConnection
            case .serverError:
                throw SubscriptionError.serverError
            default:
                throw SubscriptionError.unknownError(error.localizedDescription)
            }
        } catch {
            throw SubscriptionError.unknownError(error.localizedDescription)
        }
    }
    
    func upgradeToplan(_ plan: UserPlan) async throws -> String {
        guard authRepository.isLoggedIn() else {
            throw SubscriptionError.userNotAuthenticated
        }
        
        let validationError = validatePlanUpgrade(plan)
        if let error = validationError {
            throw error
        }
        
        do {
            let checkoutResponse = try await subscriptionRepository.createCheckoutSession(for: plan)
            return checkoutResponse.checkoutUrl
        } catch let error as NetworkError {
            switch error {
            case .unauthorized:
                authRepository.clearUserSession()
                throw SubscriptionError.userNotAuthenticated
            case .badRequest:
                throw SubscriptionError.invalidPlan
            case .noInternetConnection:
                throw SubscriptionError.noInternetConnection
            case .serverError:
                throw SubscriptionError.serverError
            default:
                throw SubscriptionError.upgradeProcessFailed(error.localizedDescription)
            }
        } catch {
            throw SubscriptionError.upgradeProcessFailed(error.localizedDescription)
        }
    }
    
    func cancelSubscription() async throws -> String {
        guard authRepository.isLoggedIn() else {
            throw SubscriptionError.userNotAuthenticated
        }
        
        guard subscriptionRepository.hasActiveSubscription() else {
            throw SubscriptionError.noActiveSubscription
        }
        
        do {
            let response = try await subscriptionRepository.cancelSubscription()
            
            if response.success {
                return response.message
            } else {
                throw SubscriptionError.cancellationFailed(response.message)
            }
        } catch let error as NetworkError {
            switch error {
            case .unauthorized:
                authRepository.clearUserSession()
                throw SubscriptionError.userNotAuthenticated
            case .noInternetConnection:
                throw SubscriptionError.noInternetConnection
            case .serverError:
                throw SubscriptionError.serverError
            default:
                throw SubscriptionError.cancellationFailed(error.localizedDescription)
            }
        } catch {
            throw SubscriptionError.cancellationFailed(error.localizedDescription)
        }
    }
    
    func getSubscriptionStatus() -> SubscriptionInfo {
        let currentPlan = subscriptionRepository.getUserPlan()
        let hasActiveSubscription = subscriptionRepository.hasActiveSubscription()
        
        return SubscriptionInfo(
            currentPlan: currentPlan,
            isActive: hasActiveSubscription,
            canUpgrade: !subscriptionRepository.getUpgradeOptions(from: currentPlan).isEmpty,
            daysRemaining: calculateDaysRemaining()
        )
    }
    
    func canUpgradeTo(_ plan: UserPlan) -> Bool {
        let currentPlan = subscriptionRepository.getUserPlan()
        return subscriptionRepository.canUpgradeToPlan(plan) && currentPlan != plan
    }
    
    func validatePlanUpgrade(_ targetPlan: UserPlan) -> PlanUpgradeError? {
        let currentPlan = subscriptionRepository.getUserPlan()
        
        // Cannot upgrade to free plan
        if targetPlan == .free {
            return .cannotUpgradeToFree
        }
        
        // Cannot upgrade to same plan
        if currentPlan == targetPlan {
            return .alreadyOnPlan
        }
        
        // Check if upgrade path is valid
        if !subscriptionRepository.canUpgradeToPlan(targetPlan) {
            return .invalidUpgradePath
        }
        
        // Check user authentication
        if !authRepository.isLoggedIn() {
            return .userNotAuthenticated
        }
        
        return nil
    }
    
    // MARK: - Private Methods
    private func calculateDaysRemaining() -> Int {
        return subscriptionRepository.hasActiveSubscription() ? 30 : 0
    }
}

// MARK: - Supporting Models
struct SubscriptionInfo {
    let currentPlan: UserPlan
    let isActive: Bool
    let canUpgrade: Bool
    let daysRemaining: Int
    
    var statusText: String {
        if isActive {
            return "Active • \(daysRemaining) days remaining"
        } else {
            return "Free Plan"
        }
    }
}

// MARK: - Subscription Errors
enum SubscriptionError: Error, LocalizedError {
    case userNotAuthenticated
    case failedToLoadPlans(String)
    case invalidPlan
    case noActiveSubscription
    case upgradeProcessFailed(String)
    case cancellationFailed(String)
    case noInternetConnection
    case serverError
    case unknownError(String)
    
    var errorDescription: String? {
        switch self {
        case .userNotAuthenticated:
            return "Please log in to manage your subscription"
        case .failedToLoadPlans(let message):
            return "Failed to load subscription plans: \(message)"
        case .invalidPlan:
            return "The selected plan is not available"
        case .noActiveSubscription:
            return "You don't have an active subscription to cancel"
        case .upgradeProcessFailed(let message):
            return "Upgrade failed: \(message)"
        case .cancellationFailed(let message):
            return "Cancellation failed: \(message)"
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
        case .userNotAuthenticated:
            return "Log in to your account and try again"
        case .invalidPlan:
            return "Please select a different plan"
        case .noActiveSubscription:
            return "Subscribe to a plan first"
        case .noInternetConnection:
            return "Check your internet connection and try again"
        case .serverError:
            return "Wait a moment and try again"
        default:
            return "Please try again or contact support"
        }
    }
}

// MARK: - Plan Upgrade Errors
enum PlanUpgradeError: Error, LocalizedError {
    case cannotUpgradeToFree
    case alreadyOnPlan
    case invalidUpgradePath
    case userNotAuthenticated
    
    var errorDescription: String? {
        switch self {
        case .cannotUpgradeToFree:
            return "Cannot upgrade to free plan"
        case .alreadyOnPlan:
            return "You are already on this plan"
        case .invalidUpgradePath:
            return "Invalid upgrade path"
        case .userNotAuthenticated:
            return "Please log in to upgrade your plan"
        }
    }
    
    var recoverySuggestion: String? {
        switch self {
        case .cannotUpgradeToFree:
            return "Use the cancel subscription option instead"
        case .alreadyOnPlan:
            return "Choose a different plan to upgrade to"
        case .invalidUpgradePath:
            return "Select a higher tier plan"
        case .userNotAuthenticated:
            return "Log in to your account first"
        }
    }
}
