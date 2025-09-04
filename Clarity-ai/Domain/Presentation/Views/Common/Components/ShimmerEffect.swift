//
//  ShimmerEffect.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 21/09/25.
//

import SwiftUI

struct TypingText: View {
    let text: String
    @State private var count: Int = 0
    @State private var showCaret: Bool = true
    
    init(_ text: String) { self.text = text }
    
    var body: some View {
        let visible = String(text.prefix(count))
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(visible)
            Rectangle()
                .fill(.secondary.opacity(showCaret ? 0.9 : 0.2))
                .frame(width: 6, height: 18)
                .cornerRadius(1)
                .offset(y: 2)
        }
        .monospaced()
        .onAppear {
            withAnimation(.easeInOut(duration: 0.7).repeatForever()) {
                showCaret.toggle()
            }
            Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { t in
                count = min(count + 1, text.count)
                if count == text.count { t.invalidate() }
            }
        }
    }
}

struct Shimmer: ViewModifier {
    @State private var phase: CGFloat = -1
    func body(content: Content) -> some View {
        content.overlay {
            LinearGradient(
                colors: [.clear, .white.opacity(0.35), .clear],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            .rotationEffect(.degrees(20))
            .offset(x: phase * 200)
            .mask(content)
            .allowsHitTesting(false)
        }
        .onAppear {
            withAnimation(.linear(duration: 1.2).repeatForever(autoreverses: false)) {
                phase = 1.5
            }
        }
    }
}

extension View {
    func shimmer() -> some View { modifier(Shimmer()) }
}

