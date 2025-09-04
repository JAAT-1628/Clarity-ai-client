//
//  AnalysisCard.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 21/09/25.
//

import SwiftUI

struct AnalysisCard: View {
    let analysis: VideoAnalysis
    
    var body: some View {
        GlassCard {
            HStack(spacing: 12) {
                Circle()
                    .fill(analysis.analysisStatus.color)
                    .frame(width: 12, height: 12)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(analysis.videoTitle)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .lineLimit(1)
                    
                    Text(analysis.createdAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                
                Spacer()
                
                VStack(alignment: .trailing, spacing: 4) {
                    Text(analysis.analysisStatus.displayName)
                        .font(.caption2)
                        .fontWeight(.medium)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(analysis.analysisStatus.color.opacity(0.2))
                        .foregroundStyle(analysis.analysisStatus.color)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                    
                    Text(analysis.aiProviderEnum.displayName)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(16)
        }
    }
}

struct AIProviderCard: View {
    let provider: AIProvider
    let isSelected: Bool
    let isEnabled: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                provider.icon
                    .resizable()
                    .frame(width: 22, height: 22)
                    .foregroundStyle(isSelected ? .white : (isEnabled ? .orange : .gray))
                
                Text(provider.displayName)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundStyle(isSelected ? .white : (isEnabled ? .primary : .gray))
                    .multilineTextAlignment(.center)
                
                if !isEnabled {
                    Text("Upgrade Required")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(.orange.opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                }
            }
            .frame(width: 120, height: 110)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(isSelected ? .orange : .clear)
                    .stroke(
                        isSelected ? .clear : (isEnabled ? .orange.opacity(0.3) : .gray.opacity(0.2)),
                        lineWidth: 1
                    )
            )
            .scaleEffect(isSelected ? 1.05 : 1.0)
            .animation(.easeInOut(duration: 0.2), value: isSelected)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

struct StatItem: View {
    let title: String
    let value: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title3)
                .fontWeight(.bold)
                .foregroundStyle(color)
            
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }
}
