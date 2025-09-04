//
// VideoAnalysisService.swift
// Clarity-ai
//
// Created by Riptik Jhajhria on 16/09/25.
//

import Foundation
import Network

protocol VideoAnalysisServiceProtocol {
    func startVideoAnalysis(request: StartVideoAnalysisRequest) async throws -> StartVideoAnalysisResponse
    func getAnalysisStatus(analysisID: String) async throws -> AnalysisStatusResponse
    func getCompleteAnalysis(analysisID: String) async throws -> VideoAnalysis
    func getAnalysisChunk(analysisID: String, chunkID: String) async throws -> VideoChunk
    func getAllAnalysis(userID: String) async throws -> GetAllAnalysisResponse
    func streamAnalysisResults(analysisID: String) async -> AsyncThrowingStream<StreamMessage, Error>
}

final class VideoAnalysisService: VideoAnalysisServiceProtocol {
    private let httpClient: HTTPClient
    
    init(httpClient: HTTPClient = HTTPClient.shared) {
        self.httpClient = httpClient
    }
    
    func startVideoAnalysis(request: StartVideoAnalysisRequest) async throws -> StartVideoAnalysisResponse {
        let endpoint = VideoAnalysisEndpoint.startVideoAnalysis(request: request)
        let resource = endpoint.resource(for: StartVideoAnalysisResponse.self)
        return try await httpClient.load(resource)
    }
    
    func getAnalysisStatus(analysisID: String) async throws -> AnalysisStatusResponse {
        let endpoint = VideoAnalysisEndpoint.getAnalysisStatus(analysisID: analysisID)
        let resource = endpoint.resource(for: AnalysisStatusResponse.self)
        return try await httpClient.load(resource)
    }
    
    func getCompleteAnalysis(analysisID: String) async throws -> VideoAnalysis {
        let endpoint = VideoAnalysisEndpoint.getCompleteAnalysis(analysisID: analysisID)
        let resource = endpoint.resource(for: GetCompleteAnalysisResponse.self)
        let response = try await httpClient.load(resource)
        return response.analysis
    }
    
    func getAnalysisChunk(analysisID: String, chunkID: String) async throws -> VideoChunk {
        let endpoint = VideoAnalysisEndpoint.getAnalysisChunk(analysisID: analysisID, chunkID: chunkID)
        let resource = endpoint.resource(for: GetAnalysisChunkResponse.self)
        let response = try await httpClient.load(resource)
        return response.chunk
    }
    
    func getAllAnalysis(userID: String) async throws -> GetAllAnalysisResponse {
        let endpoint = VideoAnalysisEndpoint.getAllAnalysis(userID: userID)
        let resource = endpoint.resource(for: GetAllAnalysisResponse.self)
        return try await httpClient.load(resource)
    }
    
    func streamAnalysisResults(analysisID: String) async -> AsyncThrowingStream<StreamMessage, Error> {
        return AsyncThrowingStream { continuation in
            let task = Task {
                print("🔌 Connecting to WebSocket for analysis: \(analysisID)")
                
                guard let url = URL(string: "ws://localhost:8080/stream/video/\(analysisID)") else {
                    print("❌ Invalid WebSocket URL")
                    continuation.finish(throwing: StreamingError.connectionFailed)
                    return
                }
                
                print("🌐 WebSocket URL: \(url.absoluteString)")
                
                var request = URLRequest(url: url)
                
                if let token = Keychain.shared.get("auth_token") {
                    request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
                    print("🔑 Added authentication token")
                }
                
                let session = URLSession(configuration: .default)
                let webSocketTask = session.webSocketTask(with: request)
                
                print("✅ WebSocket task created, resuming connection...")
                webSocketTask.resume()
                
                var isConnected = false
                var messageCount = 0
                
                let connectMessage: [String: Any] = [
                    "type": "connect",
                    "analysis_id": analysisID,
                    "timestamp": ISO8601DateFormatter().string(from: Date())
                ]
                
                if let data = try? JSONSerialization.data(withJSONObject: connectMessage),
                   let jsonString = String(data: data, encoding: .utf8) {
                    webSocketTask.send(.string(jsonString)) { error in
                        if let error = error {
                            print("❌ Failed to send connect message: \(error)")
                        } else {
                            print("📤 Sent connect message")
                        }
                    }
                }
                
                while !Task.isCancelled {
                    do {
                        let message = try await webSocketTask.receive()
                        
                        if !isConnected {
                            isConnected = true
                            print("🎉 WebSocket connection established!")
                        }
                        
                        messageCount += 1
                        
                        switch message {
                        case .string(let jsonString):
                            print("📨 [\(messageCount)] Received: \(jsonString.prefix(100))...")
                            if jsonString.contains("\"type\": \"heartbeat\"") {
                                print("💓 Heartbeat received")
                                continue
                            }
                            
                            if let streamMessage = self.parseWebSocketMessage(jsonString) {
                                print("✅ [\(messageCount)] Parsed \(streamMessage.eventType)")
                                continuation.yield(streamMessage)
                            } else {
                                print("⚠️ [\(messageCount)] Failed to parse message")
                                if let fallbackMessage = self.parseBackendStatusMessage(jsonString) {
                                    print("✅ [\(messageCount)] Parsed with fallback: \(fallbackMessage.eventType)")
                                    continuation.yield(fallbackMessage)
                                }
                            }
                            
                        case .data(let data):
                            print("📨 [\(messageCount)] Received binary data: \(data.count) bytes")
                            if let jsonString = String(data: data, encoding: .utf8),
                               let streamMessage = self.parseWebSocketMessage(jsonString) {
                                continuation.yield(streamMessage)
                            }
                            
                        @unknown default:
                            print("⚠️ [\(messageCount)] Unknown WebSocket message type")
                        }
                        
                    } catch {
                        print("❌ WebSocket receive error: \(error)")
                        
                        if let wsError = error as? URLError, wsError.code == .cancelled {
                            print("ℹ️ WebSocket cancelled normally")
                            break
                        }
                        
                        if !Task.isCancelled {
                            continuation.finish(throwing: error)
                        }
                        break
                    }
                }
                
                if !Task.isCancelled {
                    webSocketTask.cancel(with: .goingAway, reason: "Stream completed".data(using: .utf8))
                }
                
                print("🔌 WebSocket connection closed (\(messageCount) messages processed)")
                continuation.finish()
            }
            
            continuation.onTermination = { @Sendable _ in
                task.cancel()
            }
        }
    }
    
    private func parseBackendStatusMessage(_ jsonString: String) -> StreamMessage? {
        guard let jsonData = jsonString.data(using: .utf8) else { return nil }
        
        do {
            guard let json = try JSONSerialization.jsonObject(with: jsonData) as? [String: Any] else {
                return nil
            }
            
            if let analysisId = json["analysisId"] as? String,
               let status = json["status"] as? String {
                let progress = StreamProgress(
                    overallProgress: json["progressPercentage"] as? Int ?? 0,
                    totalChunks: json["totalChunks"] as? Int ?? 0,
                    completedChunks: json["completedChunks"] as? Int ?? 0,
                    chunkProgress: nil,
                    currentStage: json["currentStage"] as? String ?? status,
                    estimatedTimeLeft: json["estimatedCompletion"] as? String
                )
                
                let ws = WebSocketMessage(
                    analysisId: analysisId,
                    chunkId: nil,
                    chunkNumber: 0,
                    eventType: "analysis_progress",
                    progress: progress,
                    sequence: nil,
                    timestamp: ISO8601DateFormatter.fractionalSeconds.string(from: Date()),
                    type: "system",
                    data: nil,
                    connectionId: nil,
                    message: nil
                )
                
                return StreamMessage(from: ws)
            }
            
        } catch {
            print("❌ Failed to parse backend status message: \(error)")
        }
        
        return nil
    }
    
    
    private func parseWebSocketMessage(_ jsonString: String) -> StreamMessage? {
        guard let jsonData = jsonString.data(using: .utf8) else {
            print("❌ Failed to convert string to data")
            return nil
        }
        
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .custom({ decoder in
                let container = try decoder.singleValueContainer()
                let dateString = try container.decode(String.self)
                
                let formatters = [
                    ISO8601DateFormatter.fractionalSeconds,
                    ISO8601DateFormatter()
                ]
                
                for formatter in formatters {
                    if let date = formatter.date(from: dateString) {
                        return date
                    }
                }
                
                print("⚠️ Failed to parse timestamp: \(dateString)")
                return Date()
            })
            
            let webSocketMessage = try decoder.decode(WebSocketMessage.self, from: jsonData)
            let streamMessage = StreamMessage(from: webSocketMessage)
            
            print("✅ Successfully decoded \(streamMessage.eventType)")
            return streamMessage
            
        } catch {
            print("❌ Failed to decode WebSocket message: \(error)")
            return parseMessageFallback(jsonData)
        }
    }
    
    private func parseMessageFallback(_ jsonData: Data) -> StreamMessage? {
        do {
            guard let json = try JSONSerialization.jsonObject(with: jsonData) as? [String: Any] else {
                return nil
            }
            
            let eventType = json["event_type"] as? String ?? "analysis_progress"
            let analysisID = json["analysis_id"] as? String ?? ""
            let chunkNumber = json["chunk_number"] as? Int ?? 0
            
            let progress = parseProgressFallback(json)
            let data = parseDataFallback(json["data"] as? [String: Any])
            
            // Build a WebSocketMessage and convert using existing init
            let ws = WebSocketMessage(
                analysisId: analysisID,
                chunkId: json["chunk_id"] as? String,
                chunkNumber: chunkNumber,
                eventType: eventType,
                progress: progress,
                sequence: json["sequence"] as? Int,
                timestamp: ISO8601DateFormatter.fractionalSeconds.string(from: Date()),
                type: (json["type"] as? String) ?? "system",
                data: data,
                connectionId: json["connection_id"] as? String,
                message: json["message"] as? String
            )
            
            return StreamMessage(from: ws)
            
        } catch {
            print("❌ Fallback parsing failed: \(error)")
            return nil
        }
    }
    
    private func parseDataFallback(_ dataDict: [String: Any]?) -> StreamData? {
        guard let dataDict = dataDict else { return nil }
        
        return StreamData(
            chunkId: dataDict["chunk_id"] as? String,
            chunkNumber: dataDict["chunk_number"] as? Int,
            text: dataDict["text"] as? String,
            wordCount: dataDict["word_count"] as? Int,
            startTime: dataDict["start_time"] as? String,
            endTime: dataDict["end_time"] as? String,
            summary: dataDict["summary"] as? String,
            topics: nil,
            questions: nil,
            insights: nil
        )
    }
    
    private func parseProgressFallback(_ json: [String: Any]) -> StreamProgress? {
        guard let progressDict = json["progress"] as? [String: Any] else { return nil }
        
        return StreamProgress(
            overallProgress: progressDict["overall_progress"] as? Int ?? 0,
            totalChunks: progressDict["total_chunks"] as? Int ?? 0,
            completedChunks: progressDict["completed_chunks"] as? Int ?? 0,
            chunkProgress: progressDict["chunk_progress"] as? Int,
            currentStage: progressDict["current_stage"] as? String ?? "",
            estimatedTimeLeft: progressDict["estimated_time_left"] as? String
        )
    }
}

