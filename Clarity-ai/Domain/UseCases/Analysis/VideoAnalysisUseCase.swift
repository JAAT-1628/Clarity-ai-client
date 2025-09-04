//
//  VideoAnalysisUseCase.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 16/09/25.
//

import Foundation

protocol VideoAnalysisUseCaseProtocol {
    func startVideoAnalysis(userID: Int64, videoURL: String, videoTitle: String, aiProvider: AIProvider) async throws -> StartVideoAnalysisResponse
    func getAnalysisStatus(analysisID: String) async throws -> AnalysisStatusResponse
    func getCompleteAnalysis(analysisID: String) async throws -> VideoAnalysis
    func getAllAnalysis(userID: String) async throws -> GetAllAnalysisResponse
    func getAnalysisChunk(analysisID: String, chunkID: String) async throws -> VideoChunk
    func streamAnalysisResults(analysisID: String) async -> AsyncThrowingStream<StreamMessage, Error>
    
    func getAllLocalAnalysis() -> [VideoAnalysis]
    func searchLocalAnalysis(query: String) -> [VideoAnalysis]
    func saveAnalysisLocally(_ analysis: VideoAnalysis)
    func deleteLocalAnalysis(id: String)
    func clearAllLocalAnalysis()
    
    func validateVideoURL(_ url: String) -> Bool
    func getSupportedAIProviders() -> [AIProvider]
    func getAnalysisLimits() -> AnalysisLimits
    func checkAnalysisPermissions(userID: Int64, aiProvider: AIProvider) throws
}

final class VideoAnalysisUseCase: VideoAnalysisUseCaseProtocol {
    private let repository: VideoAnalysisRepositoryProtocol
    private let authRepository: AuthRepositoryProtocol
    
    private let urlValidator = URLValidator()
    private let supportedDomains = [
        "youtube.com", "www.youtube.com", "youtu.be",
        "vimeo.com", "www.vimeo.com",
        "drive.google.com"
    ]
    
    init(repository: VideoAnalysisRepositoryProtocol = VideoAnalysisRepository(), authRepository: AuthRepositoryProtocol = AuthRepository()) {
        self.repository = repository
        self.authRepository = authRepository
    }
    
    func startVideoAnalysis(userID: Int64, videoURL: String, videoTitle: String, aiProvider: AIProvider) async throws -> StartVideoAnalysisResponse {
           try validateStartAnalysisInputs(userID: userID, videoURL: videoURL, videoTitle: videoTitle, aiProvider: aiProvider)
           
           let existingAnalysis = getAllLocalAnalysis()
           if existingAnalysis.contains(where: { $0.videoUrl == videoURL && $0.analysisStatus.isActive }) {
               throw VideoAnalysisUseCaseError.duplicateAnalysis
           }
           
           try validateAnalysisLimits(userID: userID)
           
           do {
               let response = try await repository.startVideoAnalysis(userID: userID, videoURL: videoURL, videoTitle: videoTitle, aiProvider: aiProvider.rawValue)
               return response
           } catch {
               throw mapRepositoryError(error)
           }
       }
    
    func getAnalysisStatus(analysisID: String) async throws -> AnalysisStatusResponse {
        guard !analysisID.isEmpty else { throw VideoAnalysisUseCaseError.analysisNotFound }
        
        do {
            let status = try await repository.getAnalsisStatus(analysisID: analysisID)
            return status
        } catch {
            throw mapRepositoryError(error)
        }
    }
    
    func getCompleteAnalysis(analysisID: String) async throws -> VideoAnalysis {
        guard !analysisID.isEmpty else { throw VideoAnalysisUseCaseError.analysisNotFound }
        
        do {
            let analysis = try await repository.getCompleteAnalysis(analysisID: analysisID)
            return analysis
        } catch {
            throw mapRepositoryError(error)
        }
    }
    
    func getAnalysisChunk(analysisID: String, chunkID: String) async throws -> VideoChunk {
         guard !analysisID.isEmpty, !chunkID.isEmpty else { throw VideoAnalysisUseCaseError.analysisNotFound }
         
         if let localAnalysis = getAllLocalAnalysis().first(where: { $0.id == analysisID }),
            let chunks = localAnalysis.chunks,
            let chunk = chunks.first(where: { $0.chunkId == chunkID }) {
             return chunk
         }
         
         do {
             let endpoint = VideoAnalysisEndpoint.getAnalysisChunk(analysisID: analysisID, chunkID: chunkID)
             let resource = endpoint.resource(for: VideoChunk.self)
             let chunk = try await HTTPClient.shared.load(resource)
             return chunk
         } catch {
             throw mapRepositoryError(error)
         }
     }
    
    func getAllAnalysis(userID: String) async throws -> GetAllAnalysisResponse {
        do {
            let analysis = try await repository.getAllAnalysis(userId: userID)
            return analysis
        } catch {
            throw mapRepositoryError(error)
        }
    }
    
    func streamAnalysisResults(analysisID: String) async -> AsyncThrowingStream<StreamMessage, Error> {
        guard !analysisID.isEmpty else {
            return AsyncThrowingStream { continuation in
                continuation.finish(throwing: VideoAnalysisUseCaseError.analysisNotFound)
            }
        }
        
        let localAnalyses = getAllLocalAnalysis()
        guard localAnalyses.contains(where: { $0.id == analysisID }) else {
            return AsyncThrowingStream { continuation in
                continuation.finish(throwing: VideoAnalysisUseCaseError.analysisNotFound)
            }
        }
        
        return await repository.streamAnalysisResults(analysisID: analysisID)
    }
    
    // local storage operations
    func getAllLocalAnalysis() -> [VideoAnalysis] {
        let analyses = repository.getLocalAnalysis()
        return analyses.sorted { $0.createdAt > $1.createdAt }
    }
    
    func searchLocalAnalysis(query: String) -> [VideoAnalysis] {
        let results = repository.searchLocalAnalysis(query: query)
        return results
    }
    
    func saveAnalysisLocally(_ analysis: VideoAnalysis) {
        repository.saveAnalysisLocally(analysis)
    }
    
    func deleteLocalAnalysis(id: String) {
        repository.deleteLocalAnalysis(id: id)
    }
    
    func clearAllLocalAnalysis() {
        let analyses = getAllLocalAnalysis()
        for analysis in analyses {
            repository.deleteLocalAnalysis(id: analysis.id)
        }
    }
    
    // utility functions
    func validateVideoURL(_ url: String) -> Bool {
        return urlValidator.isValidVideoURL(url, supportedDomains: supportedDomains)
    }
    
    func getSupportedAIProviders() -> [AIProvider] {
        return AIProvider.allCases
    }
    
    func getAnalysisLimits() -> AnalysisLimits {
           let userPlan = getUserPlan()
           
           switch userPlan {
           case .free:
               return AnalysisLimits(
                   dailyLimit: 10,
                   maxVideoLengthMinutes: 60,
                   maxConcurrentAnalyses: 2,
                   supportedAIProviders: [.free],
                   planName: "Free Plan"
               )
           case .premium:
               return AnalysisLimits(
                   dailyLimit: 30,
                   maxVideoLengthMinutes: 240,
                   maxConcurrentAnalyses: 5,
                   supportedAIProviders: [.free, .gemini, .openai],
                   planName: "Premium Plan"
               )
           case .pro:
               return AnalysisLimits(
                   dailyLimit: 60,
                   maxVideoLengthMinutes: 720,
                   maxConcurrentAnalyses: 10,
                   supportedAIProviders: AIProvider.allCases,
                   planName: "Pro Plan"
               )
           }
       }
    
    private func getUserPlan() -> UserPlan {
          if let planString = UserDefaults.standard.string(forKey: "user_plan") {
              return UserPlan(rawValue: planString) ?? .free
          }
          return .free
      }
    
    func checkAnalysisPermissions(userID: Int64, aiProvider: AIProvider) throws {
        guard userID > 0 else {
            throw VideoAnalysisUseCaseError.invalidUserID
        }
        
        let supportedProviders = getSupportedAIProviders()
        guard supportedProviders.contains(aiProvider) else {
            throw VideoAnalysisUseCaseError.aiProviderNotSupported
        }
        
        let todayAnalyses = getAllLocalAnalysis().filter { analysis in
            Calendar.current.isDateInToday(analysis.createdAt)
        }
        
        let limits = getAnalysisLimits()
        if todayAnalyses.count >= limits.dailyLimit {
            throw VideoAnalysisUseCaseError.analysisLimitExceeded
        }
        
        let activeAnalyses = getAllLocalAnalysis().filter { $0.analysisStatus.isActive }
        if activeAnalyses.count >= limits.maxConcurrentAnalyses {
            throw VideoAnalysisUseCaseError.analysisLimitExceeded
        }
    }
    
    // Private Validation Methods
    private func validateStartAnalysisInputs(userID: Int64, videoURL: String, videoTitle: String, aiProvider: AIProvider) throws {
        guard userID > 0 else {
            throw VideoAnalysisUseCaseError.invalidUserID
        }
        
        let trimmedURL = videoURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedURL.isEmpty else {
            throw VideoAnalysisUseCaseError.emptyVideoURL
        }
        
        guard validateVideoURL(trimmedURL) else {
            throw VideoAnalysisUseCaseError.invalidVideoURL
        }
        
        let trimmedTitle = videoTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else {
            throw VideoAnalysisUseCaseError.emptyVideoTitle
        }
        
        try checkAnalysisPermissions(userID: userID, aiProvider: aiProvider)
    }
    
    private func validateAnalysisLimits(userID: Int64) throws {
        let limits = getAnalysisLimits()
        let todayAnalyses = getAllLocalAnalysis().filter { analysis in
            Calendar.current.isDateInToday(analysis.createdAt) 
        }
        
        if todayAnalyses.count >= limits.dailyLimit {
            throw VideoAnalysisUseCaseError.analysisLimitExceeded
        }
    }
    
    private func mapRepositoryError(_ error: Error) -> Error {
        if let networkError = error as? NetworkError {
            switch networkError {
            case .analysisNotFound, .invalidAnalysisID:
                return VideoAnalysisUseCaseError.analysisNotFound
            case .aiProviderNotAvailable:
                return VideoAnalysisUseCaseError.aiProviderNotSupported
            case .invalidVideoURL:
                return VideoAnalysisUseCaseError.invalidVideoURL
            case .planLimitExceeded:
                return VideoAnalysisUseCaseError.analysisLimitExceeded
            case .streamingConnectionFailed:
                return VideoAnalysisUseCaseError.streamingNotAvailable
            default:
                return networkError
            }
        }
        return error
    }
    
    private func getTotalWords(from analysis: VideoAnalysis) -> Int {
        guard let chunks = analysis.chunks else { return 0 }
        return chunks.compactMap { $0.transcript }.joined().components(separatedBy: .whitespacesAndNewlines).count
    }
}

// MARK: - Use Case Errors
enum VideoAnalysisUseCaseError: Error, LocalizedError {
    case invalidUserID
    case emptyVideoURL
    case emptyVideoTitle
    case invalidVideoURL
    case userNotAuthenticated
    case aiProviderNotSupported
    case analysisLimitExceeded
    case duplicateAnalysis
    case analysisNotFound
    case streamingNotAvailable
    
    var errorDescription: String? {
        switch self {
        case .invalidUserID:
            return "Invalid user ID provided"
        case .emptyVideoURL:
            return "Video URL cannot be empty"
        case .emptyVideoTitle:
            return "Video title cannot be empty"
        case .invalidVideoURL:
            return "Please provide a valid video URL"
        case .userNotAuthenticated:
            return "User authentication required"
        case .aiProviderNotSupported:
            return "Selected AI provider is not supported"
        case .analysisLimitExceeded:
            return "You have reached your analysis limit"
        case .duplicateAnalysis:
            return "This video is already being analyzed"
        case .analysisNotFound:
            return "Analysis not found"
        case .streamingNotAvailable:
            return "Live streaming is not available for this analysis"
        }
    }
}
