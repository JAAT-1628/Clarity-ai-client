//
// HttpClient.swift
// Clarity-ai
//
// Created by Riptik Jhajhria on 11/09/25.
//

import Foundation
import OSLog
import Network

// MARK: - HTTP Method
enum HTTPMethod {
    case get([URLQueryItem])
    case post(Data?)
    case delete
    case put(Data?)
    case patch(Data?)
    
    var name: String {
        switch self {
        case .get: return "GET"
        case .post: return "POST"
        case .delete: return "DELETE"
        case .put: return "PUT"
        case .patch: return "PATCH"
        }
    }
}

// MARK: - Resource
struct Resource<T: Codable> {
    let url: URL
    var method: HTTPMethod = .get([])
    var headers: [String: String]? = nil
    var modelType: T.Type
    var timeoutInterval: TimeInterval = 30
    var retryCount: Int = 3
    var retryDelay: TimeInterval = 1.0
}

// MARK: - HTTP Client Configuration
struct HTTPClientConfiguration {
    let sessionConfiguration: URLSessionConfiguration
    let logger: Logger
    let retryPolicy: RetryPolicy
    
    static let `default` = HTTPClientConfiguration(
        sessionConfiguration: {
            let config = URLSessionConfiguration.default
            config.httpAdditionalHeaders = ["Content-Type": "application/json"]
            config.timeoutIntervalForRequest = 30
            config.timeoutIntervalForResource = 300
            return config
        }(),
        logger: Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.clarityai.app", category: "network"),
        retryPolicy: RetryPolicy(maxRetries: 3, delay: 1.0)
    )
}

// MARK: - Retry Policy
struct RetryPolicy {
    let maxRetries: Int
    let delay: TimeInterval
    
    func shouldRetry(attempt: Int, error: Error) -> Bool {
        guard attempt < maxRetries else { return false }
        
        switch error {
        case let networkError as NetworkError:
            switch networkError {
            case .timeout, .networkError, .noInternetConnection:
                return true
            case .serverError(let code):
                return code >= 500
            default:
                return false
            }
        default:
            return false
        }
    }
}

// MARK: - HTTP Client
actor HTTPClient {
    private let session: URLSession
    private let configuration: HTTPClientConfiguration
    private let decoder: JSONDecoder
    private let monitor = NWPathMonitor()
    @Published private(set) var isOnline = true
    
    init(configuration: HTTPClientConfiguration = .default) {
        self.configuration = configuration
        self.session = URLSession(configuration: configuration.sessionConfiguration)
        self.decoder = JSONDecoder()
        
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS'Z'"
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        decoder.dateDecodingStrategy = .formatted(formatter)
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        
        Task {
            await setupNetworkMonitoring()
        }
    }
    
    private func setupNetworkMonitoring() {
        monitor.pathUpdateHandler = { [weak self] path in
            Task {
                await self?.updateNetworkStatus(path.status == .satisfied)
            }
        }
        let queue = DispatchQueue(label: "NetworkMonitor")
        monitor.start(queue: queue)
    }
    
    private func updateNetworkStatus(_ isOnline: Bool) {
        self.isOnline = isOnline
    }
    
    func getNetworkStatus() -> Bool {
        return isOnline
    }
    
    func load<T>(_ resource: Resource<T>) async throws -> T {
        guard isOnline else {
            throw NetworkError.noInternetConnection
        }
        
        var currentAttempt = 0
        while true {
            do {
                return try await performRequest(resource)
            } catch {
                currentAttempt += 1
                if configuration.retryPolicy.shouldRetry(attempt: currentAttempt, error: error) {
                    configuration.logger.info("Retrying request (attempt \(currentAttempt))")
                    try await Task.sleep(nanoseconds: UInt64(configuration.retryPolicy.delay * 1_000_000_000))
                    continue
                }
                throw error
            }
        }
    }
    
    private func performRequest<T>(_ resource: Resource<T>) async throws -> T {
        var request = URLRequest(url: resource.url)
        request.timeoutInterval = resource.timeoutInterval
        
        var headers = resource.headers ?? [:]
        if let token = Keychain.shared.get("auth_token") {
            headers["Authorization"] = "Bearer \(token)"
        }
        
        headers.forEach { request.setValue($0.value, forHTTPHeaderField: $0.key) }
        
        switch resource.method {
        case .get(let queryItems):
            if !queryItems.isEmpty {
                var components = URLComponents(url: resource.url, resolvingAgainstBaseURL: false)
                components?.queryItems = queryItems
                guard let updatedUrl = components?.url else {
                    throw NetworkError.badRequest
                }
                request.url = updatedUrl
            }
            request.httpMethod = "GET"
        case .post(let data), .put(let data), .patch(let data):
            request.httpMethod = resource.method.name
            request.httpBody = data
        case .delete:
            request.httpMethod = resource.method.name
        }
        
        configuration.logger.debug("Making \(request.httpMethod ?? "GET") request to \(request.url?.absoluteString ?? "")")
        
        let (data, response) = try await session.data(for: request)
        
        if let jsonString = String(data: data, encoding: .utf8) {
            print("🔍 Raw server response: \(jsonString)")
        }
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkError.invalidResponse
        }
        
        configuration.logger.debug("Received response with status code: \(httpResponse.statusCode)")
        
        switch httpResponse.statusCode {
        case 200...299:
            do {
                let result = try decoder.decode(resource.modelType, from: data)
                return result
            } catch {
                configuration.logger.error("Decoding error: \(error.localizedDescription)")
                print("❌ Decoding error: \(error)")
                print("❌ Failed to decode type: \(resource.modelType)")
                throw NetworkError.decodingError(error)
            }
        case 401:
            Keychain.shared.delete("auth_token")
            throw NetworkError.unauthorized
        case 400:
            if let errorResponse = try? decoder.decode(ErrorResponse.self, from: data) {
                throw NetworkError.errorResponse(errorResponse)
            }
            throw NetworkError.badRequest
        case 404:
            if let errorResponse = try? decoder.decode(ErrorResponse.self, from: data) {
                throw NetworkError.errorResponse(errorResponse)
            }
            throw NetworkError.notFound
        case 500...599:
            throw NetworkError.serverError(httpResponse.statusCode)
        default:
            if let errorResponse = try? decoder.decode(ErrorResponse.self, from: data) {
                throw NetworkError.errorResponse(errorResponse)
            }
            throw NetworkError.serverError(httpResponse.statusCode)
        }
    }
    
    // MARK: - WebSocket Streaming for Video Analysis
    func streamVideoAnalysis(analysisID: String) -> AsyncThrowingStream<StreamMessage, Error> {
        AsyncThrowingStream { continuation in
            Task {
                await connectToVideoStream(analysisID: analysisID, continuation: continuation)
            }
        }
    }
    
    private func connectToVideoStream(
        analysisID: String,
        continuation: AsyncThrowingStream<StreamMessage, Error>.Continuation
    ) async {
        let wsBaseURL = AppConstants.API.baseURL
            .replacingOccurrences(of: "http://", with: "ws://")
            .replacingOccurrences(of: "https://", with: "wss://")
        
        guard let url = URL(string: "\(wsBaseURL)/stream/video/\(analysisID)") else {
            continuation.finish(throwing: NetworkError.badRequest)
            return
        }
        
        var request = URLRequest(url: url)
        
        if let token = Keychain.shared.get("auth_token") {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        
        configuration.logger.info("🔌 Connecting to WebSocket: \(url.absoluteString)")
        
        let webSocketTask = session.webSocketTask(with: request)
        
        webSocketTask.resume()
        
        Task {
            await receiveVideoStreamMessages(webSocketTask: webSocketTask, continuation: continuation)
        }
        
        let connectMessage = [
            "type": "ping",
            "analysis_id": analysisID,
            "timestamp": ISO8601DateFormatter().string(from: Date())
        ]
        
        if let data = try? JSONSerialization.data(withJSONObject: connectMessage),
           let jsonString = String(data: data, encoding: .utf8) {
            webSocketTask.send(.string(jsonString)) { error in
                if let error = error {
                    self.configuration.logger.error("Failed to send connect message: \(error.localizedDescription)")
                }
            }
        }
    }
    
    private func receiveVideoStreamMessages(
        webSocketTask: URLSessionWebSocketTask,
        continuation: AsyncThrowingStream<StreamMessage, Error>.Continuation
    ) async {
        do {
            while !Task.isCancelled {
                let message = try await webSocketTask.receive()
                
                switch message {
                case .string(let text):
                    configuration.logger.debug("📨 Received WebSocket message: \(text)")
                    
                    if let data = text.data(using: .utf8) {
                        do {
                            let streamMessage = try decoder.decode(StreamMessage.self, from: data)
                            continuation.yield(streamMessage)
                        } catch {
                            configuration.logger.error("Failed to decode stream message: \(error.localizedDescription)")
                            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                               let type = json["type"] as? String {
                                if type == "heartbeat" || type == "pong" {
                                    continue
                                }
                            }
                        }
                    }
                    
                case .data(let data):
                    do {
                        let streamMessage = try decoder.decode(StreamMessage.self, from: data)
                        continuation.yield(streamMessage)
                    } catch {
                        configuration.logger.error("Failed to decode binary stream message: \(error.localizedDescription)")
                    }
                    
                @unknown default:
                    break
                }
            }
        } catch {
            configuration.logger.error("WebSocket error: \(error.localizedDescription)")
            continuation.finish(throwing: NetworkError.streamingConnectionFailed)
        }
        
        webSocketTask.cancel(with: .goingAway, reason: nil)
        continuation.finish()
    }
}

// MARK: - Convenience Extensions
extension HTTPClient {
    static let shared = HTTPClient()
    
    static var development: HTTPClient {
        HTTPClient()
    }
    
    static var production: HTTPClient {
        let config = HTTPClientConfiguration(
            sessionConfiguration: {
                let config = URLSessionConfiguration.default
                config.httpAdditionalHeaders = ["Content-Type": "application/json"]
                config.timeoutIntervalForRequest = 60
                config.timeoutIntervalForResource = 600
                return config
            }(),
            logger: Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.clarityai.app", category: "network"),
            retryPolicy: RetryPolicy(maxRetries: 5, delay: 2.0)
        )
        
        return HTTPClient(configuration: config)
    }
}

