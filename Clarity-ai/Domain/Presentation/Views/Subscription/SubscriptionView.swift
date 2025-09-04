//
//  SubscriptionView.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 27/09/25.
//

import SwiftUI
import SafariServices

struct SubscriptionView: View {
    @StateObject private var viewModel = SubscriptionViewModel()
    @Environment(\.dismiss) private var dismiss
    @State private var showingSafari = false
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    headerSection
                    currentPlanSection
                    plansSection
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
            }
            .navigationTitle("Subscription Plans")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Image(systemName: "crown.fill")
                        .font(.title2)
                        .foregroundColor(.orange)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.title2)
                            .foregroundColor(.orange)
                    }
                }
            }
            .fullScreenCover(isPresented: $showingSafari) {
                if let url = URL(string: viewModel.paymentURL ?? "") {
                    SafariView(url: url) { success in
                        showingSafari = false
                        viewModel.handlePaymentCompletion(success: success)
                    }
                }
            }
            .onReceive(viewModel.$paymentURL) { url in
                if url != nil {
                    showingSafari = true
                }
            }
            .refreshable { viewModel.refreshSubscriptionData() }
            .alert("Error", isPresented: .constant(viewModel.errorMessage != nil)) {
                Button("OK") { viewModel.clearError() }
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
            .overlay {
                if viewModel.showingUpgradeSuccess {
                    successOverlay
                }
            }
            .task { viewModel.loadSubscriptionData() }
        }
    }
    
    private var headerSection: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "crown.fill")
                        .font(.title2)
                        .foregroundStyle(.orange)
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Upgrade Your Plan")
                            .font(.title3)
                            .fontWeight(.semibold)
                        
                        Text("Unlock powerful AI analysis features")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    
                    Spacer()
                }
                
                HStack(spacing: 12) {
                    featureBadge("🚀", "Faster Processing")
                    featureBadge("🎯", "Advanced Insights")
                    featureBadge("⚡", "Priority Support")
                }
            }
            .padding(20)
        }
        .shadow(color: .black.opacity(0.08), radius: 15, x: 0, y: 8)
    }
    
    private var currentPlanSection: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "person.crop.circle.badge.checkmark")
                        .font(.title2)
                        .foregroundStyle(viewModel.currentPlan.color)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Current Plan")
                            .font(.headline)
                            .fontWeight(.semibold)
                        
                        Text(viewModel.currentPlan.displayName)
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundStyle(viewModel.currentPlan.color)
                    }
                    
                    Spacer()
                    
                    if viewModel.hasActiveSubscription {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("Active")
                                .font(.caption)
                                .fontWeight(.medium)
                                .foregroundStyle(.green)
                            
                            Text(viewModel.getDaysRemainingText())
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                
                LazyVGrid(columns: [
                    GridItem(.flexible()),
                    GridItem(.flexible())
                ], spacing: 8) {
                    ForEach(viewModel.currentPlan.features.prefix(4), id: \.self) { feature in
                        HStack(spacing: 6) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(.green)
                            
                            Text(feature)
                                .font(.caption)
                                .foregroundStyle(.primary)
                            
                            Spacer()
                        }
                    }
                }
                .padding(.top, 8)
                
                if viewModel.hasActiveSubscription && !viewModel.isFreePlan {
                    Button {
                        viewModel.showCancelConfirmation()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "xmark.circle")
                                .font(.caption)
                            Text("Cancel Subscription")
                                .font(.caption)
                                .fontWeight(.medium)
                        }
                        .foregroundStyle(.red.opacity(0.8))
                    }
                    .padding(.top, 4)
                }
            }
            .padding(20)
        }
        .shadow(color: .black.opacity(0.08), radius: 15, x: 0, y: 8)
    }
    
    private var plansSection: some View {
        LazyVStack(spacing: 16) {
            ForEach(UserPlan.allCases, id: \.rawValue) { plan in
                planCard(for: plan)
            }
        }
    }
    
    private func planCard(for plan: UserPlan) -> some View {
        GlassCard(cornerRadius: 24) {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(plan.displayName)
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundStyle(plan.color)
                        
                        if viewModel.isCurrentPlan(plan) {
                            Text("Current Plan")
                                .font(.caption)
                                .fontWeight(.medium)
                                .foregroundStyle(.green)
                        } else {
                            Text(plan.features.first ?? "")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    
                    Spacer()
                    
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(plan.price)
                            .font(.title)
                            .fontWeight(.bold)
                            .foregroundStyle(plan.color)
                        
                        HStack {
                            if plan.isPopular {
                                Text("POPULAR")
                                    .font(.caption2)
                                    .fontWeight(.bold)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 2)
                                    .background(.orange.gradient)
                                    .foregroundStyle(.white)
                                    .clipShape(Capsule())
                            }
                            
                            if plan != .free {
                                Text("per month")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                
                LazyVGrid(columns: [
                    GridItem(.flexible()),
                    GridItem(.flexible())
                ], spacing: 12) {
                    ForEach(plan.features, id: \.self) { feature in
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 14))
                                .foregroundStyle(plan.color)
                            
                            Text(feature)
                                .font(.system(size: 13))
                                .foregroundStyle(.primary)
                                .multilineTextAlignment(.leading)
                            
                            Spacer()
                        }
                    }
                }
                
                if viewModel.shouldShowUpgradeButton(for: plan) {
                    GlassButton(
                        title: viewModel.isProcessingPayment ? "Processing..." : viewModel.getUpgradeButtonText(for: plan),
                        action: {
                            viewModel.upgradeToplan(plan)
                        },
                        style: .primary,
                        isLoading: viewModel.isProcessingPayment && viewModel.selectedPlan == plan,
                        isDisabled: viewModel.isProcessingPayment,
                        leadingIcon: plan.isPopular ? "crown.fill" : "arrow.up.circle.fill"
                    )
                } else if viewModel.isCurrentPlan(plan) {
                    Button {} label: {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.green)
                            
                            Text("Current Plan")
                                .font(.body)
                                .fontWeight(.semibold)
                                .foregroundStyle(.green)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(
                            RoundedRectangle(cornerRadius: 14)
                                .fill(.green.opacity(0.1))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14)
                                        .stroke(.green.opacity(0.3), lineWidth: 1)
                                )
                        )
                    }
                    .disabled(true)
                }
            }
            .padding(24)
        }
        .shadow(color: .black.opacity(0.08), radius: 20, x: 0, y: 10)
        .scaleEffect(viewModel.selectedPlan == plan && viewModel.animatingPlanSelection ? 1.02 : 1.0)
        .onTapGesture {
            if !viewModel.isCurrentPlan(plan) {
                viewModel.selectPlan(plan)
            }
        }
    }
    
    private func featureBadge(_ icon: String, _ title: String) -> some View {
        HStack(spacing: 4) {
            Text(icon)
                .font(.caption2)
            Text(title)
                .font(.caption2)
                .fontWeight(.medium)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(.white.opacity(0.1))
        .cornerRadius(8)
    }
    
    private var successOverlay: some View {
        ZStack {
            Color.black.opacity(0.4)
                .ignoresSafeArea()
            
            GlassCard(cornerRadius: 20) {
                VStack(spacing: 16) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 50))
                        .foregroundStyle(.green)
                    
                    VStack(spacing: 4) {
                        Text("Success!")
                            .font(.title2)
                            .fontWeight(.bold)
                        
                        Text("Your subscription has been upgraded")
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(30)
            }
            .frame(maxWidth: 280)
            .shadow(color: .black.opacity(0.2), radius: 20, x: 0, y: 10)
        }
        .transition(.opacity.combined(with: .scale))
    }
}

struct SafariView: UIViewControllerRepresentable {
    let url: URL
    let completion: (Bool) -> Void
    
    func makeUIViewController(context: Context) -> SFSafariViewController {
        let safariViewController = SFSafariViewController(url: url)
        safariViewController.delegate = context.coordinator
        return safariViewController
    }
    
    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, SFSafariViewControllerDelegate {
        var parent: SafariView
        private var observer: NSObjectProtocol?
        
        init(_ parent: SafariView) {
            self.parent = parent
            super.init()
            
            observer = NotificationCenter.default.addObserver(
                forName: NSNotification.Name("PaymentCompleted"),
                object: nil,
                queue: .main
            ) { notification in
                if let success = notification.object as? Bool {
                    self.parent.completion(success)
                }
            }
        }
        
        deinit {
            if let observer = observer {
                NotificationCenter.default.removeObserver(observer)
            }
        }
        
        func safariViewControllerDidFinish(_ controller: SFSafariViewController) {
            parent.completion(false)
        }
        
        func safariViewController(_ controller: SFSafariViewController, didCompleteInitialLoad didLoadSuccessfully: Bool) {
            if !didLoadSuccessfully {
                parent.completion(false)
            }
        }
    }
}


#Preview {
    SubscriptionView()
}
