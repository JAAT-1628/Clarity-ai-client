//
//  ChatSubViews.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 12/10/25.
//

import SwiftUI

// MARK: - User Message View
struct UserMessageView: View {
    let message: ChatMessage
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Spacer(minLength: 60)
            
            VStack(alignment: .trailing, spacing: 6) {
                Text(message.content)
                    .font(.body)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(.blue.gradient)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .stroke(.white.opacity(0.2), lineWidth: 1)
                    )
                
                Text(message.timestamp.formatted(date: .omitted, time: .shortened))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .padding(.trailing, 4)
            }
            
            Circle()
                .fill(.blue.gradient)
                .frame(width: 36, height: 36)
                .overlay(
                    Image(systemName: "person.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(.white)
                )
                .shadow(color: .blue.opacity(0.3), radius: 8, x: 0, y: 4)
        }
    }
}

// MARK: - AI Message View
struct AIMessageView: View {
    let message: ChatMessage
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Circle()
                    .fill(.orange.gradient)
                    .frame(width: 28, height: 28)
                    .overlay(
                        Image(systemName: "brain.head.profile")
                            .font(.system(size: 12))
                            .foregroundStyle(.white)
                    )
                    .shadow(color: .orange.opacity(0.4), radius: 8, x: 0, y: 4)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("AI Generated Response")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundStyle(.orange)
                    
                    Text(message.timestamp.formatted(date: .omitted, time: .shortened))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                
                Spacer()
                
                if let usage = message.tokenUsage {
                    HStack(spacing: 4) {
                        Image(systemName: "chart.bar.fill")
                            .font(.caption2)
                        Text("\(usage.totalTokens)")
                            .font(.caption2)
                            .fontWeight(.medium)
                    }
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.ultraThinMaterial, in: Capsule())
                }
            }
            .padding(.horizontal, 4)
        
            Text(message.content)
                .font(.body)
                .foregroundStyle(.primary)
                .textSelection(.enabled)
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(.ultraThinMaterial)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(.white.opacity(0.1), lineWidth: 1)
                )
        }
        .id("\(message.id)-\(message.content.count)")
    }
}

// MARK: - Streaming AI Message View (Real-time updates)
struct StreamingAIMessageView: View {
    let content: String
    let tokenUsage: TokenUsage?
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header with AI badge
            HStack(spacing: 10) {
                Circle()
                    .fill(.orange.gradient)
                    .frame(width: 28, height: 28)
                    .overlay(
                        ProgressView()
                            .scaleEffect(0.5)
                            .tint(.white)
                    )
                    .shadow(color: .orange.opacity(0.4), radius: 8, x: 0, y: 4)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("AI Response")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundStyle(.orange)
                    
                    Text("Generating...")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                
                Spacer()
                
                if let usage = tokenUsage {
                    HStack(spacing: 4) {
                        Image(systemName: "chart.bar.fill")
                            .font(.caption2)
                        Text("\(usage.totalTokens)")
                            .font(.caption2)
                            .fontWeight(.medium)
                    }
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.ultraThinMaterial, in: Capsule())
                }
            }
            .padding(.horizontal, 4)
            
            // Streaming content with cursor
            HStack(alignment: .top, spacing: 4) {
                Text(content)
                    .font(.body)
                    .foregroundStyle(.primary)
                    .textSelection(.enabled)
                
                // Blinking cursor
                Text("|")
                    .font(.body)
                    .foregroundStyle(.orange)
                    .opacity(0.8)
                    .animation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true), value: content.count)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(.ultraThinMaterial)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(.orange.opacity(0.3), lineWidth: 2)
            )
        }
    }
}



// MARK: - Attachment Thumbnail
struct AttachmentThumbnail: View {
    let url: URL
    let onRemove: () -> Void
    
    var body: some View {
        ZStack(alignment: .topTrailing) {
            RoundedRectangle(cornerRadius: 12)
                .fill(.ultraThinMaterial)
                .frame(width: 50, height: 50)
                .overlay(
                    Image(systemName: "doc.fill")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                )
            
            Button {
                onRemove()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.white)
                    .background(Circle().fill(.black.opacity(0.5)))
            }
            .offset(x: 8, y: -8)
        }
    }
}
