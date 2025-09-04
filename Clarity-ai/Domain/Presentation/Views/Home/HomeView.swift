//
// HomeView.swift
// ClarityAI
//

import SwiftUI

struct HomeView: View {
    @StateObject private var videoAnalysisViewModel = VideoAnalysisViewModel()
    @State private var showNewProjectPage = false
    @State private var currentLearningSpace = "Home"
    @State private var showUpgradeSheet = false
    @State private var selectedProviderForUpgrade: AIProvider?
    @State private var pushCompletedAnalysis: VideoAnalysis?
    
    @Binding var selectedTab: Int
    
    var body: some View {
        NavigationStack {
            Group {
                if showNewProjectPage {
                    newProjectPage
                } else {
                    existingHomePage
                }
            }
            .navigationTitle(currentLearningSpace)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Image(systemName: "brain.head.profile")
                        .font(.title2)
                        .foregroundColor(.orange)
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    if showNewProjectPage {
                        Button {
                            withAnimation(.easeInOut(duration: 0.3)) {
                                showNewProjectPage = false
                                clearForm()
                            }
                        } label: {
                            Image(systemName: "xmark")
                                .font(.title2)
                                .foregroundColor(.orange)
                        }
                    } else {
                        Button {
                            handlePlusButtonTap()
                        } label: {
                            Image(systemName: "plus")
                                .font(.title2)
                                .foregroundColor(.orange)
                        }
                    }
                }
            }
            .alert("Error", isPresented: .constant(videoAnalysisViewModel.errorMessage != nil)) {
                Button("OK") {
                    videoAnalysisViewModel.clearMessages()
                }
            } message: {
                Text(videoAnalysisViewModel.errorMessage ?? "")
            }
            .fullScreenCover(item: $pushCompletedAnalysis) { completed in
                NavigationStack {
                    CompletedAnalysisPage(
                        analysis: completed,
                        videoAnalysisViewModel: videoAnalysisViewModel
                    )
                }
            }
        }
    }
    
    private var existingHomePage: some View {
        ScrollView {
            VStack(spacing: 24) {
                dailyUsageChart
                recentAnalysesSection
            }
            .padding(.horizontal, 20)
            .padding(.top, 10)
        }
        .refreshable {
            await refreshData()
        }
    }
    
    private var newProjectPage: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 24) {
                    VStack(spacing: 16) {
                        Image("analysis")
                            .resizable()
                            .frame(width: 60, height: 60)
                            .foregroundStyle(.orange)

                        VStack(spacing: 4) {
                            Text("New Learning Space")
                                .font(.title2)
                                .fontWeight(.semibold)
                            Text("Create a project to organize your analysis")
                                .font(.body)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                    }

                    videoAnalysisForm

                    if videoAnalysisViewModel.isAnalyzing {
                        Divider().padding(.vertical, 10)
                        liveStreamingSection
                            .id("streamAnchor")
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
            }
            .onChange(of: videoAnalysisViewModel.currentAnalysisID) { newID, _ in
                guard newID != nil else { return }
                withAnimation(.easeInOut(duration: 0.35)) {
                    proxy.scrollTo("streamAnchor", anchor: .top)
                }
            }
            .onChange(of: videoAnalysisViewModel.analysisStatus) { status, _ in
                if status.isActive {
                    withAnimation(.easeInOut(duration: 0.35)) {
                        proxy.scrollTo("streamAnchor", anchor: .top)
                    }
                }
            }
        }
        .toolbar(.hidden, for: .tabBar)
    }

    
    private var dailyUsageChart: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "chart.bar.fill")
                        .font(.title2)
                        .foregroundStyle(.blue)
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Daily Usage")
                            .font(.headline)
                            .fontWeight(.semibold)
                        Text(videoAnalysisViewModel.analysisLimits.planName)
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                    
                    Spacer()
                    
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("\(videoAnalysisViewModel.getRemainingAnalyses())")
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundStyle(.green)
                        Text("remaining")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Today's Usage")
                            .font(.subheadline)
                            .fontWeight(.medium)
                        Spacer()
                        Text("\(videoAnalysisViewModel.dailyUsageCount)/\(videoAnalysisViewModel.analysisLimits.dailyLimit)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    
                    ProgressView(value: Double(videoAnalysisViewModel.dailyUsageCount),
                                 total: Double(videoAnalysisViewModel.analysisLimits.dailyLimit))
                    .progressViewStyle(LinearProgressViewStyle(tint: .blue))
                }
                
                HStack(spacing: 20) {
                    StatItem(
                        title: "Active",
                        value: "\(videoAnalysisViewModel.activeAnalysesCount)",
                        color: .orange
                    )
                    
                    StatItem(
                        title: "Completed",
                        value: "\(videoAnalysisViewModel.allAnalysis.filter { $0.analysisStatus == .completed }.count)",
                        color: .green
                    )
                    
                    StatItem(
                        title: "Total",
                        value: "\(videoAnalysisViewModel.allAnalysis.count)",
                        color: .blue
                    )
                    
                    Spacer()
                }
            }
            .padding(20)
        }
    }
    
    private var videoAnalysisForm: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Image("aiVideo")
                        .resizable()
                        .frame(width: 35, height: 35)
                        .scaledToFit()
                        .foregroundStyle(.orange)
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Video Analysis")
                            .font(.headline)
                            .fontWeight(.semibold)
                        Text("Analyze your video with AI")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    
                    Spacer()
                }
                
                VStack(spacing: 16) {
                    GlassTextField(
                        title: "Video URL",
                        text: $videoAnalysisViewModel.videoURL,
                        placeholder: "https://youtube.com/watch?v=...",
                        showText: .constant(false),
                        keyboardType: .URL,
                        textContentType: .URL,
                        leadingIcon: "link"
                    )
                    .onChange(of: videoAnalysisViewModel.videoURL) {
                        videoAnalysisViewModel.validateVideoURL()
                    }
                    
                    if let validationMessage = videoAnalysisViewModel.urlValidationMessage {
                        HStack(spacing: 8) {
                            Image(systemName: validationMessage.contains("✅") ? "checkmark.circle" : "exclamationmark.circle")
                                .font(.caption)
                                .foregroundStyle(validationMessage.contains("✅") ? .green : .orange)
                            Text(validationMessage)
                                .font(.caption)
                                .foregroundStyle(validationMessage.contains("✅") ? .green : .orange)
                            Spacer()
                        }
                    }
                    
                    GlassTextField(
                        title: "Video Title",
                        text: $videoAnalysisViewModel.videoTitle,
                        placeholder: "Advance IOS Development {}",
                        showText: .constant(false),
                        leadingIcon: "textformat"
                    )
                    
                    VStack(alignment: .leading, spacing: 8) {
                        Text("AI Provider")
                            .font(.subheadline)
                            .fontWeight(.medium)
                        
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(AIProvider.allCases, id: \.self) { provider in
                                    AIProviderCard(
                                        provider: provider,
                                        isSelected: videoAnalysisViewModel.selectedAIProvider == provider,
                                        isEnabled: videoAnalysisViewModel.canUseAIProvider(provider)) {
                                            if videoAnalysisViewModel.canUseAIProvider(provider) {
                                                videoAnalysisViewModel.selectedAIProvider = provider
                                            } else {
                                                selectedProviderForUpgrade = provider
                                                showUpgradeSheet = true
                                            }
                                        }
                                }
                            }
                            .padding(.horizontal, 4)
                        }
                    }
                    
                    GlassButton(
                        title: videoAnalysisViewModel.analysisButtonTitle,
                        action: {
                            Task {
                                await videoAnalysisViewModel.startVideoAnalysis()
                            }
                        },
                        style: .primary,
                        isLoading: videoAnalysisViewModel.isAnalyzing || videoAnalysisViewModel.isLoading,
                        isDisabled: !videoAnalysisViewModel.canStartAnalysis,
                        leadingIcon: videoAnalysisViewModel.isAnalyzing ? nil : "play.circle.fill"
                    )
                }
            }
            .padding(20)
        }
    }
    
    private var liveStreamingSection: some View {
        VStack(spacing: 16) {
            HStack {
                Image(systemName: "dot.radiowaves.left.and.right")
                    .font(.title2)
                    .foregroundStyle(.green)
                    .symbolEffect(.pulse)
                
                Text("Analysing video..")
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Spacer()
                
                Button("Cancel") {
                    videoAnalysisViewModel.cancelAnalysis()
                }
                .font(.caption)
                .foregroundStyle(.red)
            }
            
            if let id = videoAnalysisViewModel.currentAnalysisID, !id.isEmpty {
                GeometryReader { proxy in
                    LiveStreamingView(
                        videoAnalysisViewModel: videoAnalysisViewModel,
                        analysisID: id,
                        completedAnalysis: pushCompletedAnalysis
                    )
                    .frame(maxWidth: .infinity,
                           minHeight: proxy.size.height * 0.9)
                    .ignoresSafeArea(edges: .bottom)
                }
                .frame(height: 600)
            } else {
                GlassCard {
                    HStack(spacing: 8) {
                        ProgressView().tint(.orange)
                        Text("Starting analysis…")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                    .padding()
                }
            }
        }
    }

    private var recentAnalysesSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Recent Analyses")
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Spacer()
                
                if !videoAnalysisViewModel.allAnalysis.isEmpty {
                    Button("View All") {
                        selectedTab = 3
                    }
                    .font(.caption)
                    .foregroundStyle(.orange)
                }
            }
            
            if videoAnalysisViewModel.allAnalysis.isEmpty {
                emptyAnalysesCard
            } else {
                ForEach(Array(videoAnalysisViewModel.allAnalysis.prefix(3)), id: \.id) { analysis in
                    Button {
                        Task {
                            if let loaded = await videoAnalysisViewModel.getCompleteAnalysisSafely(id: analysis.id) {
                                pushCompletedAnalysis = loaded
                            }
                        }
                    } label: {
                        AnalysisCard(analysis: analysis)
                    }
                }
            }
        }
        .task {
            await videoAnalysisViewModel.getAllAnalysis()
        }
    }
    
    private var emptyAnalysesCard: some View {
        GlassCard {
            VStack(spacing: 16) {
                Image(systemName: "plus.circle")
                    .font(.system(size: 50))
                    .foregroundStyle(.orange)
                
                VStack(spacing: 8) {
                    Text("No analyses yet")
                        .font(.headline)
                        .fontWeight(.semibold)
                    
                    Text("Tap the + button above to start your first video analysis")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(40)
        }
    }
    
    private func handlePlusButtonTap() {
        if videoAnalysisViewModel.hasFormData() {
            Task {
                await videoAnalysisViewModel.saveCurrentAnalysis()
            }
        }
        
        withAnimation(.easeInOut(duration: 0.3)) {
            showNewProjectPage = true
            currentLearningSpace = "New Learning Space"
        }
    }
    
    private func clearForm() {
        videoAnalysisViewModel.clearForm()
        currentLearningSpace = "Home"
    }
    
    private func refreshData() async {
        await videoAnalysisViewModel.loadAllAnalysis()
    }
}

#Preview {
    HomeView(selectedTab: .constant(1))
}

extension VideoAnalysisViewModel {
    func getCompleteAnalysisSafely(id: String) async -> VideoAnalysis? {
        await loadCompleteAnalysis(id: id)       
        return await MainActor.run { self.currentAnalysis }
    }
}
