//
//  AuthViewModel.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 12/09/25.
//

import SwiftUI
import Combine

@MainActor
final class AuthViewModel: ObservableObject {
    // MARK: Published properties
    @Published var username = ""
    @Published var email = ""
    @Published var password: String = ""
    @Published var showPassword = false
    @Published var acceptTerms = false
    @Published var isAuthenticated = false
    @Published var errorMessage: String?
    @Published var isLoading = false
    @Published var showLoginView = false
    @Published var currentStep: RegistrationStep = .userInfo
    
    // validation
    var isLoginFormValid: Bool {
        !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !password.isEmpty
    }
    
    var isRegisterFormValid: Bool {
        switch currentStep {
        case .userInfo:
            return !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .password:
            return !password.isEmpty
        case .terms:
            return acceptTerms
        }
    }
    
    private let authUseCase: AuthUseCaseProtocol
    private let videoUseCase: VideoAnalysisUseCaseProtocol
    private var cancellables = Set<AnyCancellable>()
    
    init(authUseCase: AuthUseCaseProtocol = AuthUseCase(),
         videoUseCase: VideoAnalysisUseCaseProtocol = VideoAnalysisUseCase()) {
        self.authUseCase = authUseCase
        self.videoUseCase = videoUseCase
        setupBindings()
        checkAuthStatus()
    }
    
    //MARK: Auth methods
    func login() {
        guard isLoginFormValid else {
            errorMessage = "Please fill in all fields"
            triggerHaptic(.error)
            return
        }
        
        Task { await performLogin() }
    }
    
    func register() {
        guard isRegisterFormValid else {
            errorMessage = "Please complete all registration steps"
            triggerHaptic(.error)
            return
        }
        
        Task { await performRegister() }
    }
    
    func logout() {
        Task { await performLogout() }
    }
    
    //MARK: Ui navigation methods
    func switchToLogin() {
        withAnimation(.easeInOut(duration: 0.3)) {
            showLoginView = true
            clearError()
        }
    }
    
    func switchToRegister() {
        withAnimation(.easeInOut(duration: 0.3)) {
            showLoginView = false
            clearError()
        }
    }
    
    func nextStep() {
        guard isRegisterFormValid else {
            errorMessage = "Please fill in all required fields"
            triggerHaptic(.error)
            return
        }
        
        withAnimation(.easeInOut(duration: 0.3)) {
            switch currentStep {
            case .userInfo:
                currentStep = .password
            case .password:
                currentStep = .terms
            case .terms:
                break
            }
        }
        triggerHaptic(.light)
    }
    
    func previousStep() {
        withAnimation(.easeInOut(duration: 0.3)) {
            switch currentStep {
            case .userInfo:
                break
            case .password:
                currentStep = .userInfo
            case .terms:
                currentStep = .password
            }
        }
        triggerHaptic(.light)
    }
    
    func clearFields() {
        email = ""
        password = ""
        username = ""
        showPassword = false
        acceptTerms = false
        currentStep = .userInfo
        errorMessage = nil
    }
    
    func togglePasswordVisibility() {
        showPassword.toggle()
        triggerHaptic(.light)
    }
    
    //MARK: Private methods
    private func setupBindings() {
        Publishers.CombineLatest3($username, $email, $password)
            .debounce(for: .milliseconds(300), scheduler: RunLoop.main)
            .sink { [weak self] _, _, _ in
                self?.clearError()
            }
            .store(in: &cancellables)
    }
    
    private func checkAuthStatus() {
        if authUseCase.validateSession() {
            isAuthenticated = true
        } else {
            isAuthenticated = false
        }
    }
    
    private func performLogin() async {
        isLoading = true
        errorMessage = nil
        do {
            let response = try await authUseCase.login(email: email, password: password)
            UserDefaults.standard.set(response.id, forKey: "user_id")
            UserDefaults.standard.set(response.plan, forKey: "user_plan")
            
            videoUseCase.clearAllLocalAnalysis()
            isAuthenticated = true
            
            NotificationCenter.default.post(name: Notification.Name("UserDidLogin"), object: response)
            triggerHaptic(.success)
        } catch {
            errorMessage = error.localizedDescription
            triggerHaptic(.error)
        }
        isLoading = false
    }
    
    private func performRegister() async {
        isLoading = true
        errorMessage = nil
        
        do {
            let response = try await authUseCase.register(username: username, email: email, password: password)
            UserDefaults.standard.set(response.id, forKey: "user_id")
            UserDefaults.standard.set(response.plan, forKey: "user_plan")
            
            videoUseCase.clearAllLocalAnalysis()
            
            isAuthenticated = true
            triggerHaptic(.success)
        } catch {
            errorMessage = error.localizedDescription
            triggerHaptic(.error)
            navigateToErrorStep(error)
        }
        isLoading = false
    }
    
    private func performLogout() async {
        isAuthenticated = false
        showLoginView = true
        clearFields()

        videoUseCase.clearAllLocalAnalysis()
        UserDefaults.standard.removeObject(forKey: "user_plan")
        UserDefaults.standard.removeObject(forKey: "user_id")

        do { try await authUseCase.logout() } catch { }

        NotificationCenter.default.post(name: Notification.Name("UserDidLogout"), object: nil)
    }
    
    private func navigateToErrorStep(_ error: Error) {
        let errorDescription = error.localizedDescription.lowercased()
        
        withAnimation(.easeInOut(duration: 0.3)) {
            if errorDescription.contains("username") {
                currentStep = .userInfo
            } else if errorDescription.contains("email") || errorDescription.contains("exists") {
                currentStep = .userInfo
            } else if errorDescription.contains("password") {
                currentStep = .password
            }
        }
    }
    
    private func clearError() {
        errorMessage = nil
    }
    
    private func triggerHaptic(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        let feedback = UINotificationFeedbackGenerator()
        feedback.notificationOccurred(type)
    }
}

//MARK: enum
enum RegistrationStep: CaseIterable {
    case userInfo, password, terms
    
    var title: String {
        switch self {
        case .userInfo:
            return "Basic Infomaiton"
        case .password:
            return "Secure Your Account"
        case .terms:
            return "Terms & Conditions"
        }
    }
}

extension UINotificationFeedbackGenerator.FeedbackType {
    static let light: UINotificationFeedbackGenerator.FeedbackType = .success
}

