//
//  CompletedAnalysisPage.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 22/09/25.
//

import SwiftUI
import Kingfisher

struct CompletedAnalysisPage: View {
    let analysis: VideoAnalysis
    @ObservedObject var videoAnalysisViewModel: VideoAnalysisViewModel
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                let viewportH = geo.size.height
                
                ScrollView {
                    VStack(spacing: 20) {
                        thumbnailView()
                        LiveStreamingView(
                            videoAnalysisViewModel: videoAnalysisViewModel,
                            analysisID: analysis.id,
                            completedAnalysis: analysis
                        )
                        .frame(maxWidth: .infinity,
                               minHeight: viewportH - 16,
                               maxHeight: viewportH - 16)
                        .safeAreaPadding(.bottom, 56)
                    }
                    .padding(.horizontal, 8)
                    .padding(.top, 10)
                    .navigationTitle(analysis.videoTitle)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar(.hidden, for: .tabBar)
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button {
                                dismiss()
                            } label: {
                                Image(systemName: "xmark")
                            }
                        }
                    }
                }
            }
        }
    }
    
    private func thumbnailView() -> some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                if let image = thumbnailURL(for: analysis.videoUrl) {
                    KFImage(image)
                        .resizable()
                        .scaledToFill()
                        .frame(height: 200)
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .onTapGesture {
                            if let url = URL(string: analysis.videoUrl) { openURL(url) }
                        }
                } else {
                    ZStack {
                        Rectangle().fill(.gray.opacity(0.15))
                        ProgressView().tint(.orange)
                    }
                    .frame(height: 200)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
            .padding(8)
        }
    }
    
    private func thumbnailURL(for urlString: String) -> URL? {
        guard let url = URL(string: urlString) else { return nil }
        if let host = url.host, host.contains("youtube") || host.contains("youtu.be") {
            var videoID: String?
            if host.contains("youtu.be") {
                videoID = url.lastPathComponent
            } else if let comps = URLComponents(url: url, resolvingAgainstBaseURL: false) {
                videoID = comps.queryItems?.first(where: { $0.name == "v" })?.value
            }
            if let id = videoID, !id.isEmpty {
                return URL(string: "https://img.youtube.com/vi/\(id)/hqdefault.jpg")
            }
        }
        return nil
    }
}

#Preview {
    CompletedAnalysisPage(analysis: VideoAnalysis(id: "", userId: "", videoUrl: "", videoTitle: "", status: "", aiProvider: "", totalChunks: 0, completedChunks: 0, totalDurationMinutes: 0, metadata: AnalysisMetadata(totalWords: "", totalTopics: "", totalQuestions: "", totalInsights: "", dominantLanguage: "", detectedSubjects: [], difficultyDistribution: DifficultyDistribution(easyTopics: 0, mediumTopics: 0, hardTopics: 0)), createdAt: Date(), updatedAt: Date(), completedAt: Date(), chunks: []), videoAnalysisViewModel: VideoAnalysisViewModel())
}
