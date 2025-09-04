//
//  SearchView.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 23/09/25.
//

import SwiftUI

enum AnalysisSort: String, CaseIterable, Identifiable {
    case newest = "Newest"
    case oldest = "Oldest"
    case titleAZ = "Title A–Z"
    case titleZA = "Title Z–A"
    
    var id: String { rawValue }
}

struct SearchView: View {
    @StateObject private var videoAnalysisViewModel = VideoAnalysisViewModel()
    @State private var pushCompletedAnalysis: VideoAnalysis?
    @Binding var searchText: String
    @State private var sort: AnalysisSort = .newest
    @State private var isLoading: Bool = true
    
    var body: some View {
        let results = sortedAnalyses
        
        Group {
            if isLoading {
                loadingCard
            } else if videoAnalysisViewModel.allAnalysis.isEmpty && searchText.isEmpty {
                emptyAnalysesCard
            } else if results.isEmpty {
                noResultsCard
            } else {
                List {
                    ForEach(results, id: \.id) { analysis in
                        Button {
                            Task {
                                if let loaded = await videoAnalysisViewModel.getCompleteAnalysisSafely(id: analysis.id) {
                                    pushCompletedAnalysis = loaded
                                }
                            }
                        } label: {
                            AnalysisCard(analysis: analysis)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .listStyle(.insetGrouped)
                .padding(.top, -20)
            }
        }
        .navigationTitle("Search")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { sorting }
        }
        .task {
            isLoading = true
            await videoAnalysisViewModel.getAllAnalysis()
            await MainActor.run { isLoading = false }
        }
        .fullScreenCover(item: $pushCompletedAnalysis) { completed in
            CompletedAnalysisPage(
                analysis: completed,
                videoAnalysisViewModel: videoAnalysisViewModel
            )
        }
    }
    
    private var sorting: some View {
        Menu {
            Picker("Sort by", selection: $sort) {
                ForEach(AnalysisSort.allCases) { s in
                    Text(s.rawValue).tag(s)
                }
            } 
        } label: {
            Label("Sort", systemImage: "arrow.up.arrow.down.circle")
                .symbolEffect(.drawOn)
        }
    }
    
    private var loadingCard: some View {
        GlassCard {
            VStack(spacing: 12) {
                ProgressView()
                    .progressViewStyle(.circular)
                    .scaleEffect(1.2)
                Text("Loading analyses…")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(32)
        }
        .padding(.horizontal)
    }
    
    private var emptyAnalysesCard: some View {
        GlassCard {
            VStack(spacing: 16) {
                Image(systemName: "magnifyingglass.circle")
                    .font(.system(size: 50))
                    .foregroundStyle(.orange)
                VStack(spacing: 8) {
                    Text("Search your analyses").font(.headline).fontWeight(.semibold)
                    Text("Start typing to find a video by title, URL, or status.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(40)
        }
        .padding(.horizontal)
    }
    
    private var noResultsCard: some View {
        GlassCard {
            VStack(spacing: 12) {
                Image(systemName: "questionmark.magnifyingglass")
                    .font(.system(size: 46))
                    .foregroundStyle(.secondary)
                Text("No results")
                    .font(.headline)
                Text("Try a different keyword or clear the search.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(32)
        }
        .padding(.horizontal)
    }
    
    private var sortedAnalyses: [VideoAnalysis] {
        var items = videoAnalysisViewModel.allAnalysis

        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !q.isEmpty {
            items = items.filter {
                $0.videoTitle.lowercased().contains(q) ||
                $0.videoUrl.lowercased().contains(q) ||
                $0.analysisStatus.rawValue.lowercased().contains(q)
            }
        }
        
        switch sort {
        case .newest:   items.sort { $0.createdAt > $1.createdAt }
        case .oldest:   items.sort { $0.createdAt < $1.createdAt }
        case .titleAZ:  items.sort { $0.videoTitle.localizedCaseInsensitiveCompare($1.videoTitle) == .orderedAscending }
        case .titleZA:  items.sort { $0.videoTitle.localizedCaseInsensitiveCompare($1.videoTitle) == .orderedDescending }
        }
        return items
    }
}

#Preview {
    SearchView(searchText: .constant(""))
}
