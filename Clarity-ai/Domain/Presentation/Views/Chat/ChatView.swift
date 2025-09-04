//
// ChatView.swift
// Clarity-ai
//
// Created by Riptik Jhajhria on 12/10/25.
//

import SwiftUI

struct ChatView: View {
    @StateObject private var viewModel = ChatViewModel()
    @State private var showInputBar = true
    @State private var scrollOffset: CGFloat = 0
    @State private var lastScrollOffset: CGFloat = 0
    @State private var showSubscription = false
    @State private var showAllChats = false
    @State private var selectedAttachments: [URL] = []
    @State private var userHasScrolledUp = false
    @State private var isUserScrolling = false
    @State private var showAttachmentPicker = false
    @State private var sendingTask: Task<Void, Never>?
    @Namespace private var bottomID
    
    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                chatMessagesArea
                
                inputBarView
                    .offset(y: showInputBar ? 0 : 350)
                    .animation(.spring(response: 0.4, dampingFraction: 0.8), value: showInputBar)
                
                if !showInputBar {
                    floatingInputButton
                        .transition(.scale.combined(with: .opacity))
                        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: showInputBar)
                }
            }
            .navigationTitle(viewModel.hasActiveSession ? viewModel.sessionTitle : "Chat")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        startNewChat()
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                            .foregroundStyle(.orange.gradient)
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button {
                            showAllChats = true
                        } label: {
                            Label("All Chats", systemImage: "text.bubble.fill")
                        }
                        
                        if !viewModel.sessions.isEmpty {
                            Divider()
                            Section("Recent Chats") {
                                ForEach(viewModel.sessions.prefix(4)) { session in
                                    Button {
                                        viewModel.selectSession(session)
                                    } label: {
                                        Label {
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(session.title)
                                                    .lineLimit(1)
                                                Text(session.formattedCreatedDate)
                                                    .font(.caption2)
                                                    .foregroundStyle(.secondary)
                                            }
                                        } icon: {
                                            Image(systemName: "bubble.left.fill")
                                        }
                                    }
                                }
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.title2)
                            .foregroundColor(.orange)
                    }
                }
            }
            .fullScreenCover(isPresented: $showSubscription) {
                SubscriptionView()
            }
            .fullScreenCover(isPresented: $showAllChats) {
                AllChatsView(viewModel: viewModel)
            }
            .sheet(isPresented: $showAttachmentPicker) {
                AttachmentPicker(selectedAttachments: $viewModel.selectedAttachments)
            }
            .alert("Error", isPresented: .constant(viewModel.errorMessage != nil)) {
                Button("OK") { viewModel.clearMessages() }
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
            .onAppear {
                showInputBar = true
                Task {
                    await viewModel.loadUserSessions()
                }
            }
            .onDisappear {
                sendingTask?.cancel()
                viewModel.stopStreaming()
            }
        }
    }
    
    // MARK: - Chat Messages Area
    private var chatMessagesArea: some View {
        ScrollViewReader { proxy in
            ScrollView {
                GeometryReader { geometry in
                    Color.clear.preference(
                        key: ScrollOffsetPreferenceKey.self,
                        value: geometry.frame(in: .named("scroll")).minY
                    )
                }
                .frame(height: 0)
                
                LazyVStack(spacing: 20) {
                    if viewModel.messages.isEmpty && !viewModel.isStreamingActive {
                        emptyStateView
                            .frame(minHeight: 500)
                    } else {
                        ForEach(viewModel.messages) { message in
                            if message.role == .user {
                                UserMessageView(message: message)
                            } else {
                                AIMessageView(message: message)
                            }
                        }
                        
                        if viewModel.isStreamingActive {
                            StreamingAIMessageView(
                                content: viewModel.activeStreamingContent,
                                tokenUsage: viewModel.streamingTokenUsage
                            )
                        }
                    }
                    
                    if viewModel.isStreaming && viewModel.activeStreamingContent.isEmpty {
                        streamingIndicator
                    }
                    
                    Color.clear
                        .frame(height: 20)
                        .id(bottomID)
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
            }
            .coordinateSpace(name: "scroll")
            .simultaneousGesture(
                DragGesture(minimumDistance: 20)
                    .onChanged { _ in isUserScrolling = true }
                    .onEnded { _ in isUserScrolling = false }
            )
            .onPreferenceChange(ScrollOffsetPreferenceKey.self) { value in
                handleScroll(value)
            }
            .onChange(of: viewModel.messages.count) { _, _ in
                if !userHasScrolledUp {
                    scrollToBottom(proxy: proxy)
                }
                userHasScrolledUp = false
            }
            .onChange(of: viewModel.activeStreamingContent) { _, _ in
                if !userHasScrolledUp && viewModel.isStreaming {
                    scrollToBottom(proxy: proxy, animated: false)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                if showInputBar && !isUserScrolling {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        showInputBar = false
                    }
                }
            }
        }
    }
    
    // MARK: - Empty State
    private var emptyStateView: some View {
        VStack(spacing: 24) {
            Image(systemName: "sparkles")
                .font(.system(size: 80))
                .foregroundStyle(.orange.gradient)
                .symbolEffect(.pulse)
            
            VStack(spacing: 8) {
                Text("Start a Conversation")
                    .font(.title2)
                    .fontWeight(.semibold)
                
                Text("Ask me anything! Type your query below.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding()
    }
    
    // MARK: - Streaming Indicator
    private var streamingIndicator: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(.orange.gradient)
                .frame(width: 32, height: 32)
                .overlay(
                    ProgressView()
                        .scaleEffect(0.6)
                        .tint(.white)
                )
            
            VStack(alignment: .leading, spacing: 2) {
                Text("Gathering data for accurate response...")
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                Text("Generating response")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
    
    // MARK: - Input Bar
    private var inputBarView: some View {
        ZStack {
            VStack(spacing: 0) {
                GlassCard(cornerRadius: 28, shadowRadius: 20) {
                    VStack(spacing: 8) {
                        if !viewModel.selectedAttachments.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    ForEach(viewModel.selectedAttachments, id: \.self) { url in
                                        AttachmentThumbnail(url: url) {
                                            viewModel.removeAttachment(url)
                                        }
                                    }
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 8)
                            }
                        }
                        
                        ZStack(alignment: .topLeading) {
                            if viewModel.currentMessage.isEmpty {
                                Text("Ask me anything...")
                                    .font(.body)
                                    .foregroundStyle(.secondary)
                                    .padding(.top, 8)
                                    .padding(.leading, 4)
                            }
                            
                            TextEditor(text: $viewModel.currentMessage)
                                .frame(minHeight: 20, maxHeight: 60)
                                .scrollContentBackground(.hidden)
                                .font(.body)
                                .background(Color.clear)
                        }
                        
                        if let error = viewModel.messageValidationError {
                            HStack(spacing: 4) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .font(.caption2)
                                Text(error)
                                    .font(.caption2)
                            }
                            .foregroundStyle(.orange)
                        }
                        
                        Divider()
                            .opacity(0.3)
                        
                        HStack(spacing: 6) {
                            Text("\(viewModel.getRemainingMessages()) left")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            
                            Menu {
                                ForEach(viewModel.getAvailableAIProviders(), id: \.self) { provider in
                                    Button {
                                        selectAIProvider(provider)
                                    } label: {
                                        HStack {
                                            provider.icon
                                                .resizable()
                                                .scaledToFit()
                                                .frame(width: 16, height: 16)
                                                .foregroundStyle(provider.color)
                                            
                                            VStack(alignment: .leading) {
                                                Text(provider.displayName)
                                                if !viewModel.canUseAIProvider(provider) {
                                                    HStack(spacing: 4) {
                                                        Image(systemName: "crown.fill")
                                                            .font(.caption2)
                                                        Text("Premium")
                                                            .font(.caption2)
                                                    }
                                                    .foregroundStyle(.orange)
                                                }
                                            }
                                            
                                            Spacer()
                                            
                                            if viewModel.selectedAIProvider == provider {
                                                Image(systemName: "checkmark")
                                                    .foregroundStyle(.orange)
                                            }
                                        }
                                    }
                                }
                            } label: {
                                HStack(spacing: 6) {
                                    viewModel.selectedAIProvider.icon
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: 12, height: 12)
                                        .foregroundStyle(viewModel.selectedAIProvider.color)
                                    
                                    Text(viewModel.selectedAIProvider.displayName)
                                        .font(.caption)
                                        .fontWeight(.medium)
                                    
                                    Image(systemName: "chevron.down")
                                        .font(.caption2)
                                }
                                .foregroundStyle(.white.opacity(0.8))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(.ultraThinMaterial, in: Capsule())
                            }
                            
                            Button {
                                showAttachmentPicker = true
                            } label: {
                                ZStack {
                                    Image(systemName: "paperclip.circle.fill")
                                        .font(.title2)
                                        .foregroundStyle(.cyan.opacity(0.6))
                                    
                                    if !viewModel.selectedAttachments.isEmpty {
                                        Text("\(viewModel.selectedAttachments.count)")
                                            .font(.caption2)
                                            .fontWeight(.bold)
                                            .foregroundStyle(.white)
                                            .padding(4)
                                            .background(Circle().fill(.orange))
                                            .offset(x: 12, y: -12)
                                    }
                                }
                            }
                            
                            Button {
                                if viewModel.isRecordingAudio {
                                    viewModel.stopAudioRecording()
                                } else {
                                    Task {
                                        await viewModel.startAudioRecording()
                                    }
                                }
                            } label: {
                                Image(systemName: viewModel.isRecordingAudio ? "stop.circle.fill" : "mic.circle.fill")
                                    .font(.title2)
                                    .foregroundStyle(viewModel.isRecordingAudio ? .red : .cyan.opacity(0.6))
                            }
                            
                            Spacer()
                            
                            Button {
                                sendMessageOrStop()
                            } label: {
                                Image(systemName: viewModel.isStreaming ? "stop.circle.fill" : "arrow.up.circle.fill")
                                    .font(.title)
                                    .foregroundStyle(viewModel.canSendMessage || viewModel.isStreaming ? .orange : .gray)
                                    .frame(width: 44, height: 44)
                            }
                            .disabled(!viewModel.canSendMessage && !viewModel.isStreaming)
                        }
                        .padding(.horizontal, 4)
                    }
                    .padding(6)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
            }
            
            if viewModel.isRecordingAudio {
                Color.black.opacity(0.5)
                    .ignoresSafeArea()
                    .onTapGesture {
                        viewModel.cancelAudioRecording()
                    }
                
                AudioRecordingView(
                    audioRecorder: viewModel.audioRecorder,
                    onStop: {
                        viewModel.stopAudioRecording()
                    },
                    onCancel: {
                        viewModel.cancelAudioRecording()
                    }
                )
                .transition(.scale.combined(with: .opacity))
            }
        }
    }

    
    // MARK: - Floating Input Button
    private var floatingInputButton: some View {
        Button {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                showInputBar = true
            }
        } label: {
            Image("chat")
                .font(.title3)
                .foregroundStyle(.white)
                .padding(20)
                .background(
                    Circle()
                        .fill(.orange.gradient)
                        .shadow(color: .orange.opacity(0.5), radius: 16, x: 0, y: 8)
                )
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.trailing, 20)
        .padding(.bottom, 20)
    }
    
    // MARK: - Helper Methods
    private func startNewChat() {
        sendingTask?.cancel()
        sendingTask = nil
        
        viewModel.stopStreaming()
        viewModel.currentSession = nil
        viewModel.currentSessionId = nil
        viewModel.messages = []
        viewModel.currentMessage = ""
        userHasScrolledUp = false
    }
    
    private func selectAIProvider(_ provider: AIProvider) {
        if viewModel.canUseAIProvider(provider) {
            viewModel.selectedAIProvider = provider
        } else {
            showSubscription = true
        }
    }
    
    private func handleScroll(_ offset: CGFloat) {
        let currentOffset = offset
        let delta = currentOffset - lastScrollOffset
        
        if delta > 30 {
            userHasScrolledUp = true
        } else if delta < -100 {
            userHasScrolledUp = false
        }
        
        if abs(delta) > 10 && !isUserScrolling {
            if delta > 50 && showInputBar {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                    showInputBar = false
                }
            } else if delta < -30 && !showInputBar {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                    showInputBar = true
                }
            }
        }
        
        lastScrollOffset = currentOffset
    }
    
    private func scrollToBottom(proxy: ScrollViewProxy, animated: Bool = true) {
        if animated {
            withAnimation {
                proxy.scrollTo(bottomID, anchor: .bottom)
            }
        } else {
            proxy.scrollTo(bottomID, anchor: .bottom)
        }
    }
    
    private func sendMessageOrStop() {
        if viewModel.isStreaming {
            sendingTask?.cancel()
            sendingTask = nil
            viewModel.stopStreaming()
        } else {
            guard sendingTask == nil else {
                print("⚠️ Already sending a message, ignoring")
                return
            }
            
            sendingTask = Task {
                defer {
                    sendingTask = nil
                }
                
                if viewModel.currentSessionId == nil {
                    let title = extractTitle(from: viewModel.currentMessage)
                    await viewModel.createSession(title: title)
                    try? await Task.sleep(nanoseconds: 500_000_000)
                    
                    guard viewModel.currentSessionId != nil else {
                        print("❌ Failed to create session")
                        return
                    }
                }
                
                await viewModel.sendMessage()
            }
        }
    }
    
    private func extractTitle(from message: String) -> String {
        let words = message.split(separator: " ").prefix(6)
        return String(words.joined(separator: " "))
    }
}

// MARK: - Scroll Offset Preference Key
struct ScrollOffsetPreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

#Preview {
    ChatView()
}
