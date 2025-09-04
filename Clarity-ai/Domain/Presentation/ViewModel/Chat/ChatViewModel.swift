//
// ChatViewModel.swift
// Clarity-ai
//
// Created by Riptik Jhajhria on 11/10/25.
//

import SwiftUI
import Combine

@MainActor
final class ChatViewModel: ObservableObject {
    @Published var newSessionTitle = ""
    @Published var selectedAIProvider: AIProvider = .free
    @Published var currentMessage = ""
    @Published var sessions: [ChatSession] = []
    @Published var currentSession: ChatSession?
    @Published var currentSessionId: String?
    @Published var messages: [ChatMessage] = []
    
    @Published var activeStreamingContent = ""
    @Published var isStreamingActive = false
    @Published var streamingTokenUsage: TokenUsage?
    
    @Published var isStreaming = false
    @Published var errorMessage: String?
    @Published var isLoading = false
    @Published var isSendingMessage = false
    @Published var showSessionDetails = false
    @Published var isFormValid = false
    @Published var messageValidationError: String?
    
    @Published var selectedAttachments: [URL] = []
    @Published var isRecordingAudio = false
    @Published var recordingDuration: TimeInterval = 0
    
    @Published var chatLimits: ChatLimits = ChatLimits(
        dailyMessageLimit: 50,
        maxMessageLength: 500,
        maxActiveSessions: 3,
        supportedAIProviders: [.free],
        planName: "Free Plan"
    )
    
    @Published var dailyMessageCount: Int = 0
    @Published var activeSessionsCount: Int = 0
    @Published var currentPage = 1
    @Published var hasMoreSessions = false
    @Published var hasMoreMessages = false
    
    private var streamingMessageId: String?
    private var cancellables = Set<AnyCancellable>()
    private var streamingTask: Task<Void, Never>?
    private let useCase: ChatUseCaseProtocol
    let audioRecorder = AudioRecorderManager()
    
    init(useCase: ChatUseCaseProtocol = ChatUseCase()) {
        self.useCase = useCase
        setupBindings()
        loadInitialData()
        loadChatLimits()
    }
    
    deinit {
        streamingTask?.cancel()
    }
    
    func createSession(title: String? = nil) async {
        isLoading = true
        errorMessage = nil
        
        let sessionTitle = title ?? "New Chat \(Date().formatted(date: .abbreviated, time: .omitted))"
        
        guard !sessionTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            errorMessage = "Please enter a session title"
            isLoading = false
            return
        }
        
        do {
            let response = try await useCase.createSession(
                title: sessionTitle,
                aiProvider: selectedAIProvider
            )
            
            currentSessionId = response.sessionId
            
            currentSession = ChatSession(
                id: response.sessionId,
                userId: String(describing: response.sessionId.hashValue),
                title: response.title,
                aiProvider: response.aiProvider,
                status: response.status,
                messageCount: 0,
                totalTokenUsage: nil,
                createdAt: response.createdAt,
                updatedAt: response.createdAt,
                lastMessageAt: nil,
                metadata: [:]
            )
            
            await loadUserSessions()
        } catch {
            handleError(error)
            currentSessionId = nil
            currentSession = nil
        }
        
        isLoading = false
    }

    func loadUserSessions(page: Int = 1, status: SessionStatus? = .active) async {
        isLoading = true
        errorMessage = nil
        
        do {
            let response = try await useCase.getUserSessions(
                page: page,
                pageSize: 20,
                status: status
            )
            
            if page == 1 {
                sessions = response.sessions
            } else {
                sessions.append(contentsOf: response.sessions)
            }
            
            currentPage = page
            hasMoreSessions = response.hasNext
            activeSessionsCount = response.totalSessions
        } catch {
            handleError(error)
        }
        
        isLoading = false
    }
    
    func loadSession(sessionId: String) async {
        isLoading = true
        errorMessage = nil
        
        do {
            let session = try await useCase.getSession(sessionId: sessionId)
            currentSession = session
            currentSessionId = sessionId
            await loadChatHistory(sessionId: sessionId)
        } catch {
            handleError(error)
        }
        
        isLoading = false
    }
    
    func deleteSession(sessionId: String) async {
        isLoading = true
        errorMessage = nil
        
        do {
            let response = try await useCase.deleteSession(sessionId: sessionId)
            if response.success {
                if currentSessionId == sessionId {
                    currentSession = nil
                    currentSessionId = nil
                    messages = []
                }
                await loadUserSessions()
            }
        } catch {
            handleError(error)
        }
        
        isLoading = false
    }
    
    func loadChatHistory(sessionId: String, page: Int = 1) async {
        isLoading = true
        errorMessage = nil
        
        do {
            let response = try await useCase.getChatHistory(
                sessionId: sessionId,
                page: page,
                pageSize: 50
            )
            
            if page == 1 {
                messages = response.messages
            } else {
                messages.insert(contentsOf: response.messages, at: 0)
            }
            
            hasMoreMessages = response.hasNext
        } catch {
            handleError(error)
        }
        
        isLoading = false
    }
    
    func sendMessage() async {
        guard !isStreaming && !isSendingMessage else {
            return
        }
        
        guard validateMessage() else { return }
        
        let messageContent = currentMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        currentMessage = ""
        
        guard let sessionId = currentSessionId else {
            errorMessage = "Session not created. Please try again."
            currentMessage = messageContent 
            return
        }
        
        let userMessage = ChatMessage(
            id: UUID().uuidString,
            sessionId: sessionId,
            content: messageContent,
            role: .user,
            timestamp: Date(),
            attachments: nil,
            tokenUsage: nil,
            metadata: nil
        )
        
        messages.append(userMessage)
        await streamChatResponse(sessionId: sessionId, userMessage: messageContent)
    }

    
    private func streamChatResponse(sessionId: String, userMessage: String) async {
        if let existingTask = streamingTask {
            existingTask.cancel()
            streamingTask = nil
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        
        isStreaming = true
        isSendingMessage = true
        activeStreamingContent = ""
        isStreamingActive = true
        streamingTokenUsage = nil
        errorMessage = nil
        
        let aiMessageId = UUID().uuidString
        streamingMessageId = aiMessageId
        
        isSendingMessage = false
        
        streamingTask = Task { @MainActor in
            do {
                var finalMessageId = aiMessageId
                
                for try await chunk in useCase.streamChat(sessionId: sessionId, userMessage: userMessage) {
                    if Task.isCancelled {
                        break
                    }
                    
                    if let delta = chunk.delta, !delta.isEmpty {
                        activeStreamingContent += delta
                        streamingTokenUsage = chunk.tokenUsage
                        
                        if let msgId = chunk.messageId {
                            finalMessageId = msgId
                        }
                    }
                    
                    if chunk.isComplete {
                        let completedMessage = ChatMessage(
                            id: finalMessageId,
                            sessionId: sessionId,
                            content: activeStreamingContent,
                            role: .assistant,
                            timestamp: Date(),
                            attachments: nil,
                            tokenUsage: streamingTokenUsage,
                            metadata: nil
                        )
                        
                        messages.append(completedMessage)
                        
                        isStreaming = false
                        isStreamingActive = false
                        activeStreamingContent = ""
                        streamingTokenUsage = nil
                        streamingMessageId = nil
                        streamingTask = nil
                        dailyMessageCount += 1
                        break
                    }
                    
                    if let error = chunk.error {
                        throw NSError(domain: "ChatStream", code: -1, userInfo: [NSLocalizedDescriptionKey: error])
                    }
                }
            } catch {
                handleError(error)
                isStreamingActive = false
                activeStreamingContent = ""
                streamingTokenUsage = nil
                streamingMessageId = nil
            }
            
            isStreaming = false
            streamingTask = nil
        }
    }

    func stopStreaming() {
        streamingTask?.cancel()
        streamingTask = nil
        isStreaming = false
        isSendingMessage = false
        isStreamingActive = false
        activeStreamingContent = ""
        streamingTokenUsage = nil
        streamingMessageId = nil
    }
    
    func selectSession(_ session: ChatSession) {
        currentSession = session
        currentSessionId = session.id
        Task {
            await loadChatHistory(sessionId: session.id)
        }
    }
    
    func clearMessages() {
        errorMessage = nil
    }
    
    func validateMessage() -> Bool {
        let trimmed = currentMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard !trimmed.isEmpty else {
            messageValidationError = "Message cannot be empty"
            return false
        }
        
        guard trimmed.count <= chatLimits.maxMessageLength else {
            messageValidationError = "Message is too long (max \(chatLimits.maxMessageLength) characters)"
            return false
        }
        
        guard dailyMessageCount < chatLimits.dailyMessageLimit else {
            errorMessage = "Daily message limit reached"
            return false
        }
        
        messageValidationError = nil
        return true
    }
    
    func getAvailableAIProviders() -> [AIProvider] {
        return useCase.getSupportedAIProviders()
    }
    
    func canUseAIProvider(_ provider: AIProvider) -> Bool {
        return chatLimits.supportedAIProviders.contains(provider)
    }
    
    func getRemainingMessages() -> Int {
        return max(0, chatLimits.dailyMessageLimit - dailyMessageCount)
    }
    
    func addAttachment(_ url: URL) {
        guard selectedAttachments.count < 15 else {
            errorMessage = "Maximum 15 attachments allowed"
            return
        }
        selectedAttachments.append(url)
    }

    func removeAttachment(_ url: URL) {
        selectedAttachments.removeAll { $0 == url }
    }

    func clearAttachments() {
        selectedAttachments.removeAll()
    }

    func startAudioRecording() async {
        let hasPermission = await audioRecorder.requestPermission()
        
        guard hasPermission else {
            errorMessage = "Microphone permission denied. Please enable it in Settings."
            return
        }
        
        do {
            _ = try audioRecorder.startRecording()
            isRecordingAudio = true
        } catch {
            errorMessage = "Failed to start recording: \(error.localizedDescription)"
        }
    }

    func stopAudioRecording() {
        guard let audioURL = audioRecorder.stopRecording() else { return }
        isRecordingAudio = false
        addAttachment(audioURL)
    }

    func cancelAudioRecording() {
        audioRecorder.cancelRecording()
        isRecordingAudio = false
    }
    
    private func setupBindings() {
        Publishers.CombineLatest($newSessionTitle, $selectedAIProvider)
            .map { title, _ in
                !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            }
            .assign(to: &$isFormValid)
        
        $errorMessage
            .debounce(for: .seconds(5), scheduler: RunLoop.main)
            .sink { [weak self] _ in
                self?.errorMessage = nil
            }
            .store(in: &cancellables)
    }
    
    private func loadInitialData() {
        Task {
            await loadUserSessions()
            loadUsageStats()
        }
    }
    
    private func loadChatLimits() {
        chatLimits = useCase.getChatLimits()
    }
    
    private func loadUsageStats() {
        let today = Calendar.current.startOfDay(for: Date())
        dailyMessageCount = messages.filter { message in
            message.role == .user && message.timestamp >= today
        }.count
    }
    
    private func handleError(_ error: Error) {
        print("ChatViewModel Error: \(error)")
        errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
    }
}

extension ChatViewModel {
    var hasActiveSession: Bool {
        return currentSessionId != nil && currentSession != nil
    }
    
    var sessionTitle: String {
        return currentSession?.title ?? "New Chat"
    }
    
    var canSendMessage: Bool {
        let trimmed = currentMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmed.isEmpty &&
        trimmed.count <= chatLimits.maxMessageLength &&
        dailyMessageCount < chatLimits.dailyMessageLimit &&
        !isSendingMessage &&
        !isStreaming  
    }
    
    var sendButtonTitle: String {
        if isStreaming {
            return "AI is responding..."
        } else if isSendingMessage {
            return "Sending..."
        } else {
            return "Send"
        }
    }
    
    var canCreateSession: Bool {
        return isFormValid && !isLoading && activeSessionsCount < chatLimits.maxActiveSessions
    }
}
