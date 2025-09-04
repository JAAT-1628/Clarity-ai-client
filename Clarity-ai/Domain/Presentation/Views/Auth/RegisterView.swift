//
//  RegisterView.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 12/09/25.
//

import SwiftUI

struct RegisterView: View {
    @ObservedObject var viewModel: AuthViewModel
    @Environment(\.dismiss) private var dismiss
    
    @State private var animateContent = false
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                backgroundView
                
                VStack(spacing: 0) {
                    headerSection(height: geometry.size.height * 0.25)
                    formSection
                        .padding(.horizontal, 24)
                    Spacer()
                }
                .padding(.top, 65)
            }
            .ignoresSafeArea(.container, edges: .top)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.8).delay(0.2)) {
                animateContent = true
            }
        }
        .onChange(of: viewModel.isAuthenticated) { _, isAuthenticated in
            if isAuthenticated {
                dismiss()
            }
        }
    }
    
    private var backgroundView: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color.purple.opacity(0.6),
                    Color.blue.opacity(0.4),
                    Color.purple.opacity(0.3),
                    Color.clear
                ],
                startPoint: .topTrailing,
                endPoint: .bottomLeading
            )
        }
        .ignoresSafeArea()
    }
    
    private func headerSection(height: CGFloat) -> some View {
        VStack(spacing: 20) {
            Image(systemName: "brain.head.profile")
                .font(.system(size: 56, weight: .ultraLight))
                .foregroundStyle(.white)
                .scaleEffect(animateContent ? 1.0 : 0.6)
                .animation(.spring(response: 0.8, dampingFraction: 0.6).delay(0.1), value: animateContent)
            
            VStack(spacing: 6) {
                Text("Create Account")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .foregroundStyle(.white)
                
                Text("Join thousands of learners worldwide")
                    .font(.body)
                    .foregroundStyle(.white.opacity(0.8))
                    .multilineTextAlignment(.center)
            }
            .opacity(animateContent ? 1.0 : 0.0)
            .offset(y: animateContent ? 0 : 30)
            .animation(.easeInOut(duration: 0.8).delay(0.3), value: animateContent)
        }
        .frame(height: height)
    }
    
    private var formSection: some View {
        GlassCard {
            VStack(spacing: 24) {
                ProgressIndicator(currentStep: stepIndex, totalSteps: 3)
                    .padding(.bottom, 8)
                
                stepContent
                
                if let errorMessage = viewModel.errorMessage {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.red)
                        
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundStyle(.red)
                            .multilineTextAlignment(.leading)
                        
                        Spacer()
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.red.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
                
                navigationButtons
                
                Button {
                    withAnimation(.easeInOut(duration: 0.3)) {
                        viewModel.switchToLogin()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text("Already have an account?")
                            .foregroundStyle(.white.opacity(0.7))
                        Text("Sign In")
                            .fontWeight(.semibold)
                            .foregroundStyle(.white)
                    }
                    .font(.callout)
                }
            }
            .padding(24)
        }
        .padding(.bottom, 50)
        .offset(y: animateContent ? 0 : 50)
        .opacity(animateContent ? 1.0 : 0.0)
        .animation(.easeInOut(duration: 0.8).delay(0.5), value: animateContent)
    }
    
    @ViewBuilder
    private var stepContent: some View {
        switch viewModel.currentStep {
        case .userInfo:
            userInfoStep
        case .password:
            passwordStep
        case .terms:
            termsStep
        }
    }
    
    private var userInfoStep: some View {
        VStack(spacing: 20) {
            Text("Basic Information")
                .font(.title3)
                .fontWeight(.semibold)
                .foregroundStyle(.white)
            
            VStack(spacing: 16) {
                GlassTextField(
                    title: "",
                    text: $viewModel.username,
                    placeholder: "Username",
                    showText: .constant(false),
                    textContentType: .username,
                    leadingIcon: "person"
                )
                
                GlassTextField(
                    title: "",
                    text: $viewModel.email,
                    placeholder: "Email",
                    showText: .constant(false),
                    keyboardType: .emailAddress,
                    textContentType: .emailAddress,
                    leadingIcon: "envelope"
                )
            }
        }
    }
    
    private var passwordStep: some View {
        VStack(spacing: 20) {
            Text("Secure Your Account")
                .font(.title3)
                .fontWeight(.semibold)
                .foregroundStyle(.white)
            
            VStack(spacing: 16) {
                GlassTextField(
                    title: "",
                    text: $viewModel.password,
                    placeholder: "Password",
                    isSecure: true,
                    showText: $viewModel.showPassword,
                    textContentType: .newPassword,
                    leadingIcon: "lock"
                )
                
                if !viewModel.password.isEmpty {
                    PasswordStrengthIndicator(password: viewModel.password)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }
    }
    
    private var termsStep: some View {
        VStack(spacing: 20) {
            Text("Terms & Conditions")
                .font(.title3)
                .fontWeight(.semibold)
                .foregroundStyle(.white)
            
            VStack(alignment: .leading, spacing: 16) {
                FeatureItem(
                    icon: "checkmark.shield",
                    title: "Privacy Protected",
                    description: "Your data is encrypted and secure"
                )
                
                FeatureItem(
                    icon: "lock.rotation",
                    title: "Secure Authentication",
                    description: "Multi-layer security for your account"
                )
                
                FeatureItem(
                    icon: "brain",
                    title: "AI-Powered Learning",
                    description: "Advanced video analysis and insights"
                )
            }
            
            Toggle(isOn: $viewModel.acceptTerms) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("I agree to the Terms of Service and Privacy Policy")
                        .font(.callout)
                        .foregroundStyle(.white)
                    
                    HStack(spacing: 16) {
                        Button("Terms of Service") {
                        }
                        .font(.caption)
                        .foregroundStyle(.blue)
                        
                        Button("Privacy Policy") {
                        }
                        .font(.caption)
                        .foregroundStyle(.blue)
                    }
                }
            }
            .toggleStyle(SwitchToggleStyle(tint: .green))
            .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
        }
    }
    
    private var navigationButtons: some View {
        HStack(spacing: 16) {
            if viewModel.currentStep != .userInfo {
                GlassButton(
                    title: "Back",
                    action: viewModel.previousStep,
                    style: .secondary,
                    leadingIcon: "chevron.left"
                )
            }
            
            if viewModel.currentStep == .terms {
                GlassButton(
                    title: "Create Account",
                    action: viewModel.register,
                    style: .primary,
                    isLoading: viewModel.isLoading,
                    isDisabled: !viewModel.isRegisterFormValid
                )
            } else {
                GlassButton(
                    title: "Continue",
                    action: viewModel.nextStep,
                    style: .primary,
                    isDisabled: !viewModel.isRegisterFormValid
                )
            }
        }
    }
    
    private var stepIndex: Int {
        switch viewModel.currentStep {
        case .userInfo: return 0
        case .password: return 1
        case .terms: return 2
        }
    }
}

#Preview {
    RegisterView(viewModel: AuthViewModel())
}
