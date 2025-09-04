//
//  LoginView.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 12/09/25.
//

import SwiftUI

struct LoginView: View {
    @ObservedObject var viewModel: AuthViewModel
    @Environment(\.dismiss) private var dismiss
    
    @State private var animateContent = false
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                backgroundView
                
                VStack(spacing: 0) {
                    headerSection(height: geometry.size.height * 0.35)
                    formSection
                        .padding(.horizontal, 24)
                    Spacer()
                }
                .padding(.top, 35)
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
                    Color.blue.opacity(0.6),
                    Color.purple.opacity(0.4),
                    Color.blue.opacity(0.3),
                    Color.clear
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
    
    private func headerSection(height: CGFloat) -> some View {
        VStack(spacing: 24) {
            Image(systemName: "brain.head.profile")
                .font(.system(size: 64, weight: .ultraLight))
                .foregroundStyle(.white)
                .scaleEffect(animateContent ? 1.0 : 0.6)
                .animation(.spring(response: 0.8, dampingFraction: 0.6).delay(0.1), value: animateContent)
            
            VStack(spacing: 8) {
                Text("Welcome Back")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .foregroundStyle(.white)
                
                Text("Sign in to continue your journey")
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
                VStack(spacing: 20) {
                    GlassTextField(
                        title: "",
                        text: $viewModel.email,
                        placeholder: "Email",
                        showText: .constant(false),
                        keyboardType: .emailAddress,
                        textContentType: .emailAddress,
                        leadingIcon: "envelope"
                    )
                    
                    GlassTextField(
                        title: "",
                        text: $viewModel.password,
                        placeholder: "Password",
                        isSecure: true,
                        showText: $viewModel.showPassword,
                        textContentType: .password,
                        leadingIcon: "lock"
                    )
                }
     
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
                
                VStack(spacing: 16) {
                    GlassButton(
                        title: "Sign In",
                        action: viewModel.login,
                        style: .primary,
                        isLoading: viewModel.isLoading,
                        isDisabled: !viewModel.isLoginFormValid
                    )
                    
                    Button {
                        withAnimation(.easeInOut(duration: 0.3)) {
                            viewModel.switchToRegister()
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text("Don't have an account?")
                                .foregroundStyle(.gray.opacity(0.5))
                            Text("Sign Up")
                                .fontWeight(.semibold)
                                .foregroundStyle(.white)
                        }
                        .font(.callout)
                    }
                }
            }
            .padding(24)
        }
        .padding(.bottom, 50)
        .offset(y: animateContent ? 0 : 50)
        .opacity(animateContent ? 1.0 : 0.0)
        .animation(.easeInOut(duration: 0.8).delay(0.5), value: animateContent)
    }
}

#Preview {
    LoginView(viewModel: AuthViewModel())
}
