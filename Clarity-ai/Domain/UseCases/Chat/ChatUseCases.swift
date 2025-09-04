//
//  ChatUseCases.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 11/10/25.
//

import Foundation

protocol ChatUseCaseProtocol {
    func createSession(title: String, aiProvider: AIProvider) async throws -> CreateChatSessionResponse
    func getUserSessions(page: Int, pageSize: Int, status: SessionStatus?) async throws -> GetUserSessionsResponse
    func getSession(sessionId: String) async throws -> ChatSession
    func deleteSession(sessionId: String) async throws -> DeleteSessionResponse
    func getChatHistory(sessionId: String, page: Int, pageSize: Int) async throws -> GetChatHistoryResponse
    func sendMessage(sessionId: String, content: String) async throws -> SendMessageResponse
    func streamChat(sessionId: String, userMessage: String) -> AsyncThrowingStream<WebSocketChatResponse, Error>
    func validateChatMessage(_ message: String) -> Bool
    func getSupportedAIProviders() -> [AIProvider]
    func getChatLimits() -> ChatLimits
    func checkChatPermissions(aiProvider: AIProvider) throws
}

final class ChatUseCase: ChatUseCaseProtocol {
    
    private let repository: ChatRepositoryProtocol
    
    init(repository: ChatRepositoryProtocol = ChatRepository()) {
        self.repository = repository
    }
    
    func createSession(title: String, aiProvider: AIProvider) async throws -> CreateChatSessionResponse {
        try validateCreateSessionInputs(title: title, aiProvider: aiProvider)
        
        do {
            let response = try await repository.createSession(title: title, aiProvider: aiProvider)
            return response
        } catch {
            throw mapRepositoryError(error)
        }
    }
    
    func getUserSessions(page: Int = 1, pageSize: Int = 20, status: SessionStatus? = nil) async throws -> GetUserSessionsResponse {
        guard page > 0, pageSize > 0 else {
            throw ChatUseCaseError.invalidPaginationParameters
        }
        
        do {
            let sessions = try await repository.getUserSessions(page: page, pageSize: pageSize, status: status)
            return sessions
        } catch {
            throw mapRepositoryError(error)
        }
    }
    
    func getSession(sessionId: String) async throws -> ChatSession {
        guard !sessionId.isEmpty else {
            throw ChatUseCaseError.sessionNotFound
        }
        
        do {
            let session = try await repository.getSession(sessionId: sessionId)
            return session
        } catch {
            throw mapRepositoryError(error)
        }
    }
    
    func deleteSession(sessionId: String) async throws -> DeleteSessionResponse {
        guard !sessionId.isEmpty else {
            throw ChatUseCaseError.sessionNotFound
        }
        
        do {
            let response = try await repository.deleteSession(sessionId: sessionId)
            return response
        } catch {
            throw mapRepositoryError(error)
        }
    }

    func getChatHistory(sessionId: String, page: Int = 1, pageSize: Int = 50) async throws -> GetChatHistoryResponse {
        guard !sessionId.isEmpty else {
            throw ChatUseCaseError.sessionNotFound
        }
        
        guard page > 0, pageSize > 0 else {
            throw ChatUseCaseError.invalidPaginationParameters
        }
        
        do {
            let history = try await repository.getChatHistory(sessionId: sessionId, page: page, pageSize: pageSize)
            return history
        } catch {
            throw mapRepositoryError(error)
        }
    }
    
    func sendMessage(sessionId: String, content: String) async throws -> SendMessageResponse {
        guard !sessionId.isEmpty else {
            throw ChatUseCaseError.sessionNotFound
        }
        
        try validateMessageContent(content)
        
        do {
            let response = try await repository.sendMessage(sessionId: sessionId, content: content)
            return response
        } catch {
            throw mapRepositoryError(error)
        }
    }
    
    func streamChat(sessionId: String, userMessage: String) -> AsyncThrowingStream<WebSocketChatResponse, Error> {
        guard !sessionId.isEmpty else {
            return AsyncThrowingStream { continuation in
                continuation.finish(throwing: ChatUseCaseError.sessionNotFound)
            }
        }
        
        guard validateChatMessage(userMessage) else {
            return AsyncThrowingStream { continuation in
                continuation.finish(throwing: ChatUseCaseError.emptyMessage)
            }
        }
        
        return repository.streamChat(sessionId: sessionId, userMessage: userMessage)
    }
    
    func validateChatMessage(_ message: String) -> Bool {
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard !trimmed.isEmpty else { return false }
        guard trimmed.count <= 10000 else { return false }
        
        return true
    }
    
    func getSupportedAIProviders() -> [AIProvider] {
        return AIProvider.allCases
    }
    
    func getChatLimits() -> ChatLimits {
        let userPlan = getUserPlan()
        
        switch userPlan {
        case .free:
            return ChatLimits(
                dailyMessageLimit: 50,
                maxMessageLength: 500,
                maxActiveSessions: 3,
                supportedAIProviders: [.free],
                planName: "Free Plan"
            )
            
        case .premium:
            return ChatLimits(
                dailyMessageLimit: 200,
                maxMessageLength: 2000,
                maxActiveSessions: 10,
                supportedAIProviders: [.free, .gemini, .openai],
                planName: "Premium Plan"
            )
            
        case .pro:
            return ChatLimits(
                dailyMessageLimit: 1000,
                maxMessageLength: 10000,
                maxActiveSessions: 50,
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
    
    func checkChatPermissions(aiProvider: AIProvider) throws {
        let supportedProviders = getSupportedAIProviders()
        
        guard supportedProviders.contains(aiProvider) else {
            throw ChatUseCaseError.aiProviderNotSupported
        }
        
        let limits = getChatLimits()
        
        guard limits.supportedAIProviders.contains(aiProvider) else {
            throw ChatUseCaseError.aiProviderNotSupported
        }
    }
     
    private func validateCreateSessionInputs(title: String, aiProvider: AIProvider) throws {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard !trimmedTitle.isEmpty else {
            throw ChatUseCaseError.emptySessionTitle
        }
        
        guard trimmedTitle.count <= 100 else {
            throw ChatUseCaseError.sessionTitleTooLong
        }
        
        try checkChatPermissions(aiProvider: aiProvider)
    }
    
    private func validateMessageContent(_ content: String) throws {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard !trimmed.isEmpty else {
            throw ChatUseCaseError.emptyMessage
        }
        
        let limits = getChatLimits()
        guard trimmed.count <= limits.maxMessageLength else {
            throw ChatUseCaseError.messageTooLong
        }
    }
    
    private func mapRepositoryError(_ error: Error) -> Error {
        if let networkError = error as? NetworkError {
            switch networkError {
            case .notFound:
                return ChatUseCaseError.sessionNotFound
            case .unauthorized:
                return ChatUseCaseError.userNotAuthenticated
            case .badRequest:
                return ChatUseCaseError.invalidRequest
            case .streamingConnectionFailed:
                return ChatUseCaseError.streamingNotAvailable
            default:
                return networkError
            }
        }
        return error
    }
}


enum ChatUseCaseError: Error, LocalizedError {
    case emptySessionTitle
    case sessionTitleTooLong
    case emptyMessage
    case messageTooLong
    case sessionNotFound
    case userNotAuthenticated
    case aiProviderNotSupported
    case chatLimitExceeded
    case streamingNotAvailable
    case invalidPaginationParameters
    case invalidRequest
    
    var errorDescription: String? {
        switch self {
        case .emptySessionTitle:
            return "Session title cannot be empty"
        case .sessionTitleTooLong:
            return "Session title is too long (max 100 characters)"
        case .emptyMessage:
            return "Message cannot be empty"
        case .messageTooLong:
            return "Message is too long. Please shorten your message."
        case .sessionNotFound:
            return "Chat session not found"
        case .userNotAuthenticated:
            return "User authentication required"
        case .aiProviderNotSupported:
            return "Selected AI provider is not supported in your plan"
        case .chatLimitExceeded:
            return "You have reached your daily message limit"
        case .streamingNotAvailable:
            return "Live streaming is not available"
        case .invalidPaginationParameters:
            return "Invalid pagination parameters"
        case .invalidRequest:
            return "Invalid request. Please try again."
        }
    }
}

struct ChatLimits {
    let dailyMessageLimit: Int
    let maxMessageLength: Int
    let maxActiveSessions: Int
    let supportedAIProviders: [AIProvider]
    let planName: String
}
