import SwiftUI

/// One song's tile in stage mode (9.4): its number and the track mark or the track's time on the
/// top line, and the name with the tempo line or the beat dots at the bottom.
struct StageTileView: View {
    @Environment(MetronomeModel.self) private var model
    let tile: StageTile
    let tap: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
        VStack(alignment: .leading, spacing: 0) {
            topLine
                .frame(height: 18)
            Spacer(minLength: 0)
            Text(tile.song.name)
                .textStyle(.tileTitle)
                .foregroundStyle(Theme.dialWhite)
                .lineLimit(2)
                .truncationMode(.tail)
                .fixedSize(horizontal: false, vertical: true)
            bottomLine
                .padding(.top, 8)
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 16)
        // A two-line name makes the row 120 pt: 14 + 18 + two 24 pt lines + 8 + 18 + 14, the 18 pt lines fixed.
        .frame(maxWidth: .infinity, minHeight: 112, maxHeight: .infinity, alignment: .leading)
        .modifier(BeatPulseWash(
            shape: shape, fill: fill, isOn: isPlaying, trigger: model.lastBeat?.id,
            isStrong: model.lastBeat?.isAccented == true, restingGlow: BeatPulseWash.stageRestingGlow
        ))
        .overlay {
            if tile.mark != .none {
                shape.strokeBorder(Theme.amber, lineWidth: 1.5)
            }
        }
        .opacity(tile.isDimmed ? 0.4 : 1)
        .contentShape(shape)
        // Takes a hold, which the tap would otherwise take as a tap once released.
        .onLongPressGesture {}
        .rowTap(tap)
        .accessibilityLabel(tile.accessibilityLabel)
        .disabled(tile.isDimmed)
    }

    private var isPlaying: Bool { tile.mark == .playing }

    private var fill: Color {
        tile.mark == .none ? Theme.surface : Theme.amberTint
    }

    private var topLine: some View {
        HStack(spacing: 8) {
            Text("\(tile.number)")
                .textStyle(.tileNumber)
                .foregroundStyle(tile.mark == .none ? Theme.mutedDim : Theme.amber)
            Spacer(minLength: 0)
            if isPlaying {
                // The track's time is read from the engine and not observed, so it is redrawn
                // while playing, as the progress bar is.
                TimelineView(.animation(minimumInterval: 0.1, paused: !model.isPlaying)) { _ in
                    playingMark
                }
            } else {
                trackMark
            }
        }
    }

    /// The track's time while a playable track plays, the countdown in the elapsed time's place
    /// while the count-in counts down; otherwise the track mark.
    @ViewBuilder
    private var playingMark: some View {
        if let time = model.stageTrackTime {
            HStack(spacing: 0) {
                // A slot as wide as the length's label, so the slash and the length stay put: the
                // time or the countdown at its right, just before the slash.
                Text(time.slotTemplate)
                    .hidden()
                    .overlay(alignment: .trailing) {
                        Text(time.elapsed)
                            .foregroundStyle(time.isCountdown ? Theme.amber : Theme.dialWhite)
                            .fixedSize()
                    }
                Text(" / " + time.length)
                    .foregroundStyle(Theme.dialWhite)
            }
            .textStyle(.tileTime)
            .lineLimit(1)
        } else {
            trackMark
        }
    }

    /// The library rows' music note, in muted, while the song's backing track will be used.
    @ViewBuilder
    private var trackMark: some View {
        if tile.showsTrackMark {
            Image(systemName: "music.note")
                .textStyle(.trackMark)
                .foregroundStyle(Theme.muted)
        }
    }

    @ViewBuilder
    private var bottomLine: some View {
        if isPlaying {
            StageBeatDotsView(
                beatsPerBar: model.settings.timeSignature.beatsPerBar,
                accents: model.settings.accents,
                currentBeat: model.currentBeat)
                .frame(height: 18)
        } else {
            Text(tile.song.detail)
                .textStyle(.rowDetail)
                .foregroundStyle(Theme.muted)
                .lineLimit(1)
                .frame(height: 18)
        }
    }
}

/// The playing tile's beat dots, in amber: the current beat solid, the others at 28 %. A dot lights
/// on its beat at once, without animation, Reduce Motion or not.
struct StageBeatDotsView: View {
    let beatsPerBar: Int
    let accents: Set<Int>
    let currentBeat: Int?

    var body: some View {
        GeometryReader { proxy in
            // Laid out only once there is a width, as the layout scales by it.
            if proxy.size.width > 0 {
                let layout = StageBeatDots.layout(
                    beatsPerBar: beatsPerBar, accents: accents, availableWidth: proxy.size.width)
                HStack(spacing: layout.gap) {
                    ForEach(Array(layout.diameters.enumerated()), id: \.offset) { index, diameter in
                        Circle()
                            .fill(Theme.amber)
                            .frame(width: diameter, height: diameter)
                            .opacity(currentBeat == index + 1 ? 1 : 0.28)
                    }
                }
                .frame(maxHeight: .infinity, alignment: .leading)
                .transaction { $0.animation = nil }
            }
        }
        .accessibilityHidden(true)
    }
}
