//
// ProfileView.swift
// Clarity-ai
//
// Created by Riptik Jhajhria on 24/09/25.
//

import SwiftUI

struct ProfileView: View {
    @StateObject private var userViewModel = UserViewModel()
    @EnvironmentObject private var authViewModel: AuthViewModel
    
    @State private var showLogoutConfirmation = false
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    profileHeader
                    usageStatsSection
                    profileDetailsSection
                    subscriptionSection
                    settingsSection
                    logoutSection
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
            }
            .navigationTitle("Profile")
            .navigationBarTitleDisplayMode(.inline)
            .refreshable {
                userViewModel.refreshProfile()
                userViewModel.refreshUsage()
            }
            .alert("Logout", isPresented: $showLogoutConfirmation) {
                Button("Cancel", role: .cancel) { }
                Button("Logout", role: .destructive) {
                    authViewModel.logout()
                }
            } message: {
                Text("Are you sure you want to logout?")
            }
        }
        .sheet(isPresented: $userViewModel.showEditProfile) {
            EditProfileSheet(userViewModel: userViewModel)
                .presentationDetents([.height(300)])
        }
        .fullScreenCover(isPresented: $userViewModel.showUpgradePrompt) {
            SubscriptionView()
        }
    }
    
    private var profileHeader: some View {
        GlassCard {
            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(.orange.opacity(0.1))
                        .frame(width: 80, height: 80)
                    
                    Text(userInitials)
                        .font(.title)
                        .fontWeight(.bold)
                        .foregroundStyle(.orange)
                }
                
                VStack(spacing: 4) {
                    Text(userViewModel.user?.username ?? "Loading...")
                        .font(.title2)
                        .fontWeight(.semibold)
                    
                    Text(userViewModel.user?.email ?? "")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    
                    HStack(spacing: 8) {
                        Image(systemName: "crown.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                        
                        Text(userViewModel.user?.plan.capitalized ?? "Free")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundStyle(.orange)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(.orange.opacity(0.1))
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                    .padding(.top, 4)
                }
                
                Button {
                    userViewModel.enterEditMode()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "pencil")
                            .font(.caption)
                        Text("Edit Profile")
                            .font(.subheadline)
                            .fontWeight(.medium)
                    }
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(.orange.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
            }
            .padding()
        }
    }
    
    private var usageStatsSection: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("API Usage")
                        .font(.headline)
                        .fontWeight(.semibold)
                    
                    Spacer()
                    
                    if userViewModel.isLoading {
                        ProgressView()
                            .scaleEffect(0.8)
                    } else {
                        Button {
                            userViewModel.refreshUsage()
                        } label: {
                            Image(systemName: "arrow.clockwise")
                                .font(.subheadline)
                                .foregroundStyle(.orange)
                        }
                        .buttonStyle(.plain)
                    }
                }
                
                if let stats = userViewModel.usageStats {
                    VStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("Used: \(stats.currentUsage)/\(stats.dailyLimit)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                
                                Spacer()
                                
                                Text("\(Int(userViewModel.usagePercentage))%")
                                    .font(.caption)
                                    .fontWeight(.medium)
                                    .foregroundStyle(userViewModel.usageStatusColor)
                            }
                            
                            ProgressView(value: userViewModel.usagePercentage / 100.0)
                                .tint(userViewModel.usageStatusColor)
                                .background(.gray.opacity(0.2))
                        }
                        
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Status")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(userViewModel.usageStatusMessage)
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                    .foregroundStyle(userViewModel.usageStatusColor)
                            }
                            
                            Spacer()
                            
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("Resets in")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(userViewModel.timeUntilResetFormatted)
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                            }
                        }
                    }
                } else {
                    HStack {
                        ProgressView()
                            .scaleEffect(0.8)
                        Text("Loading usage stats...")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 8)
                }
            }
            .padding()
        }
    }
 
    private var profileDetailsSection: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 16) {
                Text("Account Details")
                    .font(.headline)
                    .fontWeight(.semibold)
                
                VStack(spacing: 12) {
                    ProfileDetailRow(
                        icon: "person.fill",
                        title: "Username",
                        value: userViewModel.user?.username ?? "Loading..."
                    )
                    
                    ProfileDetailRow(
                        icon: "envelope.fill",
                        title: "Email",
                        value: userViewModel.user?.email ?? "Loading..."
                    ) 
                    
                    ProfileDetailRow(
                        icon: "calendar",
                        title: "Member since",
                        value: memberSinceDate
                    )
                }
            }
            .padding()
        }
    }

    private var subscriptionSection: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Subscription")
                        .font(.headline)
                        .fontWeight(.semibold)
                    
                    Spacer()
                    
                    Text(userViewModel.user?.plan.capitalized ?? "Free")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundStyle(.orange)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.orange.opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                }
                
                if userViewModel.user?.plan == "free" {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Unlock premium features with a paid plan")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        
                        Button {
                            userViewModel.showUpgradeOptions()
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "star.fill")
                                Text("Upgrade Plan")
                                    .fontWeight(.medium)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.orange)
                    }
                }
            }
            .padding()
        }
    }

    private var settingsSection: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 16) {
                Text("Settings")
                    .font(.headline)
                    .fontWeight(.semibold)
                
                VStack(spacing: 0) {
                    SettingsRow(
                        icon: "bell.fill",
                        title: "Notifications",
                        action: {
                        }
                    )
                    
                    Divider()
                        .padding(.leading, 40)
                    
                    SettingsRow(
                        icon: "lock.fill",
                        title: "Privacy & Security",
                        action: {
                        }
                    )
                    
                    Divider()
                        .padding(.leading, 40)
                    
                    SettingsRow(
                        icon: "questionmark.circle.fill",
                        title: "Help & Support",
                        action: {
                        }
                    )
                    
                    Divider()
                        .padding(.leading, 40)
                    
                    SettingsRow(
                        icon: "info.circle.fill",
                        title: "About",
                        action: {
                        }
                    )
                }
            }
            .padding()
        }
    }

    private var logoutSection: some View {
        VStack(spacing: 12) {
            Button {
                showLogoutConfirmation = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "rectangle.portrait.and.arrow.right")
                    Text("Logout")
                        .fontWeight(.medium)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .foregroundStyle(.red)
                .background(.red.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
            
            Text("Version 1.0.0")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.bottom, 20)
    }
 
    private var userInitials: String {
        guard let username = userViewModel.user?.username, !username.isEmpty else {
            return "??"
        }
        return String(username.prefix(2)).uppercased()
    }
    
    private var memberSinceDate: String {
        guard let createdAt = userViewModel.user?.createdAt else {
            return "Loading..."
        }
        return createdAt.formatted(date: .abbreviated, time: .omitted)
    }
}

#Preview {
    ProfileView()
        .environmentObject(AuthViewModel())
}
