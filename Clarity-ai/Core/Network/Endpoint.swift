//
//  Endpoint.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 11/09/25.
//

import Foundation

struct AppConstants {
    struct API {
        static let baseURL = "http://localhost:8080"
        static let timeout: TimeInterval = 30
    }
}

protocol Endpoint {
    var baseURL: String { get }
    var path: String { get }
    var method: HTTPMethod { get }
    var headers: [String: String] { get }
    var body: Data? { get }
    var url: URL { get }
    func resource<T: Codable>(for type: T.Type) -> Resource<T>
}

// MARK: - Auth Endpoints
enum AuthEndpoint: Endpoint {
    case register(username: String, email: String, password: String)
    case login(email: String, password: String)
    case validateToken(token: String)
    
    var baseURL: String { AppConstants.API.baseURL }
    
    var path: String {
        switch self {
        case .register: return "/api/auth/register"
        case .login: return "/api/auth/login"
        case .validateToken: return "/api/validate-token"
        }
    }
    
    var method: HTTPMethod {
        switch self {
        case .register(let username, let email, let password):
            let payload = [
                "username": username,
                "email": email,
                "password": password
            ]
            let data = try? JSONSerialization.data(withJSONObject: payload)
            return .post(data)
            
        case .login(let email, let password):
            let payload = [
                "email": email,
                "password": password
            ]
            let data = try? JSONSerialization.data(withJSONObject: payload)
            return .post(data)
            
        case .validateToken(let token):
            let payload = ["token": token]
            let data = try? JSONSerialization.data(withJSONObject: payload)
            return .post(data)
        }
    }
    
    var headers: [String: String] {
        return [
            "Content-Type": "application/json",
            "Accept": "application/json"
        ]
    }
    
    var body: Data? {
        switch method {
        case .post(let data), .put(let data), .patch(let data):
            return data
        default:
            return nil
        }
    }
    
    var url: URL {
        return URL(string: baseURL + path)!
    }
    
    func resource<T: Codable>(for type: T.Type) -> Resource<T> {
        return Resource(
            url: url,
            method: method,
            headers: headers,
            modelType: type,
            timeoutInterval: AppConstants.API.timeout
        )
    }
}

// MARK: - User Endpoints
enum UserEndpoint: Endpoint {
    case getProfile(userID: String)
    case updateProfile(username: String, email: String)
    case getUserUsage(userID: String)
    
    var baseURL: String { AppConstants.API.baseURL }
    
    var path: String {
        switch self {
        case .getProfile: return "/api/user/profile"
        case .updateProfile: return "/api/user/update"
        case .getUserUsage: return "/api/user/usage"
        }
    }
    
    var method: HTTPMethod {
        switch self {
        case .getProfile(let userID):
            return .get([URLQueryItem(name: "id", value: "\(userID)")])
            
        case .updateProfile(let username, let email):
            let payload = [
                "username": username,
                "email": email
            ] as [String : Any]
            let data = try? JSONSerialization.data(withJSONObject: payload)
            return .put(data)
            
        case .getUserUsage(let userID):
            return .get([URLQueryItem(name: "user_id", value: "\(userID)")])
        }
    }
    
    var headers: [String: String] {
        return [
            "Content-Type": "application/json",
            "Accept": "application/json"
        ]
    }
    
    var body: Data? {
        switch method {
        case .post(let data), .put(let data), .patch(let data):
            return data
        default:
            return nil
        }
    }
    
    var url: URL {
        return URL(string: baseURL + path)!
    }
    
    func resource<T: Codable>(for type: T.Type) -> Resource<T> {
        return Resource(
            url: url,
            method: method,
            headers: headers,
            modelType: type,
            timeoutInterval: AppConstants.API.timeout
        )
    }
}

// MARK: - Video analysis Endpoints
enum VideoAnalysisEndpoint: Endpoint {
    case startVideoAnalysis(request: StartVideoAnalysisRequest)
    case getAnalysisStatus(analysisID: String)
    case streamAnalysisResults(analysisID: String)
    case getCompleteAnalysis(analysisID: String)
    case getAllAnalysis(userID: String)
    case getAnalysisChunk(analysisID: String, chunkID: String)
    
    var baseURL: String { AppConstants.API.baseURL }
    
    var path: String {
        switch self {
        case .startVideoAnalysis:
            return "/api/video/analyze"
        case .getAnalysisStatus(let analysisID):
            return "/api/video/analysis/\(analysisID)/status"
        case .streamAnalysisResults(let analysisID):
            return "/stream/video/\(analysisID)"
        case .getCompleteAnalysis(let analysisID):
            return "/api/video/analysis/\(analysisID)"
        case .getAllAnalysis(let userID):
            return "/api/video/analysis/all?user_id=\(userID)"
        case .getAnalysisChunk(let analysisID, let chunkID):
            return "/api/video/analysis/\(analysisID)/chunk/\(chunkID)"
        }
    }
    
    var method: HTTPMethod {
        switch self {
        case .startVideoAnalysis(let request):
            let encoder = JSONEncoder()
            encoder.keyEncodingStrategy = .convertToSnakeCase
            let data = try? encoder.encode(request)
            return .post(data)
        case .getAnalysisStatus, .streamAnalysisResults, .getCompleteAnalysis, .getAllAnalysis, .getAnalysisChunk:
            return .get([])
        }
    }
    
    var headers: [String: String] {
        switch self {
        case .streamAnalysisResults:
            return [
                "Accept": "text/event-stream",
                "Cache-Control": "no-cache",
                "Connection": "keep-alive"
            ]
        default:
            return [
                "Content-Type": "application/json",
                "Accept": "application/json"
            ]
        }
    }
    
    var body: Data? {
        switch method {
        case .post(let data), .put(let data), .patch(let data):
            return data
        default:
            return nil
        }
    }
    
    var url: URL {
        return URL(string: baseURL + path)!
    }
    
    func resource<T>(for type: T.Type) -> Resource<T> {
        return Resource(
            url: url,
            method: method,
            headers: headers,
            modelType: type,
            timeoutInterval: AppConstants.API.timeout
        )
    }
    
    // WebSocket URL for streaming
    var webSocketURL: URL {
        let wsBaseURL = baseURL
            .replacingOccurrences(of: "http://", with: "ws://")
            .replacingOccurrences(of: "https://", with: "wss://")
        
        switch self {
        case .streamAnalysisResults(let analysisID):
            return URL(string: "\(wsBaseURL)/stream/video/\(analysisID)")!
        default:
            return URL(string: wsBaseURL)!
        }
    }
}

// MARK: - Billing Endpoints
enum BillingEndpoint: Endpoint {
    case getUserSubscription(userID: Int)
    case createCheckoutSession(request: CreateCheckoutSessionRequest)
    case cancelSubscription

    var baseURL: String { AppConstants.API.baseURL }

    var path: String {
        switch self {
        case .getUserSubscription(let userID):
            return "/api/billing/subscription?user_id=\(userID)"
        case .createCheckoutSession:
            return "/api/billing/checkout"
        case .cancelSubscription:
            return "/api/billing/subscription/cancel"
        }
    }

    var method: HTTPMethod {
        switch self {
        case .getUserSubscription:
            return .get([])
        case .createCheckoutSession(let request):
            let payload: [String: Any] = [
                "user_id": request.userId,
                "price_id": request.planId,
                "success_url": request.successUrl,
                "cancel_url": request.cancelUrl
            ]
            let data = try? JSONSerialization.data(withJSONObject: payload)
            return .post(data)
        case .cancelSubscription:
            return .post(nil)
        }
    }

    var headers: [String: String] {
        return [
            "Content-Type": "application/json",
            "Accept": "application/json"
        ]
    }

    var body: Data? {
        switch method {
        case .post(let data), .put(let data), .patch(let data): return data
        default: return nil
        }
    }

    var url: URL { URL(string: baseURL + path)! }

    func resource<T: Decodable>(for type: T.Type) -> Resource<T> {
        Resource(
            url: url,
            method: method,
            headers: headers,
            modelType: type,
            timeoutInterval: AppConstants.API.timeout
        )
    }
}

// MARK: - Chat Endpoints
enum ChatEndpoint: Endpoint {
    case createSession(request: CreateChatSessionRequest)
    case getUserSessions(request: GetUserSessionsRequest)
    case getSession(sessionId: String, userId: Int)
    case getChatHistory(request: GetChatHistoryRequest)
    case sendMessage(request: SendMessageRequest)
    case deleteSession(request: DeleteSessionRequest)
    case streamChat(sessionId: String)
    
    var baseURL: String { AppConstants.API.baseURL }
    
    var path: String {
        switch self {
        case .createSession:
            return "/api/chat/sessions"
            
        case .getUserSessions(let request):
            var path = "/api/chat/sessions?userId=\(request.userId)&page=\(request.page)&pageSize=\(request.pageSize)"
            if let status = request.status {
                path += "&status=\(status.rawValue)"
            }
            return path
            
        case .getSession(let sessionId, let userId):
            return "/api/chat/sessions/\(sessionId)?userId=\(userId)"
            
        case .getChatHistory(let request):
            return "/api/chat/sessions/\(request.sessionId)/messages?userId=\(request.userId)&page=\(request.page)&pageSize=\(request.pageSize)"
            
        case .sendMessage(let request):
            return "/api/chat/sessions/\(request.sessionId)/messages"
            
        case .deleteSession(let request):
            return "/api/chat/sessions/\(request.sessionId)?userId=\(request.userId)"
            
        case .streamChat(let sessionId):
            return "/stream/chat/\(sessionId)"
        }
    }
    
    var method: HTTPMethod {
            switch self {
            case .createSession(let request):
                let encoder = JSONEncoder()
                let data = try? encoder.encode(request)
                return .post(data)
                
            case .sendMessage(let request):
                let encoder = JSONEncoder()
                let data = try? encoder.encode(request)
                return .post(data)
                
            case .deleteSession:
                return .delete
                
            case .getUserSessions, .getSession, .getChatHistory, .streamChat:
                return .get([])
            }
        }
    
    var headers: [String: String] {
        switch self {
        case .streamChat:
            return [
                "Accept": "text/event-stream",
                "Cache-Control": "no-cache",
                "Connection": "keep-alive"
            ]
        default:
            return [
                "Content-Type": "application/json",
                "Accept": "application/json"
            ]
        }
    }
    
    var body: Data? {
        switch method {
        case .post(let data), .put(let data), .patch(let data):
            return data
        default:
            return nil
        }
    }
    
    var url: URL {
        return URL(string: baseURL + path)!
    }
    
    func resource<T: Decodable>(for type: T.Type) -> Resource<T> {
        return Resource(
            url: url,
            method: method,
            headers: headers,
            modelType: type,
            timeoutInterval: AppConstants.API.timeout
        )
    }
    
    var webSocketURL: URL {
        let wsBaseURL = "ws://localhost:8081" 
        
        switch self {
        case .streamChat(let sessionId):
            return URL(string: "\(wsBaseURL)/stream/chat/\(sessionId)")!
        default:
            return URL(string: wsBaseURL)!
        }
    }
}
