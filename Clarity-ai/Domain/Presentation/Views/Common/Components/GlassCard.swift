//
//  GlassCard.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 12/09/25.
//

import SwiftUI

struct GlassCard<Content: View>: View {
    let content: Content
    let cornerRadius: CGFloat
    let shadowRadius: CGFloat
    
    init(
        cornerRadius: CGFloat = 20,
        shadowRadius: CGFloat = 12,
        @ViewBuilder content: () -> Content
    ) {
        self.content = content()
        self.cornerRadius = cornerRadius
        self.shadowRadius = shadowRadius
    }
    
    var body: some View {
        content
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius))
            .shadow(color: .black.opacity(0.1), radius: shadowRadius, x: 0, y: 8)
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(.orange.opacity(0.3), lineWidth: 1.5)
            )
    }
}

struct GlassTextField: View {
    let title: String
    @Binding var text: String
    let placeholder: String
    var isSecure: Bool = false
    @Binding var showText: Bool
    var keyboardType: UIKeyboardType = .default
    var textContentType: UITextContentType?
    var leadingIcon: String?
    
    @FocusState private var isFocused: Bool
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !title.isEmpty {
                Text(title)
                    .font(.caption)
                    .fontWeight(.medium)
            }
            
            HStack(spacing: 12) {
                if let leadingIcon = leadingIcon {
                    Image(systemName: leadingIcon)
                        .font(.system(size: 16, weight: .medium))
                }
                
                Group {
                    if isSecure && !showText {
                        SecureField(placeholder, text: $text)
                    } else {
                        TextField(placeholder, text: $text)
                    }
                }
                .keyboardType(keyboardType)
                .textContentType(textContentType)
                .focused($isFocused)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                
                
                if isSecure {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            showText.toggle()
                        }
                        triggerHaptic(.light)
                    } label: {
                        Image(systemName: showText ? "eye.slash.fill" : "eye.fill")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(.white.opacity(0.6))
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(.white.opacity(isFocused ? 0.15 : 0.08))
                    .stroke(.orange.opacity(isFocused ? 0.4 : 0.2), lineWidth: 1)
            )
        }
    }
    
    private func triggerHaptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        let impact = UIImpactFeedbackGenerator(style: style)
        impact.impactOccurred()
    }
}

struct GlassButton: View {
    let title: String
    let action: () -> Void
    var style: ButtonStyle = .primary
    var isLoading: Bool = false
    var isDisabled: Bool = false
    var leadingIcon: String?
    
    @State private var isPressed = false
    
    var body: some View {
        Button(action: {
            guard !isDisabled && !isLoading else { return }
            triggerHaptic(.medium)
            action()
        }) {
            HStack(spacing: 8) {
                if let leadingIcon = leadingIcon, !isLoading {
                    Image(systemName: leadingIcon)
                        .font(.system(size: 16, weight: .semibold))
                }
                
                if isLoading {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: style.foregroundColor))
                        .scaleEffect(0.9)
                } else {
                    Text(title)
                        .font(.body)
                        .fontWeight(.semibold)
                }
            }
            .foregroundStyle(style.foregroundColor)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(style.backgroundColor)
                    .shadow(color: style.shadowColor, radius: isPressed ? 4 : 8, x: 0, y: isPressed ? 2 : 4)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(style.borderColor, lineWidth: 1)
            )
        }
        .scaleEffect(isPressed ? 0.96 : 1.0)
        .opacity(isDisabled || isLoading ? 0.6 : 1.0)
        .disabled(isDisabled || isLoading)
        .onLongPressGesture(minimumDuration: 0, maximumDistance: .infinity) {
        } onPressingChanged: { pressing in
            withAnimation(.easeInOut(duration: 0.1)) {
                isPressed = pressing
            }
        }
    }
    
    private func triggerHaptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        let impact = UIImpactFeedbackGenerator(style: style)
        impact.impactOccurred()
    }
}

// MARK: - Button Styles
extension GlassButton {
    enum ButtonStyle {
        case primary
        case secondary
        case ghost
        
        var backgroundColor: AnyShapeStyle {
            switch self {
            case .primary:
                return AnyShapeStyle(.blue.gradient)
            case .secondary:
                return AnyShapeStyle(.ultraThinMaterial)
            case .ghost:
                return AnyShapeStyle(.clear)
            }
        }
        
        var foregroundColor: Color {
            switch self {
            case .primary: return .white
            case .secondary: return .white.opacity(0.9)
            case .ghost: return .white.opacity(0.8)
            }
        }
        
        var borderColor: Color {
            switch self {
            case .primary: return .white.opacity(0.2)
            case .secondary: return .white.opacity(0.3)
            case .ghost: return .white.opacity(0.4)
            }
        }
        
        var shadowColor: Color {
            switch self {
            case .primary: return .blue.opacity(0.3)
            case .secondary: return .black.opacity(0.1)
            case .ghost: return .clear
            }
        }
    }
}
