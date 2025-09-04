//
//  Streaming.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 14/09/25.
//

import Foundation

enum StreamEventType: String, Codable {
    case chunkStarted = "chunk_started"
    case audioExtracted = "audio_extracted"
    case transcriptReady = "transcript_ready"
    case summaryGenerated = "summary_generated"
    case topicsGenerated = "topics_generated"
    case questionsGenerated = "questions_generated"
    case insightsGenerated = "insights_generated"
    case chunkCompleted = "chunk_completed"
    case chunkFailed = "chunk_failed"
    case analysisStarted = "analysis_started"
    case analysisCompleted = "analysis_completed"
    case analysisFailed = "analysis_failed"
    case analysisProgress = "analysis_progress"
}

enum StreamingConnectionStatus: String, CaseIterable {
    case disconnected, connecting, connected, reconnecting, error
}

struct WebSocketMessage: Codable {
    let analysisId: String?
    let chunkId: String?
    let chunkNumber: Int?
    let eventType: String?
    let progress: StreamProgress?
    let sequence: Int?
    let timestamp: String?
    let type: String?
    let data: StreamData?
    let connectionId: String?
    let message: String?
}

struct StreamMessage: Codable, Identifiable {
    let id: String
    let eventType: String
    let timestamp: Date
    let analysisId: String
    let chunkId: String?
    let chunkNumber: Int
    let data: StreamData?
    let progress: StreamProgress?
    let error: String?
    let sequence: Int?
    let type: String

    var eventTypeEnum: StreamEventType {
        StreamEventType(rawValue: eventType) ?? .analysisProgress
    }

    init(from ws: WebSocketMessage) {
        self.id = UUID().uuidString
        self.eventType = StreamMessage.resolveEventType(eventType: ws.eventType, kind: ws.type, message: ws.message)
        if let ts = ws.timestamp {
            self.timestamp = ISO8601DateFormatter.fractionalSeconds.date(from: ts)
            ?? ISO8601DateFormatter().date(from: ts) ?? Date()
        } else {
            self.timestamp = Date()
        }
        self.analysisId = ws.analysisId ?? ""
        self.chunkId = ws.chunkId
        self.chunkNumber = ws.chunkNumber ?? 0
        self.data = ws.data
        self.progress = ws.progress
        self.error = nil
        self.sequence = ws.sequence
        self.type = ws.type ?? "system"
    }

    private static func resolveEventType(eventType: String?, kind: String?, message: String?) -> String {
        if let e = eventType, !e.isEmpty { return e }
        switch (kind ?? "").lowercased() {
        case "connected", "connection_ack", "subscribed", "subscription_ack", "connect", "ack":
            return "analysis_progress"
        default:
            if let msg = message?.lowercased(), msg.contains("subscribe") || msg.contains("connected") {
                return "analysis_progress"
            }
            return "analysis_progress"
        }
    }
}
struct StreamData: Codable {
    let chunkId: String?
    let chunkNumber: Int?
    let text: String?
    let wordCount: Int?
    let startTime: String?
    let endTime: String?
    let summary: String?
    let topics: [Topic]?
    let questions: [Question]?
    let insights: [KeyInsight]?
}

struct StreamProgress: Codable {
    let overallProgress: Int
    let totalChunks: Int
    let completedChunks: Int
    let chunkProgress: Int?
    let currentStage: String
    let estimatedTimeLeft: String?
}

enum StreamingError: Error, LocalizedError {
    case connectionFailed
    case analysisNotFound
    case analysisFailed
    case invalidMessage
    case timeout
    case unknown(String)
    
    var errorDescription: String? {
        switch self {
        case .connectionFailed:
            return "Failed to connect to streaming service"
        case .analysisNotFound:
            return "Analysis not found"
        case .analysisFailed:
            return "Analysis failed to complete"
        case .invalidMessage:
            return "Invalid streaming message received"
        case .timeout:
            return "Streaming connection timed out"
        case .unknown(let message):
            return "Unknown error: \(message)"
        }
    }
}

struct StreamingExportData: Codable {
    let analysisId: String
    let transcript: String
    let summary: String
    let topics: [Topic]
    let questions: [Question]
    let insights: [KeyInsight]
    let messageHistory: [StreamMessage]
    let statistics: StreamingStatistics
    let exportedAt: Date
}

struct StreamingStatistics: Codable {
    let totalMessages: Int
    let messagesPerSecond: Double
    let streamingDuration: TimeInterval
    let reconnectAttempts: Int
    
    enum CodingKeys: String, CodingKey {
        case totalMessages = "total_messages"
        case messagesPerSecond = "messages_per_second"
        case streamingDuration = "streaming_duration"
        case reconnectAttempts = "reconnect_attempts"
    }
}

struct AnalysisMetadata: Codable {
    let totalWords: String
    let totalTopics: String
    let totalQuestions: String
    let totalInsights: String
    let dominantLanguage: String
    let detectedSubjects: [String]
    let difficultyDistribution: DifficultyDistribution
}

struct DifficultyDistribution: Codable {
    let easyTopics: Int
    let mediumTopics: Int
    let hardTopics: Int
}

struct ErrorData: Codable {
    let code: String
    let message: String
    let stage: String
}


extension ISO8601DateFormatter {
    static let fractionalSeconds: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
}
