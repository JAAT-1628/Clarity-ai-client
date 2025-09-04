import SwiftUI
import Combine
import AuthenticationServices
import UIKit

@MainActor
final class SubscriptionViewModel: ObservableObject {
    // MARK: - Published Properties
    @Published var currentSubscription: GetSubscriptionResponse?
    @Published var selectedPlan: UserPlan?
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var showingPaymentSheet = false
    @Published var showingCancelConfirmation = false
    @Published var isProcessingPayment = false
    @Published var paymentURL: String?
    @Published var subscriptionStatus: SubscriptionInfo?
    
    // UI States
    @Published var showingPlanComparison = false
    @Published var showingUpgradeSuccess = false
    @Published var showingCancellationSuccess = false
    @Published var expandedPlanID: String?
    @Published var isRefreshing = false
    
    // Animation States
    @Published var animatingPlanSelection = false
    @Published var showingFeaturesList = false
    
    // Computed Properties
    var currentPlan: UserPlan { subscriptionStatus?.currentPlan ?? .free }
    var hasActiveSubscription: Bool { subscriptionStatus?.isActive ?? false }
    var canUpgrade: Bool { subscriptionStatus?.canUpgrade ?? true }
    var isFreePlan: Bool { currentPlan == .free }
    
    private let subscriptionUseCase: SubscriptionUseCaseProtocol
    private var cancellables = Set<AnyCancellable>()
    
    init(subscriptionUseCase: SubscriptionUseCaseProtocol = SubscriptionUseCase()) {
        self.subscriptionUseCase = subscriptionUseCase
        setupBindings()
        loadInitialData()
    }
    
    // MARK: - Subscription Methods
    func loadSubscriptionData() { Task { await performLoadSubscriptionData() } }
    
    func upgradeToplan(_ plan: UserPlan) {
        Task {
            isProcessingPayment = true
            selectedPlan = plan
            do {
                let checkoutURL = try await subscriptionUseCase.upgradeToplan(plan)
                paymentURL = checkoutURL
                isProcessingPayment = false
            } catch {
                errorMessage = error.localizedDescription
                isProcessingPayment = false
            }
        }
    }
    
    func cancelSubscription() {
        guard hasActiveSubscription else {
            errorMessage = "No active subscription to cancel"
            triggerHaptic(.error)
            return
        }
        Task { await performCancelSubscription() }
    }
    
    func refreshSubscriptionData() { Task { await performRefreshData() } }
    
    // MARK: - UI Navigation Methods
    func selectPlan(_ plan: UserPlan) {
        withAnimation(.easeInOut(duration: 0.3)) {
            selectedPlan = plan
            animatingPlanSelection = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { self.animatingPlanSelection = false }
        triggerHaptic(.light)
    }
    
    func togglePlanExpansion(_ planID: String) {
        withAnimation(.easeInOut(duration: 0.25)) { expandedPlanID = expandedPlanID == planID ? nil : planID }
        triggerHaptic(.light)
    }
    
    func showPlanComparison() {
        withAnimation(.easeInOut(duration: 0.3)) { showingPlanComparison = true }
        triggerHaptic(.light)
    }
    
    func hidePlanComparison() { withAnimation(.easeInOut(duration: 0.3)) { showingPlanComparison = false } }
    func showUpgradeConfirmation() { guard selectedPlan != nil else { return }; withAnimation(.easeInOut(duration: 0.3)) { showingPaymentSheet = true } }
    func hidePaymentSheet() { withAnimation(.easeInOut(duration: 0.3)) { showingPaymentSheet = false }; selectedPlan = nil; paymentURL = nil }
    func showCancelConfirmation() { withAnimation(.easeInOut(duration: 0.3)) { showingCancelConfirmation = true } }
    func hideCancelConfirmation() { withAnimation(.easeInOut(duration: 0.3)) { showingCancelConfirmation = false } }
    func clearError() { errorMessage = nil }
    func toggleFeaturesView() { withAnimation(.easeInOut(duration: 0.25)) { showingFeaturesList.toggle() }; triggerHaptic(.light) }
    
    // MARK: - Helper Methods
    func getPlanDisplayPrice(_ plan: UserPlan) -> String { plan.price }
    func canUpgradeToPlan(_ plan: UserPlan) -> Bool { subscriptionUseCase.canUpgradeTo(plan) }
    func getCurrentPlanStatusText() -> String { subscriptionStatus?.statusText ?? "Free Plan" }
    func getUpgradeButtonText(for plan: UserPlan) -> String {
        if currentPlan == plan { return "Current Plan" }
        else if canUpgradeToPlan(plan) { return "Upgrade to \(plan.displayName)" }
        else { return "Not Available" }
    }
    func isCurrentPlan(_ plan: UserPlan) -> Bool { currentPlan == plan }
    
    private func setupBindings() {
        Publishers.CombineLatest($selectedPlan, $showingPaymentSheet)
            .debounce(for: .milliseconds(300), scheduler: RunLoop.main)
            .sink { [weak self] _, _ in self?.clearError() }
            .store(in: &cancellables)
    }
    
    private func loadInitialData() {
        subscriptionStatus = subscriptionUseCase.getSubscriptionStatus()
        Task { await performLoadSubscriptionData() }
    }
    
    private func performLoadSubscriptionData() async {
        isLoading = true
        errorMessage = nil
        do {
            let subscription = try await subscriptionUseCase.getCurrentSubscription()
            currentSubscription = subscription
            subscriptionStatus = subscriptionUseCase.getSubscriptionStatus()
            triggerHaptic(.success)
        } catch let error as SubscriptionError {
            switch error {
            case .userNotAuthenticated:
                subscriptionStatus = SubscriptionInfo(currentPlan: .free, isActive: false, canUpgrade: true, daysRemaining: 0)
            default:
                errorMessage = error.localizedDescription
                triggerHaptic(.error)
            }
        } catch {
            errorMessage = error.localizedDescription
            triggerHaptic(.error)
        }
        isLoading = false
    }
    
    private func performCancelSubscription() async {
        isLoading = true
        errorMessage = nil
        do {
            _ = try await subscriptionUseCase.cancelSubscription()
            withAnimation(.easeInOut(duration: 0.3)) {
                showingCancellationSuccess = true
                showingCancelConfirmation = false
            }
            await performLoadSubscriptionData()
            triggerHaptic(.success)
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                withAnimation(.easeInOut(duration: 0.3)) { self.showingCancellationSuccess = false }
            }
        } catch let error as SubscriptionError {
            errorMessage = error.localizedDescription
            triggerHaptic(.error)
        } catch {
            errorMessage = "Cancellation failed. Please try again."
            triggerHaptic(.error)
        }
        isLoading = false
    }
    
    private func performRefreshData() async {
        isRefreshing = true
        await performLoadSubscriptionData()
        isRefreshing = false
    }
    
    private func triggerHaptic(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        let feedback = UINotificationFeedbackGenerator()
        feedback.notificationOccurred(type)
    }
}

// MARK: - Extensions
extension SubscriptionViewModel {
    func handlePaymentCompletion(success: Bool) {
        Task { await finalizePaymentFlow(hintSuccess: success) }
    }
    
    private func finalizePaymentFlow(hintSuccess: Bool) async {
        isProcessingPayment = false
        showingPaymentSheet = false
        
        if hintSuccess {
            withAnimation(.easeInOut(duration: 0.3)) { showingUpgradeSuccess = true }
            await performRefreshData()
            triggerHaptic(.success)
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                withAnimation(.easeInOut(duration: 0.3)) { self.showingUpgradeSuccess = false }
            }
        } else {
            let upgraded = await pollForSubscriptionUpdate(timeout: 15, interval: 1)
            if upgraded {
                withAnimation(.easeInOut(duration: 0.3)) { showingUpgradeSuccess = true }
                triggerHaptic(.success)
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                    withAnimation(.easeInOut(duration: 0.3)) { self.showingUpgradeSuccess = false }
                }
            } else {
            }
        }
        
        selectedPlan = nil
        paymentURL = nil
    }
    
    private func pollForSubscriptionUpdate(timeout: TimeInterval, interval: TimeInterval) async -> Bool {
        let startedAt = Date()
        let initialPlan = subscriptionStatus?.currentPlan ?? .free
        
        while Date().timeIntervalSince(startedAt) < timeout {
            do {
                let server = try await subscriptionUseCase.getCurrentSubscription()
                if server.status.lowercased() == "active",
                   let serverPlan = UserPlan(rawValue: server.plan.lowercased()),
                   serverPlan != initialPlan {
                    currentSubscription = server
                    subscriptionStatus = subscriptionUseCase.getSubscriptionStatus()
                    return true
                }
            } catch {
                
            }
            try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
        }
        
        await performRefreshData()
        return (subscriptionStatus?.currentPlan ?? .free) != initialPlan
    }
    
    func getDaysRemainingText() -> String {
        guard let status = subscriptionStatus, status.isActive else { return "" }
        let days = status.daysRemaining
        if days <= 0 { return "Expires today" }
        else if days == 1 { return "1 day remaining" }
        else { return "\(days) days remaining" }
    }
    
    func shouldShowUpgradeButton(for plan: UserPlan) -> Bool {
        return canUpgradeToPlan(plan) && !isCurrentPlan(plan)
    }
    
    func getPlanColor(for plan: UserPlan) -> Color {
        if isCurrentPlan(plan) { return plan.color.opacity(0.8) }
        else if selectedPlan == plan { return plan.color }
        else { return plan.color.opacity(0.6) }
    }
}
