//
//  NetworkError.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 11/09/25.
//

import Foundation

enum NetworkError: Error {
    case badRequest
    case decodingError(Error)
    case invalidResponse
    case errorResponse(ErrorResponse)
    case unauthorized
    case serverError(Int)
    case networkError(Error)
    case timeout
    case noInternetConnection
    case userAlreadyExists
    case invalidCredentials
    case planLimitExceeded
    case notFound
    
    // Video Analysis specific errors
    case streamingConnectionFailed
    case analysisNotFound
    case invalidAnalysisID
    case aiProviderNotAvailable
    case videoProcessingFailed
    case invalidVideoURL
    case videoTooLong
    case analysisInProgress
    case chunkNotFound
}

extension NetworkError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .badRequest:
            return NSLocalizedString("Bad Request (400): Unable to perform the request.", comment: "badRequestError")
        case .decodingError(let error):
            return NSLocalizedString("Unable to decode successfully. \(error.localizedDescription)", comment: "decodingError")
        case .invalidResponse:
            return NSLocalizedString("Invalid response.", comment: "invalidResponse")
        case .errorResponse(let errorResponse):
            return NSLocalizedString("\(errorResponse.message ?? "Unknown error occurred")", comment: "Error Response")
        case .unauthorized:
            return NSLocalizedString("Unauthorized access. Please login again.", comment: "unauthorized")
        case .serverError(let code):
            return NSLocalizedString("Server error with status code: \(code)", comment: "serverError")
        case .networkError(let error):
            return NSLocalizedString("Network error: \(error.localizedDescription)", comment: "networkError")
        case .timeout:
            return NSLocalizedString("Request timed out", comment: "timeout")
        case .noInternetConnection:
            return NSLocalizedString("No internet connection available", comment: "noInternetConnection")
        case .userAlreadyExists:
            return NSLocalizedString("An account with this email already exists", comment: "userAlreadyExists")
        case .invalidCredentials:
            return NSLocalizedString("Invalid email or password", comment: "invalidCredentials")
        case .planLimitExceeded:
            return NSLocalizedString("Usage limit exceeded. Please upgrade your plan", comment: "planLimitExceeded")
        case .notFound:
            return NSLocalizedString("Requested resource was not found (404).", comment: "notFound")
            
        // Video Analysis errors
        case .streamingConnectionFailed:
            return NSLocalizedString("Failed to connect to live streaming", comment: "streamingConnectionFailed")
        case .analysisNotFound:
            return NSLocalizedString("Video analysis not found", comment: "analysisNotFound")
        case .invalidAnalysisID:
            return NSLocalizedString("Invalid analysis ID", comment: "invalidAnalysisID")
        case .aiProviderNotAvailable:
            return NSLocalizedString("Selected AI provider is not available for your plan", comment: "aiProviderNotAvailable")
        case .videoProcessingFailed:
            return NSLocalizedString("Video processing failed", comment: "videoProcessingFailed")
        case .invalidVideoURL:
            return NSLocalizedString("Invalid video URL. Please check the URL and try again.", comment: "invalidVideoURL")
        case .videoTooLong:
            return NSLocalizedString("Video is too long for your current plan", comment: "videoTooLong")
        case .analysisInProgress:
            return NSLocalizedString("Analysis is already in progress", comment: "analysisInProgress")
        case .chunkNotFound:
            return NSLocalizedString("Video chunk not found", comment: "chunkNotFound")
        }
    }
    
    public var recoverySuggestion: String? {
        switch self {
        case .unauthorized:
            return "Please log in again to continue"
        case .userAlreadyExists:
            return "Try logging in instead or use a different email"
        case .invalidCredentials:
            return "Check your email and password and try again"
        case .planLimitExceeded:
            return "Upgrade to a higher plan for more usage"
        case .networkError, .timeout, .noInternetConnection:
            return "Check your internet connection and try again"
        case .streamingConnectionFailed:
            return "Check your internet connection and restart the analysis"
        case .analysisNotFound:
            return "The analysis may have been deleted. Please start a new analysis."
        case .invalidAnalysisID:
            return "Please start a new video analysis"
        case .aiProviderNotAvailable:
            return "Upgrade your plan or select the Free AI provider"
        case .videoProcessingFailed:
            return "Please try again with a different video"
        case .invalidVideoURL:
            return "Please check the video URL and try again"
        case .videoTooLong:
            return "Upgrade your plan or use a shorter video"
        case .analysisInProgress:
            return "Wait for the current analysis to complete"
        case .chunkNotFound:
            return "Please refresh and try again"
        case .notFound:
            return "Verify the endpoint exists or update the app to the latest version"
        default:
            return "Please try again later"
        }
    }
}

struct ErrorResponse: Codable {
    let message: String?
    let error: String?
    let details: String?
    let code: Int?
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        message = try? container.decodeIfPresent(String.self, forKey: .message)
        error = try? container.decodeIfPresent(String.self, forKey: .error)
        code = try? container.decodeIfPresent(Int.self, forKey: .code)
        
    
        if let detailsString = try? container.decodeIfPresent(String.self, forKey: .details) {
            details = detailsString
        } else if let detailsArray = try? container.decodeIfPresent([String].self, forKey: .details) {
            details = detailsArray.joined(separator: ", ")
        } else {
            details = nil
        }
    }
}

