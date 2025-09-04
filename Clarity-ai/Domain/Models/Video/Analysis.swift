//
// VideoAnalysisModels.swift
// Clarity-ai
//
// Created by Riptik Jhajhria on 18/09/25.
//

import Foundation

struct VideoAnalysis: Codable, Identifiable {
    let id: String
    let userId: String
    let videoUrl: String
    let videoTitle: String
    let status: String
    let aiProvider: String
    let totalChunks: Int
    let completedChunks: Int
    let totalDurationMinutes: Int
    let metadata: AnalysisMetadata
    let createdAt: Date
    let updatedAt: Date
    let completedAt: Date?
    let chunks: [VideoChunk]?
    
    var analysisStatus: AnalysisStatus {
        return AnalysisStatus(rawValue: status) ?? .pending
    }
    
    var aiProviderEnum: AIProvider {
        return AIProvider(rawValue: aiProvider) ?? .free
    }
    
    var progressPercentage: Double {
        guard totalChunks > 0 else { return 0.0 }
        return Double(completedChunks) / Double(totalChunks) * 100.0
    }
}

struct VideoChunk: Codable {
    let chunkId: String
    let chunkNumber: Int
    let startTime: String
    let endTime: String
    let transcript: String?
    let summary: String?
    let topics: [Topic]?
    let questions: [Question]?
    let keyInsights: [KeyInsight]?
}

struct Topic: Codable {
    let id: String
    let title: String
    let description: String
    let keyPoints: [String]
    let timestampStart: String
    let timestampEnd: String
    let whyImportant: String
    let relatedConcepts: [String]
    let difficulty: String
    
    //streaming
    let analysisId: String?
    let chunkId: String?
    let createdAt: String?
    
    var difficultyEnum: TopicDifficulty {
        return TopicDifficulty(rawValue: difficulty) ?? .beginner
    }
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
    
    static func == (lhs: Topic, rhs: Topic) -> Bool {
        return lhs.id == rhs.id
    }
}

struct Question: Codable {
    let id: String
    let topicId: String?
    let question: String
    let answer: String
    let difficulty: String
    let type: String
    let timestampReference: String?
    
    //streaming
    let analysisId: String?
    let chunkId: String?
    let createdAt: String?
    
    var difficultyEnum: QuestionDifficulty {
        return QuestionDifficulty(rawValue: difficulty) ?? .easy
    }
    
    var typeEnum: QuestionType {
        return QuestionType(rawValue: type) ?? .shortAnswer
    }
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
    
    static func == (lhs: Question, rhs: Question) -> Bool {
        return lhs.id == rhs.id
    }
}

struct ChunkProgressInfo: Codable {
    let chunkNumber: Int
    let status: String
    let stage: String
    let progressPercentage: Int
}

struct ProcessingOptions: Codable {
    let chunkDurationMinutes: Int
    let enableRealTimeStreaming: Bool
    let analysisTypes: [String]
    let language: String
}

struct KeyInsight: Codable {
    let id: String
    let insight: String
    let explanation: String
    let timestamp: String
    let type: String
    
    //streaming
    let analysisId: String?
    let chunkId: String?
    let createdAt: Date?
    
    var typeEnum: InsightType {
        return InsightType(rawValue: type) ?? .keyConcept
    }
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
    
    static func == (lhs: KeyInsight, rhs: KeyInsight) -> Bool {
        return lhs.id == rhs.id
    }
}

struct AnalysisLimits {
    let dailyLimit: Int
    let maxVideoLengthMinutes: Int
    let maxConcurrentAnalyses: Int
    let supportedAIProviders: [AIProvider]
    let planName: String
    
    init(dailyLimit: Int = 10, maxVideoLengthMinutes: Int = 60, maxConcurrentAnalyses: Int = 2, supportedAIProviders: [AIProvider] = [.free], planName: String = "Free Plan") {
        self.dailyLimit = dailyLimit
        self.maxVideoLengthMinutes = maxVideoLengthMinutes
        self.maxConcurrentAnalyses = maxConcurrentAnalyses
        self.supportedAIProviders = supportedAIProviders
        self.planName = planName
    }
}
