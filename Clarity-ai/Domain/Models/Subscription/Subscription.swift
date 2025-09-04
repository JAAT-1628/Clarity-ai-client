//
//  Subscription.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 25/09/25.
//

import SwiftUI

extension UserPlan {
    var stripePriceId: String {
        switch self {
        case .free: return ""
        case .premium: return "price_1S247PGdis6BRvOZqfifSGRZ"
        case .pro: return "price_1S246gGdis6BRvOZjNWeuMw9"
        }
    }
    
    var isPopular: Bool {
        return self == .premium
    }
    
    var concurrentLimit: Int {
        switch self {
        case .free: return 1
        case .premium: return 3
        case .pro: return 5
        }
    }
    
    var monthlyPrice: Double {
        switch self {
        case .free: return 0
        case .premium: return 999
        case .pro: return 2499
        }
    }
}

enum SubscriptionStatus: String, Codable {
    case active = "active"
    case inactive = "inactive"
    case canceled = "canceled"
    case pastDue = "past_due"
    case unpaid = "unpaid"
    case trialing = "trialing"
    
    var displayName: String {
        switch self {
        case .active: return "Active"
        case .inactive: return "Inactive"
        case .canceled: return "Canceled"
        case .pastDue: return "Past Due"
        case .unpaid: return "Unpaid"
        case .trialing: return "Trial"
        }
    }
    
    var color: Color {
        switch self {
        case .active, .trialing: return .green
        case .pastDue, .unpaid: return .orange
        case .canceled, .inactive: return .red
        }
    }
}

struct SubscriptionPlan: Codable, Identifiable {
    let id: String
    let name: String
    let price: Double
    let currency: String
    let interval: String
    let features: [String]
    let stripePriceId: String
    let isPopular: Bool
    let dailyLimit: Int
    let concurrentLimit: Int
    
    init(from userPlan: UserPlan) {
        self.id = userPlan.rawValue
        self.name = userPlan.displayName
        self.price = userPlan.monthlyPrice
        self.currency = "INR"
        self.interval = "month"
        self.features = userPlan.features
        self.stripePriceId = userPlan.stripePriceId
        self.isPopular = userPlan.isPopular
        self.dailyLimit = Int(userPlan.dailyLimit)
        self.concurrentLimit = userPlan.concurrentLimit
    }
}

struct UserSubscription: Codable {
    let id: String
    let planId: String
    let planName: String
    let status: SubscriptionStatus
    let currentPeriodStart: Date
    let currentPeriodEnd: Date
    let cancelAtPeriodEnd: Bool
    let createdAt: Date
    let updatedAt: Date
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        id = try container.decode(String.self, forKey: .id)
        planId = try container.decode(String.self, forKey: .planId)
        planName = try container.decode(String.self, forKey: .planName)
        status = try container.decode(SubscriptionStatus.self, forKey: .status)
        cancelAtPeriodEnd = try container.decode(Bool.self, forKey: .cancelAtPeriodEnd)
        
        let dateFormatter = ISO8601DateFormatter()
        dateFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        
        let startString = try container.decode(String.self, forKey: .currentPeriodStart)
        currentPeriodStart = dateFormatter.date(from: startString) ?? Date()
        
        let endString = try container.decode(String.self, forKey: .currentPeriodEnd)
        currentPeriodEnd = dateFormatter.date(from: endString) ?? Date()
        
        let createdString = try container.decode(String.self, forKey: .createdAt)
        createdAt = dateFormatter.date(from: createdString) ?? Date()
        
        let updatedString = try container.decode(String.self, forKey: .updatedAt)
        updatedAt = dateFormatter.date(from: updatedString) ?? Date()
    }
}

struct CreateCheckoutSessionRequest: Codable {
    let userId: Int
    let planId: String
    let successUrl: String
    let cancelUrl: String
}

struct CreateCheckoutSessionResponse: Codable {
    let checkoutUrl: String
    let sessionId: String
}

struct SubscriptionPlansResponse: Codable {
    let plans: [SubscriptionPlan]
}

struct UserSubscriptionResponse: Codable {
    let subscription: UserSubscription?
    let hasActiveSubscription: Bool
}

struct GetSubscriptionResponse: Codable {
    let status: String
    let plan: String
    let currentPeriodEnd: String
    
    var subscriptionStatus: SubscriptionStatus {
        return SubscriptionStatus(rawValue: status) ?? .inactive
    }
    
    var userPlan: UserPlan {
        return UserPlan(rawValue: plan) ?? .free
    }
    
    var periodEndDate: Date {
        return Date(timeIntervalSince1970: TimeInterval(currentPeriodEnd) ?? 0.0)
    }
}

struct CancelSubscriptionResponse: Codable {
    let success: Bool
    let message: String
}

struct CheckoutSuccessResponse: Codable {
    let status: String
    let sessionId: String
    let message: String
    let userId: Int64
}

