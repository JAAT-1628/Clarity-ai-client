//
//  VideoAnalysisRepository.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 16/09/25.
//

import Foundation

protocol VideoAnalysisRepositoryProtocol {
    func startVideoAnalysis(userID: Int64, videoURL: String, videoTitle: String, aiProvider: String) async throws -> StartVideoAnalysisResponse
    func getAnalsisStatus(analysisID: String) async throws -> AnalysisStatusResponse
    func getCompleteAnalysis(analysisID: String) async throws -> VideoAnalysis
    func getAllAnalysis(userId: String) async throws -> GetAllAnalysisResponse
    func streamAnalysisResults(analysisID: String) async -> AsyncThrowingStream<StreamMessage, Error>
    
    func saveAnalysisLocally(_ analysis: VideoAnalysis)
    func getLocalAnalysis() -> [VideoAnalysis]
    func updateLocalAnalysis(_ analysis: VideoAnalysis)
    func deleteLocalAnalysis(id: String)
    func searchLocalAnalysis(query: String) -> [VideoAnalysis]
}

final class VideoAnalysisRepository: VideoAnalysisRepositoryProtocol {
    private let networkService: VideoAnalysisServiceProtocol
    private let localStorageKey = "SavedVideoAnalysis"
    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()
    
    init(networkService: VideoAnalysisServiceProtocol = VideoAnalysisService()) {
        self.networkService = networkService
        
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS'Z'"
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        
        decoder.dateDecodingStrategy = .formatted(formatter)
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        
        encoder.dateEncodingStrategy = .formatted(formatter)
        encoder.keyEncodingStrategy = .convertToSnakeCase
    }
    
    func startVideoAnalysis(userID: Int64, videoURL: String, videoTitle: String, aiProvider: String) async throws -> StartVideoAnalysisResponse {
        guard !videoURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw NetworkError.invalidVideoURL
        }
        
        guard !videoTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw NetworkError.badRequest
        }
        
        let request = StartVideoAnalysisRequest(
            userId: userID,
            videoUrl: videoURL.trimmingCharacters(in: .whitespacesAndNewlines),
            videoTitle: videoTitle.trimmingCharacters(in: .whitespacesAndNewlines),
            aiProvider: aiProvider,
            options: ProcessingOptions(
                chunkDurationMinutes: 3,
                enableRealTimeStreaming: true,
                analysisTypes: ["transcript", "summary", "topics", "questions", "insights"],
                language: "en"
            )
        )
        
        let response = try await networkService.startVideoAnalysis(request: request)
        
        let initialMetadata = AnalysisMetadata(
            totalWords: "0",
            totalTopics: "0",
            totalQuestions: "0",
            totalInsights: "0",
            dominantLanguage: "en",
            detectedSubjects: [],
            difficultyDistribution: DifficultyDistribution(easyTopics: 0, mediumTopics: 0, hardTopics: 0)
        )
        
        let initialAnalysis = VideoAnalysis(
            id: response.analysisId,
            userId: String(userID),
            videoUrl: videoURL,
            videoTitle: videoTitle,
            status: response.status,
            aiProvider: aiProvider,
            totalChunks: response.estimatedChunks,
            completedChunks: 0,
            totalDurationMinutes: response.estimatedDurationMinutes,
            metadata: initialMetadata,
            createdAt: Date(),
            updatedAt: Date(),
            completedAt: nil,
            chunks: nil
        )
        
        saveAnalysisLocally(initialAnalysis)
        return response
    }
    
    func getAnalsisStatus(analysisID: String) async throws -> AnalysisStatusResponse {
        let status = try await networkService.getAnalysisStatus(analysisID: analysisID)
        
        var localAnalyses = getLocalAnalysis()
        
        if let index = localAnalyses.firstIndex(where: { $0.id == analysisID }) {
            let local = localAnalyses[index]
            
            let updatedAnalysis = VideoAnalysis(
                id: local.id,
                userId: local.userId,
                videoUrl: local.videoUrl,
                videoTitle: local.videoTitle,
                status: status.status,
                aiProvider: local.aiProvider,
                totalChunks: status.totalChunks,
                completedChunks: status.completedChunks,
                totalDurationMinutes: local.totalDurationMinutes,
                metadata: updateMetadata(existing: local.metadata, with: status),
                createdAt: local.createdAt,
                updatedAt: Date(),
                completedAt: status.status.lowercased() == "completed" ? Date() : local.completedAt,
                chunks: local.chunks
            )
            
            localAnalyses[index] = updatedAnalysis
            
            if let encoded = try? encoder.encode(localAnalyses) {
                UserDefaults.standard.set(encoded, forKey: localStorageKey)
            }
        }
        
        return status
    }
    
    func getCompleteAnalysis(analysisID: String) async throws -> VideoAnalysis {
        let analysis = try await networkService.getCompleteAnalysis(analysisID: analysisID)
        saveAnalysisLocally(analysis)
        return analysis
    }
    
    func getAllAnalysis(userId: String) async throws -> GetAllAnalysisResponse {
        return try await networkService.getAllAnalysis(userID: userId)
    }
    
    func streamAnalysisResults(analysisID: String) async -> AsyncThrowingStream<StreamMessage, any Error> {
        return await networkService.streamAnalysisResults(analysisID: analysisID)
    }
    
    // MARK: - Local storage
    func saveAnalysisLocally(_ analysis: VideoAnalysis) {
        var savedAnalysis = getLocalAnalysis()
        
        if let index = savedAnalysis.firstIndex(where: { $0.id == analysis.id }) {
            savedAnalysis[index] = analysis
        } else {
            savedAnalysis.append(analysis)
        }
        
        if savedAnalysis.count > 30 {
            savedAnalysis = Array(savedAnalysis.suffix(30))
        }
        
        if let encoded = try? encoder.encode(savedAnalysis) {
            UserDefaults.standard.set(encoded, forKey: localStorageKey)
        }
    }
    
    func getLocalAnalysis() -> [VideoAnalysis] {
        guard let data = UserDefaults.standard.data(forKey: localStorageKey) else { return [] }
        
        do {
            let analysis = try decoder.decode([VideoAnalysis].self, from: data)
            return analysis.sorted { $0.createdAt > $1.createdAt }
        } catch {
            return []
        }
    }
    
    func updateLocalAnalysis(_ analysis: VideoAnalysis) {
        saveAnalysisLocally(analysis)
    }
    
    func deleteLocalAnalysis(id: String) {
        var savedAnalysis = getLocalAnalysis()
        savedAnalysis.removeAll { $0.id == id }
        
        if let encoded = try? encoder.encode(savedAnalysis) {
            UserDefaults.standard.set(encoded, forKey: localStorageKey)
        }
    }
    
    func searchLocalAnalysis(query: String) -> [VideoAnalysis] {
        let analyses = getLocalAnalysis()
        
        if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return analyses
        }
        
        let lowercaseQuery = query.lowercased()
        return analyses.filter { analysis in
            analysis.videoTitle.lowercased().contains(lowercaseQuery) ||
            analysis.videoUrl.lowercased().contains(lowercaseQuery) ||
            (analysis.chunks?.contains { chunk in
                (chunk.transcript?.lowercased().contains(lowercaseQuery) == true) ||
                (chunk.summary?.lowercased().contains(lowercaseQuery) == true)
            } == true)
        }
    }
    
    // MARK: - Metadata updater
    private func updateMetadata(existing: AnalysisMetadata, with status: AnalysisStatusResponse) -> AnalysisMetadata {
        var subjects = existing.detectedSubjects
        subjects.removeAll { $0.hasPrefix("progress:") || $0.hasPrefix("stage:") || $0.hasPrefix("est_completion:") }
        subjects.append("progress:\(status.progressPercentage)")
        subjects.append("stage:\(status.currentStage)")
        subjects.append("est_completion:\(status.estimatedCompletion)")
        
        return AnalysisMetadata(
            totalWords: existing.totalWords,
            totalTopics: existing.totalTopics,
            totalQuestions: existing.totalQuestions,
            totalInsights: existing.totalInsights,
            dominantLanguage: existing.dominantLanguage,
            detectedSubjects: subjects,
            difficultyDistribution: existing.difficultyDistribution
        )
    }
}
