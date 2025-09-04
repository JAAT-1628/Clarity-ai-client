//
// StreamingView.swift
// Clarity-ai
//
// Created by Riptik Jhajhria on 14/09/25.
//

import SwiftUI

struct LiveStreamingView: View {
    @ObservedObject var videoAnalysisViewModel: VideoAnalysisViewModel
    @StateObject private var streamingViewModel = StreamingViewModel()
    let analysisID: String
    let completedAnalysis: VideoAnalysis?
    
    private enum Tab: Hashable { case transcript, summary, topics, questions, insights }
    @State private var selected: Tab = .transcript
    @State private var lastConnectedID: String?
    
    var body: some View {
        TabView(selection: $selected) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    progressCard
                    transcriptSection
                }
                .padding(8)
            }
            .tag(Tab.transcript)
            .tabItem { Label("Transcript", systemImage: "text.quote") }
            
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    progressCard
                    summarySection
                }
                .padding(8)
            }
            .tag(Tab.summary)
            .tabItem { Label("Summary", systemImage: "doc.text") }
            
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    progressCard
                    topicsSection
                }
                .padding(8)
            }
            .tag(Tab.topics)
            .tabItem { Label("Topics", systemImage: "tag") }
            
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    progressCard
                    questionsSection
                }
                .padding(8)
            }
            .tag(Tab.questions)
            .tabItem { Label("Questions", systemImage: "questionmark.circle") }
            
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    progressCard
                    insightsSection
                }
                .padding(8)
            }
            .tag(Tab.insights)
            .tabItem { Label("Insights", systemImage: "lightbulb") }
        }
        .tint(.red)
        .onAppear {
            if let analysis = completedAnalysis {
                prefill(from: analysis)
            } else {
                connectIfNeeded(analysisID)
            }
        }
        .onChange(of: analysisID) { newID, _ in
            guard completedAnalysis == nil else { return }
            connectIfNeeded(newID)
        }
        .onDisappear {
            guard completedAnalysis == nil else { return }
            streamingViewModel.disconnectStreaming()
        }
    }
    
    private func connectIfNeeded(_ id: String) {
        guard !id.isEmpty else { return }
        if lastConnectedID != id {
            streamingViewModel.connectToAnalysis(id)
            lastConnectedID = id
        }
    }
    
    private func prefill(from analysis: VideoAnalysis) {
        streamingViewModel.overallProgress = 100
        streamingViewModel.currentStage = "Analysis completed"

        let chunks = analysis.chunks ?? []

        streamingViewModel.liveTranscript = chunks.compactMap { $0.transcript }.joined(separator: "\n\n")

        if let first = chunks.compactMap({ $0.summary }).first(where: { !$0.isEmpty }) {
            streamingViewModel.liveSummary = first
        } else {
            streamingViewModel.liveSummary =
                chunks.compactMap { $0.summary }.joined(separator: "\n\n")
        }

        streamingViewModel.liveTopics =
            chunks.flatMap { ($0.topics ?? []) }

        streamingViewModel.liveQuestions =
            chunks.flatMap { ($0.questions ?? []) }

        streamingViewModel.liveInsights =
            chunks.flatMap { ($0.keyInsights ?? []) }
    }
    
    private var progressCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Analysis Progress").font(.subheadline)
                    Spacer()
                    Text("\(streamingViewModel.overallProgress)%")
                        .font(.headline)
                        .monospacedDigit()
                }
                ProgressView(value: Double(streamingViewModel.overallProgress) / 100.0)
                    .tint(.orange)
                Text(streamingViewModel.currentStage.isEmpty ? "Starting analysis…" : streamingViewModel.currentStage)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(9)
        }
    }
    
    private var transcriptSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Transcript")
                .font(.title3)
                .bold()
                .frame(maxWidth: .infinity)
            if streamingViewModel.liveTranscript.isEmpty {
                TypingText("Listening and transcribing…")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .shimmer()
                    .frame(maxWidth: .infinity)
            } else {
                Text(streamingViewModel.liveTranscript)
                    .font(.body)
                    .textSelection(.enabled)
            }
        }
    }
    
    private var summarySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Summary")
                .font(.title3)
                .bold()
                .frame(maxWidth: .infinity)
            if streamingViewModel.liveSummary.isEmpty {
                TypingText("Summarizing key ideas…")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .shimmer()
            } else {
                Text(streamingViewModel.liveSummary)
                    .font(.body)
                    .textSelection(.enabled)
            }
        }
    }
    
    private var topicsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Topics")
                .font(.title3)
                .bold()
                .frame(maxWidth: .infinity)
            if streamingViewModel.liveTopics.isEmpty {
                TypingText("Detecting topics…")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .shimmer()
            } else {
                ForEach(streamingViewModel.liveTopics, id: \.id) { t in
                    HStack(spacing: 8) {
                        Image(systemName: "tag.fill").foregroundStyle(.green)
                        Text(t.title).font(.body)
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }
    
    private var questionsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Questions")
                .font(.title3)
                .bold()
                .frame(maxWidth: .infinity)
            if streamingViewModel.liveQuestions.isEmpty {
                TypingText("Generating practice questions…")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .shimmer()
            } else {
                ForEach(streamingViewModel.liveQuestions, id: \.id) { q in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            Image(systemName: "questionmark.circle.fill").foregroundStyle(.red)
                            Text(q.question).font(.body)
                        }
                        if !q.answer.isEmpty {
                            Text(q.answer)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .padding(.leading, 26)
                        }
                    }
                    .padding(.vertical, 6)
                }
            }
        }
    }
    
    private var insightsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Insights")
                .font(.title3)
                .bold()
                .frame(maxWidth: .infinity)
            if streamingViewModel.liveInsights.isEmpty {
                TypingText("Surfacing insights…")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .shimmer()
            } else {
                ForEach(streamingViewModel.liveInsights, id: \.id) { ins in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "lightbulb.fill").foregroundStyle(.orange)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(ins.insight).font(.body)
                            if !ins.explanation.isEmpty {
                                Text(ins.explanation).font(.callout).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }
}

#Preview {
//    LiveStreamingView(
//        videoAnalysisViewModel: VideoAnalysisViewModel(),
//        analysisID: "test-analysis-id"
//    )
}
