//
//  SubViews.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 24/09/25.
//

import SwiftUI

struct ProfileDetailRow: View {
    let icon: String
    let title: String
    let value: String
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.subheadline)
                .foregroundStyle(.orange)
                .frame(width: 20)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.subheadline)
                    .fontWeight(.medium)
            }
            
            Spacer()
        }
    }
}

struct SettingsRow: View {
    let icon: String
    let title: String
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.subheadline)
                    .foregroundStyle(.orange)
                    .frame(width: 20)
                
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct EditProfileSheet: View {
    @ObservedObject var userViewModel: UserViewModel
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("Profile Information")) {
                    TextField("Username", text: $userViewModel.username)
                        .textContentType(.username)
                        .disabled(userViewModel.isSaving)
                    
                    TextField("Email", text: $userViewModel.email)
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .disabled(userViewModel.isSaving)
                }
                
                if let errorMessage = userViewModel.errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                            .font(.caption)
                    }
                }
                
                if let successMessage = userViewModel.successMessage {
                    Section {
                        Text(successMessage)
                            .foregroundStyle(.green)
                            .font(.caption)
                    }
                }
            }
            .navigationTitle("Edit Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") {
                        userViewModel.cancelEdit()
                        dismiss()
                    }
                    .disabled(userViewModel.isSaving)
                }
                
                ToolbarItem(placement: .topBarTrailing) {
                    if userViewModel.isSaving {
                        ProgressView()
                            .scaleEffect(0.8)
                    } else {
                        Button("Save") {
                            userViewModel.saveProfile()
                        }
                        .disabled(!userViewModel.isFormValid)
                    }
                }
            }
            .onChange(of: userViewModel.showEditProfile) { isShowing, _ in
                if !isShowing {
                    dismiss()
                }
            }
        }
    }
}
