//
//  AudioRecordingView.swift
//  Clarity-ai
//
//  Created by Riptik Jhajhria on 13/10/25.
//

import SwiftUI

struct AudioRecordingView: View {
    @ObservedObject var audioRecorder: AudioRecorderManager
    let onStop: () -> Void
    let onCancel: () -> Void
    
    var body: some View {
        VStack(spacing: 20) {
            HStack(spacing: 4) {
                ForEach(0..<20, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(.orange.gradient)
                        .frame(width: 3, height: waveformHeight(for: index))
                        .animation(.easeInOut(duration: 0.3).repeatForever(autoreverses: true), value: audioRecorder.audioLevel)
                }
            }
            .frame(height: 60)
            
            Text(formatTime(audioRecorder.recordingTime))
                .font(.title2.monospacedDigit())
                .fontWeight(.semibold)
                .foregroundStyle(.orange)
            
            Text("Recording...")
                .font(.caption)
                .foregroundStyle(.secondary)
            
            HStack(spacing: 40) {
                Button {
                    onCancel()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 50))
                        .foregroundStyle(.red)
                }
                
                Button {
                    onStop()
                } label: {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 50))
                        .foregroundStyle(.green)
                }
            }
        }
        .padding(32)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24))
    }
    
    private func waveformHeight(for index: Int) -> CGFloat {
        let normalizedLevel = CGFloat((audioRecorder.audioLevel + 80) / 80)
        let randomFactor = CGFloat.random(in: 0.5...1.0)
        return max(4, min(60, normalizedLevel * 60 * randomFactor))
    }
    
    private func formatTime(_ time: TimeInterval) -> String {
        let minutes = Int(time) / 60
        let seconds = Int(time) % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
}
