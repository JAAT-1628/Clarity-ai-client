//
// VideoAnalysisViewModel.swift
// Clarity-ai
//
// Created by Riptik Jhajhria on 18/09/25.
//

import SwiftUI
import Combine

@MainActor
final class VideoAnalysisViewModel: ObservableObject {
    // Input/UI state
    @Published var videoURL = ""
    @Published var videoTitle = ""
    @Published var selectedAIProvider: AIProvider = .free
    
    // Analysis state
    @Published var isAnalyzing = false
    @Published var analysisProgress: Double = 0.0
    @Published var currentAnalysisID: String? = nil
    @Published var analysisStatus: AnalysisStatus = .pending
    @Published var estimatedTimeRemaining = ""
    @Published var currentAnalysis: VideoAnalysis? = nil
    @Published var allAnalysis: [VideoAnalysis] = []
    @Published var searchResults: [VideoAnalysis] = []
    
    // UI feedback
    @Published var searchQuery = ""
    @Published var errorMessage: String? = nil
    @Published var successMessage: String? = nil
    @Published var isLoading = false
    @Published var showAnalysisDetails = false
    @Published var isFormValid = false
    @Published var urlValidationMessage: String? = nil
    
    // Limits/usage
    @Published var analysisLimits: AnalysisLimits = AnalysisLimits()
    @Published var dailyUsageCount: Int = 0
    @Published var activeAnalysesCount: Int = 0
    
    private var cancellables = Set<AnyCancellable>()
    private var statusPollingTask: Task<Void, Never>? = nil
    private var streamingTask: Task<Void, Never>? = nil
    
    // Dependency
    private let useCase: VideoAnalysisUseCaseProtocol
    
    init(useCase: VideoAnalysisUseCaseProtocol = VideoAnalysisUseCase()) {
        self.useCase = useCase
        setupBindings()
        loadInitialData()
        loadAnalysisLimits()
    }
    
    deinit {
        streamingTask?.cancel()
        statusPollingTask?.cancel()
    }
    
    // MARK: - Public Methods
    func startVideoAnalysis() async {
        guard validateForm() else { return }
        
        isAnalyzing = true
        isLoading = true
        errorMessage = nil
        successMessage = nil
        analysisProgress = 0.0
        estimatedTimeRemaining = ""
        
        do {
            let userID = getUserID()
            let title = videoTitle.isEmpty ? extractTitleFromURL() : videoTitle
            
            let response = try await useCase.startVideoAnalysis(
                userID: userID,
                videoURL: videoURL,
                videoTitle: title,
                aiProvider: selectedAIProvider
            )
            
            currentAnalysisID = response.analysisId
            analysisStatus = response.analysisStatus
            successMessage = response.message
            
            await loadAllAnalysis()
            loadUsageStats()
            
            startStreamingResultsIfAvailable(analysisID: response.analysisId)
            startStatusPolling(analysisID: response.analysisId)
        } catch {
            handleError(error)
            isAnalyzing = false
        }
        
        isLoading = false
    }
    
    func cancelAnalysis() {
        streamingTask?.cancel()
        statusPollingTask?.cancel()
        isAnalyzing = false
        analysisProgress = 0.0
        currentAnalysis = nil
        analysisStatus = .cancelled
        estimatedTimeRemaining = ""
        successMessage = "Analysis cancelled"
        Task { await loadAllAnalysis() }
    }
    
    func refreshAnalysis(id: String) async {
        isLoading = true
        errorMessage = nil
        
        do {
            let status = try await useCase.getAnalysisStatus(analysisID: id)
            
            analysisProgress = min(max(Double(status.progressPercentage) / 100.0, 0.0), 1.0)
            analysisStatus = status.analysisStatus
            estimatedTimeRemaining = status.estimatedCompletion
            
            if analysisStatus == .completed {
                await loadCompleteAnalysis(id: id)
                stopAnalysis()
            }
            
            await loadAllAnalysis()
        } catch {
            handleError(error)
        }
        
        isLoading = false
    }
    
    func loadCompleteAnalysis(id: String) async {
        isLoading = true
        errorMessage = nil
        
        do {
            let analysis = try await useCase.getCompleteAnalysis(analysisID: id)
            currentAnalysis = analysis
            await loadAllAnalysis()
        } catch {
            handleError(error)
        }
        
        isLoading = false
    }
    
    func getAllAnalysis() async {
        isLoading = true
        errorMessage = nil
        
        do {
            let userID = UserDefaults.standard.string(forKey: "user_id")
            let analysis = try await useCase.getAllAnalysis(userID: userID ?? "")
            allAnalysis = analysis.analysis
        } catch {
            handleError(error)
        }
        
        isLoading = false
    }
    
    func deleteAnalysis(id: String) {
        useCase.deleteLocalAnalysis(id: id)
        
        if currentAnalysisID == id {
            currentAnalysis = nil
            currentAnalysisID = nil
        }
        
        Task {
            await loadAllAnalysis()
            loadUsageStats()
        }
        
        successMessage = "Analysis deleted"
    }
    
    func searchAnalysis(query: String) {
        searchQuery = query
        searchResults = useCase.searchLocalAnalysis(query: query)
    }
    
    func clearMessages() {
        errorMessage = nil
        successMessage = nil
    }
    
    func validateVideoURL() {
        let trimmed = videoURL.trimmingCharacters(in: .whitespacesAndNewlines)
        
        if trimmed.isEmpty {
            urlValidationMessage = nil
            return
        }
        
        let isValid = useCase.validateVideoURL(trimmed)
        if isValid {
            if trimmed.contains("youtube.com") || trimmed.contains("youtu.be") {
                urlValidationMessage = "✅ YouTube video detected"
            } else if trimmed.contains("vimeo.com") {
                urlValidationMessage = "✅ Vimeo video detected"
            } else if trimmed.contains("drive.google.com") {
                urlValidationMessage = "✅ Google Drive video detected"
            } else {
                urlValidationMessage = "✅ Valid URL"
            }
        } else {
            urlValidationMessage = "⚠️ Invalid or unsupported video URL"
        }
    }
    
    func getAvailableAIProviders() -> [AIProvider] {
        return useCase.getAnalysisLimits().supportedAIProviders
    }
    
    func canUseAIProvider(_ provider: AIProvider) -> Bool {
        return getAvailableAIProviders().contains(provider)
    }
    
    func getRemainingAnalyses() -> Int {
        return max(0, analysisLimits.dailyLimit - dailyUsageCount)
    }
    
    // MARK: - Private Methods
    private func setupBindings() {
        Publishers.CombineLatest3($videoURL, $videoTitle, $selectedAIProvider)
            .map { url, _, _ in
                !url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            }
            .assign(to: &$isFormValid)
        
        $videoURL
            .debounce(for: .milliseconds(400), scheduler: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                self.validateVideoURL()
            }
            .store(in: &cancellables)
    }
    
    private func loadInitialData() {
        Task {
            await loadAllAnalysis()
            loadUsageStats()
            loadDraftData()
        }
    }
    
    func loadAllAnalysis() async {
        let userID = UserDefaults.standard.string(forKey: "user_id")
        let analysis = try? await useCase.getAllAnalysis(userID: userID ?? "")
        allAnalysis = analysis?.analysis ?? []
        searchResults = allAnalysis
    }
    
    private func loadUsageStats() {
        let today = Calendar.current.startOfDay(for: Date())
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: today) ?? Date()
        
        dailyUsageCount = allAnalysis.filter { analysis in
            analysis.createdAt >= today && analysis.createdAt < tomorrow
        }.count
        
        activeAnalysesCount = allAnalysis.filter { analysis in
            analysis.analysisStatus.isActive
        }.count
    }
    
    private func loadAnalysisLimits() {
        analysisLimits = useCase.getAnalysisLimits()
    }
    
    private func validateForm() -> Bool {
        let trimmedURL = videoURL.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard !trimmedURL.isEmpty else {
            errorMessage = "Please enter a video URL"
            return false
        }
        
        guard useCase.validateVideoURL(trimmedURL) else {
            errorMessage = "Please enter a valid supported video URL"
            return false
        }
        
        guard getRemainingAnalyses() > 0 else {
            errorMessage = "Daily analysis limit reached"
            return false
        }
        
        guard canUseAIProvider(selectedAIProvider) else {
            errorMessage = "Selected AI provider not available in your plan"
            return false
        }
        
        return true
    }
    
    func clearForm() {
        videoURL = ""
        videoTitle = ""
        selectedAIProvider = .free
        urlValidationMessage = nil
        clearDraftData()
    }
    
    private func startStreamingResultsIfAvailable(analysisID: String) {
        streamingTask?.cancel()
        streamingTask = Task {
            do {
                for try await message in await useCase.streamAnalysisResults(analysisID: analysisID) {
                    await MainActor.run {
                        if self.analysisStatus == .processing { self.analysisStatus = .streaming }
                        if let p = message.progress {
                            self.analysisProgress = min(max(Double(p.overallProgress) / 100.0, 0.0), 1.0)
                        }
                        let evt = (message.eventTypeEnum.rawValue)
                        if evt == "analysis_completed" {
                            Task {
                                await self.loadCompleteAnalysis(id: analysisID)
                                self.stopAnalysis()
                            }
                        }
                    }
                }
            } catch {
                print("Streaming error: \(error)")
            }
        }
    }

    
    private func startStatusPolling(analysisID: String) {
        statusPollingTask?.cancel()
        statusPollingTask = Task { [weak self] in
            guard let self else { return }
            var interval: UInt64 = 2_000_000_000
            let maxInterval: UInt64 = 30_000_000_000
            
            while !Task.isCancelled && self.isAnalyzing {
                if self.analysisStatus == .streaming { break }
                
                await self.refreshAnalysis(id: analysisID)
                if self.analysisStatus.isFinished { break }
                
                try? await Task.sleep(nanoseconds: interval)
                interval = min(interval * 2, maxInterval)
            }
        }
    }
    
    
    private func stopAnalysis() {
        streamingTask?.cancel()
        statusPollingTask?.cancel()
        isAnalyzing = false
        analysisProgress = 1.0
        
        Task {
            await loadAllAnalysis()
            loadUsageStats()
        }
    }
    
    private func extractTitleFromURL() -> String {
        let url = videoURL.trimmingCharacters(in: .whitespacesAndNewlines)
        
        if url.contains("youtube.com") || url.contains("youtu.be") {
            return "YouTube Video"
        } else if url.contains("vimeo.com") {
            return "Vimeo Video"
        } else if url.contains("drive.google.com") {
            return "Google Drive Video"
        }
        
        return "Video Analysis"
    }
    
    private func getUserID() -> Int64 {
        if let userIDString = UserDefaults.standard.string(forKey: "user_id") {
            return Int64(userIDString) ?? 1
        }
        return 1
    }
    
    private func handleError(_ error: Error) {
        print("VideoAnalysisViewModel Error: \(error)")
        errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        
        Task {
            try await Task.sleep(nanoseconds: 5_000_000_000)
            await MainActor.run {
                self.errorMessage = nil
            }
        }
    }
    
    // MARK: - Draft Data Management
    func saveCurrentAnalysis() async {
        guard hasFormData() else { return }
        UserDefaults.standard.set(videoURL, forKey: "draft_video_url")
        UserDefaults.standard.set(videoURL, forKey: "draft_video_title")
    }
    
    func loadDraftData() {
        if let draftVideoURL = UserDefaults.standard.string(forKey: "draft_video_url") {
            videoURL = draftVideoURL
        }
    }
    
    func clearDraftData() {
        UserDefaults.standard.removeObject(forKey: "draft_project_name")
        UserDefaults.standard.removeObject(forKey: "draft_video_url")
        UserDefaults.standard.removeObject(forKey: "draft_video_title")
    }
    
    func hasFormData() -> Bool {
        return !videoURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !videoTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

// MARK: - Computed Properties Extension
extension VideoAnalysisViewModel {
    var progressText: String {
        if isAnalyzing {
            let percentage = Int(analysisProgress * 100)
            return "Analyzing... \(percentage)%"
        }
        return ""
    }
    
    var statusText: String {
        switch analysisStatus {
        case .pending:
            return "Preparing analysis..."
        case .processing:
            return "Processing video chunks..."
        case .streaming:
            return "Generating insights..."
        case .completed:
            return "Analysis completed!"
        case .failed:
            return "Analysis failed"
        case .cancelled:
            return "Analysis cancelled"
        }
    }
    
    var canStartAnalysis: Bool {
        return isFormValid && !isAnalyzing && !isLoading
    }
    
    var analysisButtonTitle: String {
        if isAnalyzing {
            return "Analyzing..."
        } else if isLoading {
            return "Starting..."
        } else {
            return "Start Analysis"
        }
    }
}

