import SwiftUI

/// The dock's Metronome content (6.7): the readout with the Reset pill in the content row, above
/// the transport row of Previous, the Start / Stop pill and Next.
struct MetronomeContent: View {
    @Environment(MetronomeModel.self) private var model
    /// The dock's width, which the rows' widths follow.
    let dockWidth: CGFloat

    var body: some View {
        VStack(spacing: DockLayout.rowGap) {
            PlayReadoutView()
                .frame(height: DockLayout.contentRowHeight)
            transportRow
        }
    }

    /// Outside a setlist the places of Previous and Next stay empty, so the pill keeps its
    /// width and its place.
    private var transportRow: some View {
        let inSetlist = model.position != nil
        return HStack(spacing: DockLayout.transportGap) {
            if inSetlist {
                SongStepButton(symbol: "backward.end", label: "Previous song", isEnabled: model.canGoPrevious) {
                    model.goToPrevious()
                }
            } else {
                emptyPlace
            }
            StartStopButton()
                .frame(width: DockLayout.startStopWidth(dockWidth: dockWidth))
            if inSetlist {
                SongStepButton(symbol: "forward.end", label: "Next song", isEnabled: model.canGoNext) {
                    model.goToNext()
                }
            } else {
                emptyPlace
            }
        }
        .frame(height: DockLayout.transportHeight)
        .frame(maxWidth: .infinity)
    }

    private var emptyPlace: some View {
        Color.clear.frame(width: SongStepButton.size, height: SongStepButton.size)
    }
}

/// The elapsed time, 12 pt after it the bar count, and the Reset pill at the row's right end
/// (6.7, 7.13). The time and the bar are read as one element; their changes are not announced.
struct PlayReadoutView: View {
    @Environment(MetronomeModel.self) private var model

    var body: some View {
        // The time runs with the clock, which is not observed, so it is read again while playing.
        TimelineView(.animation(minimumInterval: 0.25, paused: !model.isPlaying)) { _ in
            readout(model.readout())
        }
    }

    private func readout(_ readout: PlayReadout) -> some View {
        HStack(spacing: 0) {
            HStack(spacing: DockLayout.readoutGap) {
                Text(readout.time)
                    .textStyle(.readoutTime)
                    .foregroundStyle(Theme.dialWhite)
                Text(readout.bar)
                    .textStyle(.readoutBar)
                    .foregroundStyle(Theme.muted)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.leading, DockLayout.readoutInset)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(readout.spoken)
            Spacer(minLength: 8)
            ResetPill(isAtStart: readout.isAtStart) { model.resetReadout() }
                .padding(.trailing, DockLayout.contentInset)
        }
        .frame(maxHeight: .infinity)
    }
}

/// Reset: a fully rounded pill on surface raised, 30 pt tall with a touch area 44 pt tall. At
/// `0:00` and `Bar 1` it is drawn at 40 % and does nothing.
private struct ResetPill: View {
    let isAtStart: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("Reset")
                .textStyle(.smallButton)
                .foregroundStyle(Theme.dialWhite)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 14)
                .frame(height: 30)
                .background(Theme.surfaceRaised, in: Capsule())
                .contentShape(Rectangle().inset(by: -7))
        }
        .buttonStyle(.plain)
        .opacity(isAtStart ? 0.4 : 1)
        .disabled(isAtStart)
    }
}
