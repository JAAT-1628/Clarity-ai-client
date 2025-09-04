//
// AnalysisEnums.swift
// Clarity-ai
//
// Created by Riptik Jhajhria on 18/09/25.
//

import SwiftUI

enum AnalysisStatus: String, Codable, CaseIterable {
    case pending = "ANALYSIS_STATUS_PENDING"
    case processing = "ANALYSIS_STATUS_PROCESSING"
    case streaming = "ANALYSIS_STATUS_STREAMING"
    case completed = "ANALYSIS_STATUS_COMPLETED"
    case failed = "ANALYSIS_STATUS_FAILED"
    case cancelled = "ANALYSIS_STATUS_CANCELLED"
    
    var displayName: String {
        switch self {
        case .pending: return "Pending"
        case .processing: return "Processing"
        case .streaming: return "Streaming"
        case .completed: return "Completed"
        case .failed: return "Failed"
        case .cancelled: return "Cancelled"
        }
    }
    
    var isActive: Bool {
        return self == .processing || self == .streaming
    }
    
    var isFinished: Bool {
        return self == .completed || self == .failed || self == .cancelled
    }
    
    var canCancel: Bool {
        return self == .pending || self == .processing || self == .streaming
    }
    
    var emoji: String {
        switch self {
        case .pending: return "⏳"
        case .processing: return "⚙️"
        case .streaming: return "📡"
        case .completed: return "✅"
        case .failed: return "❌"
        case .cancelled: return "🚫"
        }
    }
    
    var color: Color {
        switch self {
        case .pending: return .yellow
        case .processing: return .orange
        case .streaming: return .purple
        case .completed: return .green
        case .failed: return .red
        case .cancelled: return .gray
        }
    }
}

enum ChunkStatus: String, Codable, CaseIterable {
    case pending = "pending"
    case extractingAudio = "extracting_audio"
    case transcribing = "transcribing"
    case analyzing = "analyzing"
    case completed = "completed"
    case failed = "failed"
    
    var displayName: String {
        switch self {
        case .pending: return "Pending"
        case .extractingAudio: return "Extracting Audio"
        case .transcribing: return "Transcribing"
        case .analyzing: return "Analyzing"
        case .completed: return "Completed"
        case .failed: return "Failed"
        }
    }
    
    var isActive: Bool {
        return self == .extractingAudio || self == .transcribing || self == .analyzing
    }
    
    var isFinished: Bool {
        return self == .completed || self == .failed
    }
    
    var emoji: String {
        switch self {
        case .pending: return "⏳"
        case .extractingAudio: return "🎵"
        case .transcribing: return "📝"
        case .analyzing: return "🧠"
        case .completed: return "✅"
        case .failed: return "❌"
        }
    }
}

enum AIProvider: String, Codable, CaseIterable, Hashable {
    case free = "FREE"
    case openai = "OPENAI"
    case claude = "CLAUDE"
    case gemini = "GEMINI"
    
    var displayName: String {
        switch self {
        case .free: return "Free (Groq)"
        case .openai: return "OpenAI GPT"
        case .claude: return "Anthropic Claude"
        case .gemini: return "Google Gemini"
        }
    }
    
    var requiresPremium: Bool {
        switch self {
        case .free: return false
        case .openai, .claude, .gemini: return true
        }
    }
    
    var requiredPlan: UserPlan {
        switch self {
        case .free: return .free
        case .openai: return .premium
        case .claude: return .premium
        case .gemini: return .pro
        }
    }
    
    var icon: Image {
        switch self {
        case .free: return Image("groq")
        case .openai: return Image("gpt")
        case .claude: return Image("claude")
        case .gemini: return Image("gemini")
        }
    }
    
    var color: Color {
        switch self {
        case .free: return .orange
        case .openai: return .green
        case .claude: return .purple
        case .gemini: return .blue
        }
    }
}

enum TopicDifficulty: String, Codable, CaseIterable {
    case beginner = "beginner"
    case intermediate = "intermediate"
    case advanced = "advanced"
    case expert = "expert"
    
    var displayName: String {
        switch self {
        case .beginner: return "Beginner"
        case .intermediate: return "Intermediate"
        case .advanced: return "Advanced"
        case .expert: return "Expert"
        }
    }
    
    var color: Color {
        switch self {
        case .beginner: return .green
        case .intermediate: return .yellow
        case .advanced: return .orange
        case .expert: return .red
        }
    }
    
    var emoji: String {
        switch self {
        case .beginner: return "🟢"
        case .intermediate: return "🟡"
        case .advanced: return "🟠"
        case .expert: return "🔴"
        }
    }
}

enum QuestionDifficulty: String, Codable, CaseIterable {
    case easy = "easy"
    case medium = "medium"
    case hard = "hard"
    
    var displayName: String {
        switch self {
        case .easy: return "Easy"
        case .medium: return "Medium"
        case .hard: return "Hard"
        }
    }
    
    var color: String {
        switch self {
        case .easy: return "green"
        case .medium: return "yellow"
        case .hard: return "red"
        }
    }
    
    var emoji: String {
        switch self {
        case .easy: return "🟢"
        case .medium: return "🟡"
        case .hard: return "🔴"
        }
    }
}

enum QuestionType: String, Codable, CaseIterable {
    case multipleChoice = "multiple_choice"
    case trueFalse = "true_false"
    case shortAnswer = "short_answer"
    case essay = "essay"
    case coding = "coding"
    
    var displayName: String {
        switch self {
        case .multipleChoice: return "Multiple Choice"
        case .trueFalse: return "True/False"
        case .shortAnswer: return "Short Answer"
        case .essay: return "Essay"
        case .coding: return "Coding"
        }
    }
    
    var emoji: String {
        switch self {
        case .multipleChoice: return "🔀"
        case .trueFalse: return "✅"
        case .shortAnswer: return "✏️"
        case .essay: return "📝"
        case .coding: return "💻"
        }
    }
}

enum InsightType: String, Codable, CaseIterable {
    case keyConcept = "key_concept"
    case importantFormula = "important_formula"
    case practicalTip = "practical_tip"
    case commonMistake = "common_mistake"
    case bestPractice = "best_practice"
    
    var displayName: String {
        switch self {
        case .keyConcept: return "Key Concept"
        case .importantFormula: return "Important Formula"
        case .practicalTip: return "Practical Tip"
        case .commonMistake: return "Common Mistake"
        case .bestPractice: return "Best Practice"
        }
    }
    
    var emoji: String {
        switch self {
        case .keyConcept: return "💡"
        case .importantFormula: return "🧮"
        case .practicalTip: return "💡"
        case .commonMistake: return "⚠️"
        case .bestPractice: return "⭐"
        }
    }
    
    var color: String {
        switch self {
        case .keyConcept: return "blue"
        case .importantFormula: return "purple"
        case .practicalTip: return "green"
        case .commonMistake: return "red"
        case .bestPractice: return "gold"
        }
    }
}

