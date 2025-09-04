//
//  Chat.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 11/10/25.
//

import Foundation

enum MessageRole: String, Codable {
    case user = "USER"
    case assistant = "ASSISTANT"
    case system = "SYSTEM"
}

enum SessionStatus: String, Codable {
    case active = "ACTIVE"
    case archived = "ARCHIVED"
    case deleted = "DELETED"
}

enum AttachmentType: String, Codable {
    case image = "IMAGE"
    case document = "DOCUMENT"
    case video = "VIDEO"
    case audio = "AUDIO"
}

// MARK: Models
struct ChatSession: Identifiable, Codable {
    let id: String
    let userId: String
    let title: String
    let aiProvider: AIProvider
    let status: SessionStatus
    let messageCount: Int
    let totalTokenUsage: TokenUsage?
    let createdAt: Date
    let updatedAt: Date
    let lastMessageAt: Date?
    let metadata: [String: String]?
    
    var formattedCreatedDate: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: createdAt, relativeTo: Date())
    }
    
    var isActive: Bool {
        status == .active
    }
}

struct ChatMessage: Identifiable, Codable, Equatable {
    let id: String
    let sessionId: String
    let content: String
    let role: MessageRole
    let timestamp: Date
    let attachments: [Attachment]?
    let tokenUsage: TokenUsage?
    let metadata: [String: String]?
    
    var isFromUser: Bool {
        role == .user
    }
    
    var formattedTime: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: timestamp)
    }
    
    static func == (lhs: ChatMessage, rhs: ChatMessage) -> Bool {
        lhs.id == rhs.id
    }
}

struct Attachment: Codable, Identifiable {
    let id: String
    let filename: String
    let type: AttachmentType
    let url: String
    let size: Int64
    let mimeType: String
    let metadata: [String: String]?
    
    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }
}

struct TokenUsage: Codable {
    let inputTokens: Int
    let outputTokens: Int
    let totalTokens: Int
    let costUsd: Double
    
    var formattedCost: String {
        String(format: "$%.6f", costUsd)
    }
}

// MARK: - Request Models
struct CreateChatSessionRequest: Codable {
    let userId: Int
    let title: String
    let aiProvider: AIProvider
    let metadata: [String: String]?
}

struct SendMessageRequest: Codable {
    let sessionId: String
    let userId: Int
    let content: String
    let attachments: [Attachment]?
    let metadata: [String: String]?
}

struct GetChatHistoryRequest: Codable {
    let sessionId: String
    let userId: Int
    let page: Int
    let pageSize: Int
}

struct GetUserSessionsRequest: Codable {
    let userId: Int
    let page: Int
    let pageSize: Int
    let status: SessionStatus?
}

struct DeleteSessionRequest: Codable {
    let sessionId: String
    let userId: Int
}

// MARK: - Response Models
struct CreateChatSessionResponse: Codable {
    let sessionId: String
    let title: String
    let aiProvider: AIProvider
    let status: SessionStatus
    let createdAt: Date
    let streamUrl: String
}

struct SendMessageResponse: Codable {
    let messageId: String
    let sessionId: String
    let content: String
    let role: MessageRole
    let timestamp: Date
    let attachments: [Attachment]?
    let tokenUsage: TokenUsage?
}

struct GetChatHistoryResponse: Codable {
    let messages: [ChatMessage]
    let totalMessages: Int
    let page: Int
    let pageSize: Int
    let hasNext: Bool
}

struct GetUserSessionsResponse: Codable {
    let sessions: [ChatSession]
    let totalSessions: Int
    let page: Int
    let pageSize: Int
    let hasNext: Bool
}

struct DeleteSessionResponse: Codable {
    let success: Bool
    let message: String
}

// MARK: - WebSocket Models
struct WebSocketChatMessage: Codable {
    let userId: Int
    let content: String
}

struct WebSocketChatResponse: Codable {
    let messageId: String?
    let sessionId: String?
    let delta: String?
    let isComplete: Bool
    let timestamp: String?
    let tokenUsage: TokenUsage?
    let error: String?
}

// MARK: - Error Models
struct ChatError: Codable, Error, LocalizedError {
    let error: String
    let code: String?
    let details: [String: String]?
    
    var errorDescription: String? {
        error
    }
}

// MARK: - Helper Extensions
extension ChatSession {
    static var preview: ChatSession {
        ChatSession(
            id: UUID().uuidString,
            userId: "1",
            title: "Project Discussion",
            aiProvider: .openai,
            status: .active,
            messageCount: 15,
            totalTokenUsage: TokenUsage(
                inputTokens: 500,
                outputTokens: 1200,
                totalTokens: 1700,
                costUsd: 0.0034
            ),
            createdAt: Date().addingTimeInterval(-86400),
            updatedAt: Date(),
            lastMessageAt: Date(),
            metadata: nil
        )
    }
}

extension ChatMessage {
    static var userPreview: ChatMessage {
        ChatMessage(
            id: UUID().uuidString,
            sessionId: UUID().uuidString,
            content: "Explain microservices architecture",
            role: .user,
            timestamp: Date(),
            attachments: nil,
            tokenUsage: nil,
            metadata: nil
        )
    }
    
    static var assistantPreview: ChatMessage {
        ChatMessage(
            id: UUID().uuidString,
            sessionId: UUID().uuidString,
            content: "Microservices architecture is a design pattern where an application is built as a collection of small, independent services that communicate through well-defined APIs.",
            role: .assistant,
            timestamp: Date(),
            attachments: nil,
            tokenUsage: TokenUsage(
                inputTokens: 10,
                outputTokens: 50,
                totalTokens: 60,
                costUsd: 0.00012
            ),
            metadata: nil
        )
    }
}
