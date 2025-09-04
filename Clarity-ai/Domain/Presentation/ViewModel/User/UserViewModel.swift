//
//  UserViewModel.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 12/09/25.
//

import SwiftUI
import Combine

@MainActor
final class UserViewModel: ObservableObject {
    @Published var user: User?
    @Published var username = ""
    @Published var email = ""
    @Published var usageStats: UsageStats?
    @Published var isLoading = false
    @Published var isSaving = false
    @Published var isRefreshing = false
    @Published var errorMessage: String?
    @Published var successMessage: String?
    @Published var showEditProfile = false
    @Published var showUpgradePrompt = false
    
    // validations
    var isFormValid: Bool {
        !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        hasChanges
    }
    
    var hasChanges: Bool {
        guard let user else { return false }
        return username != user.username || email != user.email
    }
    
    //computed properties
    var usagePercentage: Double {
        usageStats?.usagePercentage ?? 0.0
    }
    
    var remainingRequests: Int64 {
        usageStats?.remainingRequests ?? 0
    }
    
    var canMakeAPIRequest: Bool {
        remainingRequests > 0
    }
    
    var isNearLimit: Bool {
        usagePercentage >= 0.8
    }
    
    var isAtLimit: Bool {
        remainingRequests <= 0
    }
    
    var usageStatusColor: Color {
        if isAtLimit {
            return .red
        } else if isNearLimit {
            return .orange
        } else {
            return .green
        }
    }
    
    var usageStatusMessage: String {
        if isAtLimit {
            return "Usage limit reached"
        } else if isNearLimit {
            return "Approaching limit"
        } else {
            return "Usage normal"
        }
    }
    
    var timeUntilResetFormatted: String {
        guard let stats = usageStats else { return "Unknown" }
        
        let timeInterval = stats.timeUntilReset
        
        if timeInterval <= 0 {
            return "Now"
        } else if timeInterval < 3600 {
            let minutes = Int(timeInterval / 60)
            return "\(minutes)m"
        } else if timeInterval < 86400 {
            let hours = Int(timeInterval / 3600)
            return "\(hours)h"
        } else {
            let days = Int(timeInterval / 86400)
            return "\(days)d"
        }
    }
    
    private let userUseCase: UserUseCaseProtocol
    private let authUseCase: AuthUseCaseProtocol
    private var cancellables = Set<AnyCancellable>()
    private var refreshTimer: Timer?
    
    init(userUseCase: UserUseCaseProtocol = UserUseCase(), authUseCase: AuthUseCaseProtocol = AuthUseCase()) {
        self.userUseCase = userUseCase
        self.authUseCase = authUseCase
        setupBindings()
        loadUserData()
        setupAutoRefresh()
    }
    
    deinit { refreshTimer?.invalidate() }
    
    //MARK: Profile methods
    func refreshProfile() {
        Task { await performRefresh() }
    }
    
    func saveProfile() {
        guard isFormValid else {
            errorMessage = "Please fill in all required fields"
            triggerHaptic(.error)
            return
        }
        
        Task {
            await performSave()
        }
    }
    
    func enterEditMode() {
        guard let user else { return }
        username = user.username
        email = user.email
        showEditProfile = true
        clearMessages()
        triggerHaptic(.light)
    }
    
    func cancelEdit() {
        guard let user else { return }
        username = user.username
        email = user.email
        showEditProfile = false
        clearMessages()
    }
    
    func refreshUsage() {
        Task { await performUsageRefresh() }
    }
    
    func checkCanMakeRequest() async -> Bool {
        do {
            return try await userUseCase.canMakeAPIRequest()
        } catch {
            return false
        }
    }
    
    func showUpgradeOptions() {
        showUpgradePrompt = true
    }
    
    func dismissUpgradePrompt() {
        showUpgradePrompt = false
    }
    
    //MARK: private methods
    private func setupBindings() {
        Publishers.CombineLatest($username, $email)
            .debounce(for: .milliseconds(300), scheduler: RunLoop.main)
            .sink { [weak self] _, _ in
                self?.clearMessages()
            }
            .store(in: &cancellables)
        
        NotificationCenter.default.publisher(for: Notification.Name("UserDidLogin"))
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.loadUserData()
            }
            .store(in: &cancellables)
        
        NotificationCenter.default.publisher(for: Notification.Name("UserDidLogout"))
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.clearUserData()
            }
            .store(in: &cancellables)
        
        NotificationCenter.default.publisher(for: Notification.Name("UserDataUpdated"))
            .compactMap { $0.object as? User }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] user in
                self?.handleUserUpdate(user)
            }
            .store(in: &cancellables)
        
        NotificationCenter.default.publisher(for: Notification.Name("UserPlanUpdated"))
            .compactMap { $0.object as? UserPlan }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self else { return }
                self.showUpgradePrompt = false
                Task { await self.performRefresh() }
            }
            .store(in: &cancellables)
    }
    
    private func setupAutoRefresh() {
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            Task {
                await self?.performUsageRefresh(showLoading: false)
            }
        }
    }
    
    private func loadUserData() {
        user = authUseCase.getUser()
        if let user {
            username = user.username
            email = user.email
            
            Task {
                await performUsageRefresh()
            }
        }
    }
    
    private func clearUserData() {
        user = nil
        usageStats = nil
        username = ""
        email = ""
        showEditProfile = false
        showUpgradePrompt = false
        clearMessages()
        refreshTimer?.invalidate()
        refreshTimer = nil
    }
    
    private func performRefresh() async {
        isRefreshing = true
        clearMessages()
        
        do {
            let refreshedUser = try await userUseCase.refreshUserData()
            handleUserUpdate(refreshedUser)
            await performUsageRefresh()
        } catch {
            errorMessage = error.localizedDescription
            if error.localizedDescription.contains("expired") {
                handleSessionExpiry()
            }
        }
        
        isRefreshing = false
    }
    
    private func performSave() async {
        isSaving = true
        clearMessages()
        
        do {
            let updatedUser = try await userUseCase.updateProfile(
                username: username.trimmingCharacters(in: .whitespacesAndNewlines),
                email: email.trimmingCharacters(in: .whitespacesAndNewlines)
            )
            
            handleUserUpdate(updatedUser)
            showEditProfile = false
            showSuccess("Profile updated successfully")
            triggerHaptic(.success)
            
        } catch {
            errorMessage = error.localizedDescription
            if error.localizedDescription.contains("expired") {
                handleSessionExpiry()
            }
            triggerHaptic(.error)
        }
        
        isSaving = false
    }
    
    private func performUsageRefresh(showLoading: Bool = true) async {
        if showLoading {
            isLoading = true
        }
        
        do {
            let stats = try await userUseCase.getUserUsageStats()
            usageStats = stats
            
            if isAtLimit && !showUpgradePrompt {
                showUpgradePrompt = true
            }
            
        } catch {
            if error.localizedDescription.contains("expired") {
                handleSessionExpiry()
            } else if showLoading {
                errorMessage = error.localizedDescription
            }
        }
        
        if showLoading {
            isLoading = false
        }
    }
    
    private func handleUserUpdate(_ u: User) {
        user = u
        username = u.username
        email = u.email
    }
    
    private func handleSessionExpiry() {
        NotificationCenter.default.post(name: Notification.Name("SessionExpired"), object: nil)
    }
    
    private func showSuccess(_ message: String) {
        successMessage = message
        errorMessage = nil
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            self.successMessage = nil
        }
    }
    
    private func clearMessages() {
        errorMessage = nil
        successMessage = nil
    }
    
    private func triggerHaptic(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        let feedback = UINotificationFeedbackGenerator()
        feedback.notificationOccurred(type)
    }
}
