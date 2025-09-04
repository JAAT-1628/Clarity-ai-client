//
//  SubscriptionRepo.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 27/09/25.
//

import Foundation

protocol SubscriptionRepositoryProtocol {
    func getUserSubscription() async throws -> GetSubscriptionResponse
    func createCheckoutSession(for plan: UserPlan) async throws -> CreateCheckoutSessionResponse
    func cancelSubscription() async throws -> CancelSubscriptionResponse
    func getUserPlan() -> UserPlan
    func hasActiveSubscription() -> Bool
    func refreshSubscriptionStatus() async throws -> GetSubscriptionResponse
}

final class SubscriptionRepository: SubscriptionRepositoryProtocol {
    private let httpClient: HTTPClient
    private let authRepository: AuthRepositoryProtocol
    
    init(httpClient: HTTPClient = .shared, authRepository: AuthRepositoryProtocol = AuthRepository()) {
        self.httpClient = httpClient
        self.authRepository = authRepository
    }
    
    
    func getUserSubscription() async throws -> GetSubscriptionResponse {
        let userID = try resolveUserID()
        let endpoint = BillingEndpoint.getUserSubscription(userID: userID)
        let resource = endpoint.resource(for: GetSubscriptionResponse.self)
        do {
            let sub = try await httpClient.load(resource)
            let newPlan = UserPlan(rawValue: sub.plan) ?? .free
            updateCachedPlan(newPlan)
            return sub
        } catch let error as NetworkError {
            if case .errorResponse(let er) = error,
               (er.message ?? "").localizedCaseInsensitiveContains("subscription not found") {
                updateCachedPlan(.free)
                return GetSubscriptionResponse(status: "inactive", plan: "free", currentPeriodEnd: "·")
            }
            if case .unauthorized = error {
                authRepository.clearUserSession()
                throw NetworkError.unauthorized
            }
            throw error
        }
    }
    
    func createCheckoutSession(for plan: UserPlan) async throws -> CreateCheckoutSessionResponse {
        guard plan != .free else { throw NetworkError.badRequest }
        let userID = try resolveUserID()
        
        let baseURL = "http://localhost:8080"
        
        let request = CreateCheckoutSessionRequest(
            userId: userID,
            planId: plan.stripePriceId,
            successUrl: "\(baseURL)/success",
            cancelUrl: "\(baseURL)/cancel"
        )
        
        let endpoint = BillingEndpoint.createCheckoutSession(request: request)
        let resource = endpoint.resource(for: CreateCheckoutSessionResponse.self)
        do {
            return try await httpClient.load(resource)
        } catch let error as NetworkError {
            switch error {
            case .unauthorized:
                authRepository.clearUserSession()
                throw NetworkError.unauthorized
            case .errorResponse(let er):
                if let msg = er.message, (msg.contains("invalid") || msg.contains("price")) {
                    throw NetworkError.badRequest
                }
                throw error
            default:
                throw error
            }
        }
    }
    
    func cancelSubscription() async throws -> CancelSubscriptionResponse {
        let endpoint = BillingEndpoint.cancelSubscription
        let resource = endpoint.resource(for: CancelSubscriptionResponse.self)
        
        do {
            let response = try await httpClient.load(resource)
            if response.success {
                UserDefaults.standard.set(UserPlan.free.rawValue, forKey: "user_plan")
                NotificationCenter.default.post(
                    name: NSNotification.Name("SubscriptionCancelled"),
                    object: nil
                )
            }
            return response
        } catch let error as NetworkError {
            if case .unauthorized = error {
                authRepository.clearUserSession()
                throw NetworkError.unauthorized
            }
            throw error
        }
    }
    
    func getUserPlan() -> UserPlan {
        if let planString = UserDefaults.standard.string(forKey: "user_plan"),
           let plan = UserPlan(rawValue: planString) {
            return plan
        }
        if let user = authRepository.getUser() {
            return UserPlan(rawValue: user.plan) ?? .free
        }
        return .free
    }
    
    func hasActiveSubscription() -> Bool {
        getUserPlan() != .free
    }
    
    func refreshSubscriptionStatus() async throws -> GetSubscriptionResponse {
        guard authRepository.isLoggedIn() else { throw NetworkError.unauthorized }
        return try await getUserSubscription()
    }
    
    // MARK: - Helpers
    private func resolveUserID() throws -> Int {
        if let user = authRepository.getUser() {
            if let idInt = Int("\(user.id)") { return idInt }
        }
        if let stored = UserDefaults.standard.object(forKey: "user_id") as? Int { return stored }
        if let storedStr = UserDefaults.standard.string(forKey: "user_id"), let idInt = Int(storedStr) { return idInt }
        throw NetworkError.unauthorized
    }
    
    
    private func updateCachedPlan(_ plan: UserPlan) {
        UserDefaults.standard.set(plan.rawValue, forKey: "user_plan")
        
        NotificationCenter.default.post(
            name: NSNotification.Name("UserPlanUpdated"),
            object: plan
        )
    }
}

extension SubscriptionRepository {
    func canUpgradeToPlan(_ plan: UserPlan) -> Bool {
        let currentPlan = getUserPlan()
        
        switch (currentPlan, plan) {
        case (.free, .premium), (.free, .pro):
            return true
        case (.premium, .pro):
            return true
        default:
            return false
        }
    }
    
    func canDowngradeToPlan(_ plan: UserPlan) -> Bool {
        let currentPlan = getUserPlan()
        
        switch (currentPlan, plan) {
        case (.premium, .free), (.pro, .free):
            return true
        case (.pro, .premium):
            return true
        default:
            return false
        }
    }
    
    func getPlanFeatures(for plan: UserPlan) -> [String] {
        return plan.features
    }
    
    func isPlanActive(_ plan: UserPlan) -> Bool {
        return getUserPlan() == plan
    }
    
    func getUpgradeOptions(from currentPlan: UserPlan) -> [UserPlan] {
        switch currentPlan {
        case .free:
            return [.premium, .pro]
        case .premium:
            return [.pro]
        case .pro:
            return []
        }
    }
}
