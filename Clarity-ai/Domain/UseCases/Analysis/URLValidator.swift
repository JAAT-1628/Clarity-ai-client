//
//  URLValidator.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 16/09/25.
//

import Foundation

final class URLValidator {
    
    func isValidVideoURL(_ urlString: String, supportedDomains: [String]) -> Bool {
        guard let url = URL(string: urlString.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            return false
        }
        
        guard let scheme = url.scheme,
              scheme.lowercased() == "http" || scheme.lowercased() == "https" else {
            return false
        }
        
        guard let host = url.host?.lowercased() else {
            return false
        }
        
        let isSupported = supportedDomains.contains { domain in
            host == domain.lowercased() || host.hasSuffix("." + domain.lowercased())
        }
        
        if !isSupported {
            return false
        }
        
        if host.contains("youtube") || host.contains("youtu.be") {
            return isValidYouTubeURL(url)
        }
        
        if host.contains("vimeo") {
            return isValidVimeoURL(url)
        }
        
        if host.contains("drive.google.com") {
            return isValidGoogleDriveURL(url)
        }
        
        return true
    }
    
    private func isValidYouTubeURL(_ url: URL) -> Bool {
        let urlString = url.absoluteString
        
        if urlString.contains("youtube.com/watch") && urlString.contains("v=") {
            return true
        }
        
        if url.host?.contains("youtu.be") == true && !url.pathComponents.isEmpty {
            return true
        }
        
        if urlString.contains("youtube.com/embed/") {
            return true
        }
        
        return false
    }
    
    private func isValidVimeoURL(_ url: URL) -> Bool {
        let pathComponents = url.pathComponents
        
        if pathComponents.count >= 2 {
            let videoID = pathComponents[1]
            return videoID.allSatisfy { $0.isNumber }
        }
        
        return false
    }
    
    private func isValidGoogleDriveURL(_ url: URL) -> Bool {
        let urlString = url.absoluteString
        
        return urlString.contains("drive.google.com/file/d/") ||
        urlString.contains("drive.google.com/open?id=")
    }
}
