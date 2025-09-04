//
// RequestModels.swift
// Clarity-ai
//
// Created by Riptik Jhajhria on 18/09/25.
//

import Foundation

struct StartVideoAnalysisRequest: Codable {
    let userId: Int64
    let videoUrl: String
    let videoTitle: String
    let aiProvider: String
    let options: ProcessingOptions?
}

struct StartVideoAnalysisResponse: Codable {
    let analysisId: String
    let status: String
    let message: String
    let estimatedChunks: Int
    let estimatedDurationMinutes: Int
    let streamUrl: String
    
    var analysisStatus: AnalysisStatus {
        return AnalysisStatus(rawValue: status) ?? .pending
    }
}

struct GetAllAnalysisResponse: Codable {
    let analysis: [VideoAnalysis]
}

struct AnalysisStatusResponse: Codable {
    let analysisId: String
    let status: String
    let totalChunks: Int
    let completedChunks: Int
    let failedChunks: Int
    let progressPercentage: Int
    let currentStage: String
    let estimatedCompletion: String
    let chunkProgress: [ChunkProgressInfo]
    
    var analysisStatus: AnalysisStatus {
        return AnalysisStatus(rawValue: status) ?? .pending
    }
}

struct GetCompleteAnalysisResponse: Codable {
    let analysis: VideoAnalysis
}

struct GetAnalysisChunkResponse: Codable {
    let chunk: VideoChunk
}

struct StreamAnalysisResultsRequest: Codable {
    let analysisID: String
}

struct APIResponse<T: Codable>: Codable {
    let success: Bool
    let message: String?
    let data: T?
    let error: String?
}
