import SwiftUI

/// Metronome content's Start / Stop pill (6.7): 68 pt tall, taking the width it is given.
struct StartStopButton: View {
    @Environment(MetronomeModel.self) private var model

    var body: some View {
        let isPlaying = model.isPlaying
        Button {
            model.togglePlayback()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isPlaying ? "stop.fill" : "play.fill")
                    .textStyle(.startSymbol)
                Text(isPlaying ? "Stop" : "Start")
                    .textStyle(.startButton)
            }
            .foregroundStyle(isPlaying ? Theme.amber : Theme.ink)
            .frame(maxWidth: .infinity)
            .frame(height: 68)
            .background(isPlaying ? Theme.surface : Theme.amber, in: Capsule())
            .overlay(Capsule().strokeBorder(Theme.amber, lineWidth: 1.5).opacity(isPlaying ? 1 : 0))
            .shadow(color: isPlaying ? .clear : Theme.amber.opacity(Theme.steadyGlow), radius: 20)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isPlaying ? "Stop" : "Start")
    }
}
