//
//  AllChatsView.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 12/10/25.
//

import SwiftUI

struct AllChatsView: View {
    @ObservedObject var viewModel: ChatViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""
    @State private var selectedStatus: SessionStatus? = .active
    
    var filteredSessions: [ChatSession] {
        if searchText.isEmpty {
            return viewModel.sessions
        } else {
            return viewModel.sessions.filter { session in
                session.title.localizedCaseInsensitiveContains(searchText)
            }
        }
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                
                VStack(spacing: 0) {
                    HStack(spacing: 12) {
                        HStack(spacing: 8) {
                            Image(systemName: "magnifyingglass")
                                .foregroundStyle(.secondary)
                            
                            TextField("Search chats...", text: $searchText)
                                .textFieldStyle(.plain)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                        
                        if !searchText.isEmpty {
                            Button {
                                searchText = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    
                    Divider()
                        .opacity(0.3)
                    
                    if filteredSessions.isEmpty {
                        emptyStateView
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 12) {
                                ForEach(filteredSessions) { session in
                                    ChatSessionCard(session: session) {
                                        viewModel.selectSession(session)
                                        dismiss()
                                    }
                                }
                            }
                            .padding(16)
                        }
                    }
                }
            }
            .navigationTitle("All Chats")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .task {
                await viewModel.loadUserSessions(status: selectedStatus)
            }
        }
    }
    
    private var emptyStateView: some View {
        VStack(spacing: 24) {
            Image(systemName: searchText.isEmpty ? "bubble.left.and.bubble.right" : "magnifyingglass")
                .font(.system(size: 60))
                .foregroundStyle(.secondary)
            
            VStack(spacing: 8) {
                Text(searchText.isEmpty ? "No Chats Yet" : "No Results")
                    .font(.title3)
                    .fontWeight(.semibold)
                
                Text(searchText.isEmpty ? "Start a conversation to see your chats here" : "Try a different search term")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }
}

// MARK: - Chat Session Card
struct ChatSessionCard: View {
    let session: ChatSession
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(session.aiProvider.color.opacity(0.2))
                        .frame(width: 50, height: 50)
                    
                    session.aiProvider.icon
                        .resizable()
                        .scaledToFit()
                        .frame(width: 24, height: 24)
                        .foregroundStyle(session.aiProvider.color)
                }
                
                VStack(alignment: .leading, spacing: 6) {
                    Text(session.title)
                        .font(.body)
                        .fontWeight(.semibold)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    
                    HStack(spacing: 12) {
                        Label("\(session.messageCount)", systemImage: "bubble.fill")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        
                        if let usage = session.totalTokenUsage {
                            Label("\(usage.totalTokens)", systemImage: "chart.bar.fill")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        
                        Text(session.formattedCreatedDate)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(.ultraThinMaterial)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(.white.opacity(0.1), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    AllChatsView(viewModel: ChatViewModel())
}
