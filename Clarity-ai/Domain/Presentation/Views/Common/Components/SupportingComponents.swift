//
//  SupportingComponents.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 12/09/25.
//

import SwiftUI

struct ProgressIndicator: View {
    let currentStep: Int
    let totalSteps: Int
    
    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<totalSteps, id: \.self) { step in
                Capsule()
                    .fill(step <= currentStep ? Color.blue : Color.white.opacity(0.3))
                    .frame(height: 4)
                    .animation(.easeInOut(duration: 0.3), value: currentStep)
            }
        }
    }
}

struct FeatureItem: View {
    let icon: String
    let title: String
    let description: String
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(.blue)
                .frame(width: 28, height: 28)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.callout)
                    .fontWeight(.semibold)
                    .foregroundStyle(.white)
                
                Text(description)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.7))
            }
            
            Spacer()
        }
    }
}

struct PasswordStrengthIndicator: View {
    let password: String
    
    private var strength: PasswordStrength {
        if password.isEmpty { return .none }
        if password.count < 6 { return .weak }
        
        let hasUpper = password.range(of: "[A-Z]", options: .regularExpression) != nil
        let hasLower = password.range(of: "[a-z]", options: .regularExpression) != nil
        let hasNumber = password.range(of: "[0-9]", options: .regularExpression) != nil
        let hasSpecial = password.range(of: "[!@#$%^&*(),.?\":{}|<>]", options: .regularExpression) != nil
        
        let strengthCount = [hasUpper, hasLower, hasNumber, hasSpecial].filter { $0 }.count
        
        switch strengthCount {
        case 0...1: return .weak
        case 2: return .medium
        case 3: return .strong
        case 4: return .veryStrong
        default: return .weak
        }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                ForEach(0..<4, id: \.self) { index in
                    Capsule()
                        .fill(indicatorColor(for: index))
                        .frame(height: 3)
                        .animation(.easeInOut(duration: 0.3), value: strength)
                }
            }
            
            if strength != .none {
                HStack(spacing: 4) {
                    Image(systemName: strengthIcon)
                        .font(.caption2)
                        .foregroundStyle(strength.color)
                    
                    Text(strength.title)
                        .font(.caption2)
                        .foregroundStyle(strength.color)
                }
                .transition(.opacity.combined(with: .move(edge: .leading)))
            }
        }
    }
    
    private func indicatorColor(for index: Int) -> Color {
        let progress = strength.progress
        let threshold = Double(index + 1) / 4.0
        
        if progress >= threshold {
            return strength.color
        } else {
            return Color.white.opacity(0.3)
        }
    }
    
    private var strengthIcon: String {
        switch strength {
        case .none: return ""
        case .weak: return "xmark.shield"
        case .medium: return "checkmark.shield"
        case .strong: return "checkmark.shield.fill"
        case .veryStrong: return "lock.shield.fill"
        }
    }
}

enum PasswordStrength: CaseIterable {
    case none, weak, medium, strong, veryStrong
    
    var title: String {
        switch self {
        case .none: return ""
        case .weak: return "Weak"
        case .medium: return "Medium"
        case .strong: return "Strong"
        case .veryStrong: return "Very Strong"
        }
    }
    
    var color: Color {
        switch self {
        case .none: return .clear
        case .weak: return .red
        case .medium: return .orange
        case .strong: return .blue
        case .veryStrong: return .green
        }
    }
    
    var progress: Double {
        switch self {
        case .none: return 0
        case .weak: return 0.25
        case .medium: return 0.5
        case .strong: return 0.75
        case .veryStrong: return 1.0
        }
    }
}
