//
// ChatRepo.swift
// Clarity-ai
//
// Created by Riptik Jhajhria on 11/10/25.
//

import Foundation

protocol ChatRepositoryProtocol {
    func createSession(title: String, aiProvider: AIProvider) async throws -> CreateChatSessionResponse
    func getUserSessions(page: Int, pageSize: Int, status: SessionStatus?) async throws -> GetUserSessionsResponse
    func getSession(sessionId: String) async throws -> ChatSession
    func deleteSession(sessionId: String) async throws -> DeleteSessionResponse
    func getChatHistory(sessionId: String, page: Int, pageSize: Int) async throws -> GetChatHistoryResponse
    func sendMessage(sessionId: String, content: String) async throws -> SendMessageResponse
    func streamChat(sessionId: String, userMessage: String) -> AsyncThrowingStream<WebSocketChatResponse, Error>
}

final class ChatRepository: ChatRepositoryProtocol {
    private let httpClient: HTTPClient
    private var activeWebSocketTask: URLSessionWebSocketTask?
    
    init(httpClient: HTTPClient = .shared) {
        self.httpClient = httpClient
    }
    
    private func getUserId() throws -> Int {
        if let userId = UserDefaults.standard.object(forKey: "user_id") as? Int {
            return userId
        }
        
        if let userIdString = UserDefaults.standard.string(forKey: "user_id"),
           let userId = Int(userIdString) {
            return userId
        }
        
        if let userId = UserDefaults.standard.object(forKey: "user_id") as? Int64 {
            return Int(userId)
        }
        
        if let userData = UserDefaults.standard.data(forKey: "user"),
           let user = try? JSONDecoder().decode(User.self, from: userData) {
            UserDefaults.standard.set(Int(user.id), forKey: "user_id")
            return Int(user.id) ?? 0
        }
        
        throw NetworkError.unauthorized
    }
    
    func createSession(title: String, aiProvider: AIProvider) async throws -> CreateChatSessionResponse {
        let userId = try getUserId()
        
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw NetworkError.badRequest
        }
        
        let request = CreateChatSessionRequest(
            userId: userId,
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            aiProvider: aiProvider,
            metadata: nil
        )

        let endpoint = ChatEndpoint.createSession(request: request)
        let resource = endpoint.resource(for: CreateChatSessionResponse.self)
        return try await httpClient.load(resource)
    }
    
    func getUserSessions(page: Int = 1, pageSize: Int = 20, status: SessionStatus? = nil) async throws -> GetUserSessionsResponse {
        let userId = try getUserId()
        let request = GetUserSessionsRequest(
            userId: userId,
            page: page,
            pageSize: pageSize,
            status: status
        )
        
        let endpoint = ChatEndpoint.getUserSessions(request: request)
        let resource = endpoint.resource(for: GetUserSessionsResponse.self)
        return try await httpClient.load(resource)
    }
    
    func getSession(sessionId: String) async throws -> ChatSession {
        let userId = try getUserId()
        let endpoint = ChatEndpoint.getSession(sessionId: sessionId, userId: userId)
        let resource = endpoint.resource(for: ChatSession.self)
        return try await httpClient.load(resource)
    }
    
    func deleteSession(sessionId: String) async throws -> DeleteSessionResponse {
        let userId = try getUserId()
        let request = DeleteSessionRequest(sessionId: sessionId, userId: userId)
        let endpoint = ChatEndpoint.deleteSession(request: request)
        let resource = endpoint.resource(for: DeleteSessionResponse.self)
        return try await httpClient.load(resource)
    }
    
    func getChatHistory(sessionId: String, page: Int = 1, pageSize: Int = 50) async throws -> GetChatHistoryResponse {
        let userId = try getUserId()
        let request = GetChatHistoryRequest(
            sessionId: sessionId,
            userId: userId,
            page: page,
            pageSize: pageSize
        )
        
        let endpoint = ChatEndpoint.getChatHistory(request: request)
        let resource = endpoint.resource(for: GetChatHistoryResponse.self)
        return try await httpClient.load(resource)
    }
    
    func sendMessage(sessionId: String, content: String) async throws -> SendMessageResponse {
        let userId = try getUserId()
        
        guard !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw NetworkError.badRequest
        }
        
        let request = SendMessageRequest(
            sessionId: sessionId,
            userId: userId,
            content: content.trimmingCharacters(in: .whitespacesAndNewlines),
            attachments: nil,
            metadata: nil
        )
        
        let endpoint = ChatEndpoint.sendMessage(request: request)
        let resource = endpoint.resource(for: SendMessageResponse.self)
        return try await httpClient.load(resource)
    }
    
    func streamChat(sessionId: String, userMessage: String) -> AsyncThrowingStream<WebSocketChatResponse, Error> {
        return AsyncThrowingStream { continuation in
            Task {
                await self.connectAndStreamChat(
                    sessionId: sessionId,
                    userMessage: userMessage,
                    continuation: continuation
                )
            }
        }
    }
    
    private func connectAndStreamChat(sessionId: String, userMessage: String, continuation: AsyncThrowingStream<WebSocketChatResponse, Error>.Continuation) async {
        if let existingTask = activeWebSocketTask {
            print("🔌 Closing existing WebSocket connection...")
            existingTask.cancel(with: .goingAway, reason: nil)
            activeWebSocketTask = nil
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        
        let wsBaseURL = "ws://localhost:8081"
        guard let url = URL(string: "\(wsBaseURL)/stream/chat/\(sessionId)") else {
            continuation.finish(throwing: NetworkError.badRequest)
            return
        }
        
        var request = URLRequest(url: url)
        request.timeoutInterval = 30
        
        if let token = Keychain.shared.get("auth_token") {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        
        print("🔌 Connecting to Chat WebSocket: \(url.absoluteString)")
        let webSocketTask = URLSession.shared.webSocketTask(with: request)
        activeWebSocketTask = webSocketTask
        webSocketTask.resume()
        
        do {
            let userId = try getUserId()
            let chatMessage = WebSocketChatMessage(userId: userId, content: userMessage)
            let encoder = JSONEncoder()
            let messageData = try encoder.encode(chatMessage)
            
            if let messageString = String(data: messageData, encoding: .utf8) {
                print("📤 Sending message via WebSocket: \(messageString)")
                try await webSocketTask.send(.string(messageString))
                print("✅ Message sent via WebSocket successfully")
            }
        } catch {
            print("❌ Failed to send message via WebSocket: \(error)")
            continuation.finish(throwing: error)
            webSocketTask.cancel(with: .goingAway, reason: nil)
            activeWebSocketTask = nil
            return
        }
        
        await receiveStreamingMessages(
            webSocketTask: webSocketTask,
            continuation: continuation
        )
    }
    
    private func receiveStreamingMessages(
        webSocketTask: URLSessionWebSocketTask,
        continuation: AsyncThrowingStream<WebSocketChatResponse, Error>.Continuation
    ) async {
        do {
            while !Task.isCancelled {
                let message = try await webSocketTask.receive()
                
                switch message {
                case .string(let text):
                    if let data = text.data(using: .utf8) {
                        do {
                            let decoder = JSONDecoder()
                            decoder.keyDecodingStrategy = .convertFromSnakeCase
                            let response = try decoder.decode(WebSocketChatResponse.self, from: data)
                            
                            print("📥 Received chunk - delta length: \(response.delta?.count ?? 0), isComplete: \(response.isComplete)")
                            
                            continuation.yield(response)
                            
                            if response.isComplete {
                                print("✅ Streaming completed, closing connection")
                                continuation.finish()
                                webSocketTask.cancel(with: .normalClosure, reason: nil)
                                activeWebSocketTask = nil
                                return
                            }
                            
                            if let error = response.error {
                                print("❌ Server sent error: \(error)")
                                continuation.finish(throwing: NSError(domain: "ChatStream", code: -1, userInfo: [NSLocalizedDescriptionKey: error]))
                                webSocketTask.cancel(with: .goingAway, reason: nil)
                                activeWebSocketTask = nil
                                return
                            }
                        } catch {
                            print("❌ Failed to decode chat message: \(error)")
                        }
                    }
                    
                case .data(let data):
                    do {
                        let decoder = JSONDecoder()
                        decoder.keyDecodingStrategy = .convertFromSnakeCase
                        let response = try decoder.decode(WebSocketChatResponse.self, from: data)
                        
                        print("📥 Received binary chunk - delta length: \(response.delta?.count ?? 0)")
                        
                        continuation.yield(response)
                        
                        if response.isComplete {
                            print("✅ Streaming completed, closing connection")
                            continuation.finish()
                            webSocketTask.cancel(with: .normalClosure, reason: nil)
                            activeWebSocketTask = nil
                            return
                        }
                        
                        if let error = response.error {
                            print("❌ Server sent error: \(error)")
                            continuation.finish(throwing: NSError(domain: "ChatStream", code: -1, userInfo: [NSLocalizedDescriptionKey: error]))
                            webSocketTask.cancel(with: .goingAway, reason: nil)
                            activeWebSocketTask = nil
                            return
                        }
                    } catch {
                        print("❌ Failed to decode binary chat message: \(error)")
                    }
                    
                @unknown default:
                    break
                }
            }
        } catch {
            print("❌ WebSocket error: \(error)")
            continuation.finish(throwing: NetworkError.streamingConnectionFailed)
        }
        
        print("🔌 Cleaning up WebSocket connection")
        webSocketTask.cancel(with: .goingAway, reason: nil)
        activeWebSocketTask = nil
        continuation.finish()
    }
}
