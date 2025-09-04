//
// StreamingViewModel.swift
// Clarity-ai
//
// Created by Riptik Jhajhria on 18/09/25.
//

import SwiftUI
import Combine

@MainActor
final class StreamingViewModel: ObservableObject {
    @Published var isConnected: Bool = false
    @Published var connectionStatus: StreamingConnectionStatus = .disconnected
    @Published var currentAnalysisID: String? = nil

    // Live content that updates in real-time
    @Published var liveTranscript: String = ""
    @Published var liveSummary: String = ""
    @Published var liveTopics: [Topic] = []
    @Published var liveQuestions: [Question] = []
    @Published var liveInsights: [KeyInsight] = []

    // Progress tracking
    @Published var overallProgress: Int = 0
    @Published var currentChunkNumber: Int = 0
    @Published var totalChunks: Int = 0
    @Published var currentStage: String = ""
    @Published var estimatedTimeLeft: String = ""

    // Message history and debugging
    @Published var messageHistory: [StreamMessage] = []
    @Published var recentMessages: [StreamMessage] = []
    @Published var errorMessage: String? = nil
    @Published var debugMessages: [String] = []

    // Connection management
    @Published var isReconnecting: Bool = false
    @Published var reconnectAttempts: Int = 0
    @Published var showingConnectionDetails: Bool = false

    // Statistics
    @Published var totalMessagesReceived: Int = 0
    @Published var messagesPerSecond: Double = 0.0
    @Published var streamingDuration: TimeInterval = 0
    @Published var lastMessageTime: Date? = nil
    @Published var chunkCompletionTimes: [Int: Date] = [:]

    private var streamingTask: Task<Void, Never>? = nil
    private var reconnectionTask: Task<Void, Never>? = nil
    private var statisticsTask: Task<Void, Never>? = nil

    private let maxReconnectAttempts = 5
    private let baseReconnectDelay: TimeInterval = 2.0
    private let maxMessageHistory = 200
    private let maxRecentMessages = 20
    private let maxDebugMessages = 50

    private var streamStartTime: Date? = nil
    private var messageTimestamps: [Date] = []

    // Dependencies
    private let service: VideoAnalysisServiceProtocol

    init(service: VideoAnalysisServiceProtocol = VideoAnalysisService()) {
        self.service = service
        setupStatisticsTracking()
    }

    deinit {
        Task { @MainActor [weak self] in
            self?.disconnectStreaming()
        }
    }

    // MARK: - Public Methods
    func connectToAnalysis(_ analysisID: String) {
        guard !analysisID.isEmpty else {
            addDebugMessage("❌ Analysis ID is empty")
            return
        }

        addDebugMessage("🔌 Connecting to analysis: \(analysisID)")
        disconnectStreaming()
        currentAnalysisID = analysisID
        connectionStatus = .connecting
        isReconnecting = false
        reconnectAttempts = 0
        clearContent()
        startStreaming()
    }

    func disconnectStreaming() {
        addDebugMessage("🔌 Disconnecting streaming")
        streamingTask?.cancel()
        reconnectionTask?.cancel()
        statisticsTask?.cancel()
        connectionStatus = .disconnected
        isConnected = false
        isReconnecting = false
        currentAnalysisID = nil
        stopStatisticsTracking()
    }

    func reconnectStreaming() {
        guard currentAnalysisID != nil else { return }
        guard reconnectAttempts < maxReconnectAttempts else {
            addDebugMessage("❌ Max reconnection attempts reached (\(maxReconnectAttempts))")
            return
        }

        addDebugMessage("🔄 Reconnecting... attempt \(reconnectAttempts + 1)")
        isReconnecting = true
        reconnectAttempts += 1

        let delay = baseReconnectDelay * pow(2.0, Double(min(reconnectAttempts - 1, 4)))

        reconnectionTask = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            } catch {
                return // Task was cancelled
            }

            if !Task.isCancelled {
                await MainActor.run {
                    self?.startStreaming()
                }
            }
        }
    }

    func clearContent() {
        liveTranscript = ""
        liveSummary = ""
        liveTopics = []
        liveQuestions = []
        liveInsights = []
        overallProgress = 0
        currentChunkNumber = 0
        totalChunks = 0
        currentStage = ""
        estimatedTimeLeft = ""
        messageHistory = []
        recentMessages = []
        chunkCompletionTimes = [:]
        totalMessagesReceived = 0
        addDebugMessage("🧹 Cleared all content")
    }

    func clearMessages() {
        errorMessage = nil
    }

    func clearDebugMessages() {
        debugMessages = []
    }

    var hasContent: Bool {
        return !liveTranscript.isEmpty || !liveSummary.isEmpty ||
               !liveTopics.isEmpty || !liveQuestions.isEmpty || !liveInsights.isEmpty
    }

    var canReconnect: Bool {
        return connectionStatus == .error && reconnectAttempts < maxReconnectAttempts
    }

    // MARK: - Status Methods
    func getConnectionStatusText() -> String {
        switch connectionStatus {
        case .disconnected:
            return "Disconnected"
        case .connecting:
            return "Connecting..."
        case .connected:
            return "Connected • Live streaming"
        case .reconnecting:
            return "Reconnecting... (\(reconnectAttempts)/\(maxReconnectAttempts))"
        case .error:
            return "Connection Error"
        }
    }

    func getConnectionStatusColor() -> Color {
        switch connectionStatus {
        case .disconnected:
            return .gray
        case .connecting, .reconnecting:
            return .orange
        case .connected:
            return .green
        case .error:
            return .red
        }
    }

    func getProgressText() -> String {
        if overallProgress > 0 {
            return "\(overallProgress)% complete"
        }

        return currentStage.isEmpty ? "Starting analysis..." : currentStage
    }

    func getChunkProgressText() -> String {
        if totalChunks > 0 {
            return "Processing chunk \(currentChunkNumber) of \(totalChunks)"
        }
        return ""
    }

    func getStatisticsText() -> String {
        let duration = streamingDuration > 0 ? String(format: "%.1fs", streamingDuration) : "0s"
        let rate = messagesPerSecond > 0 ? String(format: "%.1f msg/s", messagesPerSecond) : "0 msg/s"
        return "\(totalMessagesReceived) messages • \(rate) • \(duration)"
    }

    // MARK: - Private Methods
    private func startStreaming() {
        guard let analysisID = currentAnalysisID else {
            addDebugMessage("❌ No analysis ID set")
            return
        }

        streamingTask?.cancel()

        streamingTask = Task { [weak self] in
            guard let self = self else { return }

            await MainActor.run {
                self.streamStartTime = Date()
                self.connectionStatus = self.isReconnecting ? .reconnecting : .connecting
                self.startStatisticsTracking()
                self.addDebugMessage("🚀 Starting stream for analysis: \(analysisID)")
            }

            do {
                var firstMessageReceived = false

                for try await message in await service.streamAnalysisResults(analysisID: analysisID) {
                    if Task.isCancelled { break }

                    await MainActor.run {
                        if !firstMessageReceived {
                            firstMessageReceived = true
                            self.addDebugMessage("✅ First message received - connection established")
                            self.connectionStatus = .connected
                            self.isConnected = true
                            self.isReconnecting = false
                            self.errorMessage = nil
                        }

                        self.processStreamingMessage(message)
                    }
                }

                if !Task.isCancelled {
                    await MainActor.run {
                        self.addDebugMessage("ℹ️ Stream ended normally")
                        self.isConnected = false
                        self.connectionStatus = .disconnected
                    }
                }

            } catch {
                if !Task.isCancelled {
                    await MainActor.run {
                        self.addDebugMessage("❌ Streaming error: \(error)")
                        self.handleStreamingError(error)
                    }
                }
            }
        }
    }

    // FIXED: Complete message processing for your backend's data structure
    private func processStreamingMessage(_ message: StreamMessage) {
        totalMessagesReceived += 1
        lastMessageTime = Date()
        messageTimestamps.append(Date())

        // Keep only timestamps from the last second for rate calculation
        let oneSecondAgo = Date().addingTimeInterval(-1)
        messageTimestamps = messageTimestamps.filter { $0 > oneSecondAgo }

        // Add to message history
        messageHistory.append(message)
        if messageHistory.count > maxMessageHistory {
            messageHistory.removeFirst()
        }

        recentMessages.append(message)
        if recentMessages.count > maxRecentMessages {
            recentMessages.removeFirst()
        }

        addDebugMessage("📨 [\(totalMessagesReceived)] \(message.eventTypeEnum) - chunk \(message.chunkNumber)")

        switch message.eventTypeEnum {
        case .analysisStarted:
            currentStage = "Analysis started"
            addDebugMessage("🎬 Analysis started")

        case .chunkStarted:
            currentChunkNumber = message.chunkNumber
            currentStage = "Processing chunk \(message.chunkNumber)"
            addDebugMessage("🎯 Started chunk \(message.chunkNumber)")

        case .audioExtracted:
            currentStage = "Audio extracted for chunk \(message.chunkNumber)"
            addDebugMessage("🎵 Audio extracted for chunk \(message.chunkNumber)")

        case .transcriptReady:
            // FIXED: Extract transcript from data.text field
            if let data = message.data, let text = data.text {
                appendToTranscript(text)
                currentStage = "Transcript ready for chunk \(message.chunkNumber)"
                addDebugMessage("📝 Transcript ready: \(text.count) characters")
            }

        case .summaryGenerated:
            // FIXED: Extract summary from data.summary field
            if let data = message.data, let summary = data.summary {
                appendToSummary(summary)
                currentStage = "Summary generated for chunk \(message.chunkNumber)"
                addDebugMessage("📄 Summary generated: \(summary.count) characters")
            }

        case .topicsGenerated:
            // FIXED: Extract topics from data.topics array
            if let data = message.data, let topics = data.topics {
                appendTopics(topics)
                currentStage = "Topics generated for chunk \(message.chunkNumber)"
                addDebugMessage("🏷️ Topics generated: \(topics.count) topics")
            }

        case .questionsGenerated:
            // FIXED: Extract questions from data.questions array
            if let data = message.data, let questions = data.questions {
                appendQuestions(questions)
                currentStage = "Questions generated for chunk \(message.chunkNumber)"
                addDebugMessage("❓ Questions generated: \(questions.count) questions")
            }

        case .insightsGenerated:
            // FIXED: Extract insights from data.insights array
            if let data = message.data, let insights = data.insights {
                appendInsights(insights)
                currentStage = "Insights generated for chunk \(message.chunkNumber)"
                addDebugMessage("💡 Insights generated: \(insights.count) insights")
            }

        case .chunkCompleted:
            currentStage = "Chunk \(message.chunkNumber) completed"
            chunkCompletionTimes[message.chunkNumber] = Date()
            addDebugMessage("✅ Chunk \(message.chunkNumber) completed")

        case .chunkFailed:
            currentStage = "Chunk \(message.chunkNumber) failed"
            addDebugMessage("❌ Chunk \(message.chunkNumber) failed")

        case .analysisProgress:
            if let progress = message.progress {
                overallProgress = progress.overallProgress
                totalChunks = progress.totalChunks
                currentChunkNumber = max(currentChunkNumber, progress.completedChunks)
                currentStage = progress.currentStage
                estimatedTimeLeft = progress.estimatedTimeLeft ?? ""
                
                addDebugMessage("📊 Progress: \(progress.overallProgress)% (\(progress.completedChunks)/\(progress.totalChunks))")
            }
            
        case .analysisCompleted:
            overallProgress = 100
            currentStage = "Analysis completed! 🎉"
            estimatedTimeLeft = ""
            addDebugMessage("🎉 Analysis completed successfully!")
            Task { [weak self] in
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                await MainActor.run { self?.disconnectStreaming() }
            }
            
        case .analysisFailed:
            currentStage = "Analysis failed"
            addDebugMessage("💥 Analysis failed")
            handleStreamingError(StreamingError.analysisFailed)
        }
    }

    // MARK: - Content Appending Methods
    private func appendToTranscript(_ text: String) {
        if !liveTranscript.isEmpty {
            liveTranscript += "\n\n"
        }
        liveTranscript += text
        addDebugMessage("📝 Appended transcript: \(text.prefix(30))... (\(text.count) chars)")
    }

    private func appendToSummary(_ summary: String) {
        if !liveSummary.isEmpty {
            liveSummary += "\n\n---\n\n"
        }
        liveSummary += summary
        addDebugMessage("📄 Appended summary: \(summary.prefix(30))... (\(summary.count) chars)")
    }

    private func appendTopics(_ topics: [Topic]) {
        let newTopics = topics.filter { newTopic in
            !liveTopics.contains { $0.id == newTopic.id }
        }

        liveTopics.append(contentsOf: newTopics)
        addDebugMessage("🏷️ Added \(newTopics.count) new topics (total: \(liveTopics.count))")
    }

    private func appendQuestions(_ questions: [Question]) {
        let newQuestions = questions.filter { newQuestion in
            !liveQuestions.contains { $0.id == newQuestion.id }
        }

        liveQuestions.append(contentsOf: newQuestions)
        addDebugMessage("❓ Added \(newQuestions.count) new questions (total: \(liveQuestions.count))")
    }

    private func appendInsights(_ insights: [KeyInsight]) {
        let newInsights = insights.filter { newInsight in
            !liveInsights.contains { $0.id == newInsight.id }
        }

        liveInsights.append(contentsOf: newInsights)
        addDebugMessage("💡 Added \(newInsights.count) new insights (total: \(liveInsights.count))")
    }

    // MARK: - Error Handling
    private func handleStreamingError(_ error: Error) {
        connectionStatus = .error
        isConnected = false

        let errorDescription: String
        if let streamingError = error as? StreamingError {
            errorDescription = streamingError.localizedDescription
        } else if let networkError = error as? NetworkError {
            errorDescription = networkError.localizedDescription
        } else {
            errorDescription = "Streaming connection lost: \(error.localizedDescription)"
        }

        errorMessage = errorDescription
        addDebugMessage("💥 Error: \(errorDescription)")

        // Auto-reconnect if not at limit
        if reconnectAttempts < maxReconnectAttempts && currentAnalysisID != nil {
            connectionStatus = .reconnecting
            addDebugMessage("🔄 Auto-reconnecting in \(baseReconnectDelay * pow(2.0, Double(reconnectAttempts)))s")
            reconnectStreaming()
        } else {
            addDebugMessage("🛑 Max reconnect attempts reached or no analysis ID")
        }
    }

    // MARK: - Statistics and Debug
    private func setupStatisticsTracking() {
        totalMessagesReceived = 0
        messagesPerSecond = 0.0
        streamingDuration = 0
        lastMessageTime = nil
        messageTimestamps = []
        streamStartTime = nil
    }

    private func startStatisticsTracking() {
        statisticsTask?.cancel()
        statisticsTask = Task { [weak self] in
            while !Task.isCancelled {
                await MainActor.run {
                    self?.updateStatistics()
                }
                try? await Task.sleep(nanoseconds: 250_000_000) // Update every 250ms
            }
        }
    }

    private func stopStatisticsTracking() {
        statisticsTask?.cancel()
    }

    private func updateStatistics() {
        if let startTime = streamStartTime {
            streamingDuration = Date().timeIntervalSince(startTime)
        }

        messagesPerSecond = Double(messageTimestamps.count)
    }

    private func addDebugMessage(_ message: String) {
        let timestamp = DateFormatter.timestamp.string(from: Date())
        let debugMessage = "[\(timestamp)] \(message)"

        debugMessages.append(debugMessage)
        if debugMessages.count > maxDebugMessages {
            debugMessages.removeFirst()
        }

        print(debugMessage)
    }

    // MARK: - Export
    func exportStreamingData() -> StreamingExportData {
        return StreamingExportData(
            analysisId: currentAnalysisID ?? "",
            transcript: liveTranscript,
            summary: liveSummary,
            topics: liveTopics,
            questions: liveQuestions,
            insights: liveInsights,
            messageHistory: messageHistory,
            statistics: StreamingStatistics(
                totalMessages: totalMessagesReceived,
                messagesPerSecond: messagesPerSecond,
                streamingDuration: streamingDuration,
                reconnectAttempts: reconnectAttempts
            ),
            exportedAt: Date()
        )
    }
}

// MARK: - Extensions
private extension DateFormatter {
    static let timestamp: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss.SSS"
        return formatter
    }()
}
