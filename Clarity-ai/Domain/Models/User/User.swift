//
//  User.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 11/09/25.
//

import SwiftUI

struct User: Codable, Identifiable, Equatable {
    let id: String
    let username: String
    let email: String
    let plan: String
    let apiUsageCount: String
    let apiUsageResetDate: Date
    let createdAt: Date
    let updatedAt: Date
}

enum UserPlan: String, Codable, CaseIterable {
    case free = "free"
    case premium = "premium"
    case pro = "pro"
    
    var displayName: String {
        switch self {
        case .free: return "Free"
        case .premium: return "Premium"
        case .pro: return "Pro"
        }
    }
    
    var dailyLimit: Int64 {
        switch self {
        case .free: return 10
        case .premium: return 30
        case .pro: return 60
        }
    }
    
    var color: Color {
        switch self {
        case .free: return .gray
        case .premium: return .green
        case .pro: return .orange
        }
    }
    
    var price: String {
        switch self {
        case .free: return "Free"
        case .premium: return "999/month"
        case .pro: return "2499/month"
        }
    }
    
    var features: [String] {
        switch self {
        case .free:
            return ["10 videos per day", "Basic AI analysis", "Standard support"]
        case .premium:
            return ["30 videos per day", "AI provider Chat GPT", "Priority support", "Export results"]
        case .pro:
            return ["60 videos per day", "All AI providers", "Premium support", "API access", "Team collaboration"]
        }
    }
}

struct UsageStats: Codable {
    let currentUsage: Int64
    let dailyLimit: Int64
    let resetDate: Date
    let usagePercentage: Double
    let remainingRequests: Int64
    let timeUntilReset: TimeInterval
    
    enum CodingKeys: String, CodingKey {
        case currentUsage = "current_usage"
        case dailyLimit = "daily_limit"
        case resetDate = "reset_date"
        case usagePercentage = "usage_percentage"
        case remainingRequests = "remaining_requests"
        case timeUntilReset = "time_until_reset"
    }
}

struct GetProfileResponse: Codable {
    let user: User
}

struct GetUsageResponse: Codable {
    let usage: UsageStats
}

struct AuthResponse: Codable {
    let user: User
    let token: String
}

struct ProfileResponse: Codable {
    let user: User
}

struct UpdateProfileRequest: Codable {
    let username: String
    let email: String
}

struct UpdateProfileResponse: Codable {
    let user: User
    let message: String?
}

