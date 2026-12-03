import SwiftUI

/// Sync mode (6.13), a sheet as tall as its content over the metronome screen: its own header,
/// then the two tap pads, the Tempo and Offset steppers, the count-in and the mix, and the playback
/// card at the bottom. The same stopped and playing. Where the content does not fit, the pads
/// shrink and the card is the compact one; when even the pads' least height does not fit, the part
/// between the header and the card scrolls.
struct SyncModeView: View {
    @Environment(MetronomeModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The tempo or the offset typed in place.
    @State private var editors = InlineEditors()
    /// How much of the sheet's content the keyboard covers while a value is typed.
    @State private var keyboardHeight: CGFloat = 0

    /// The bottom of the parts, scrolled to while a value is typed.
    private enum Part: Hashable {
        case end
    }

    var body: some View {
        GeometryReader { proxy in
            // The keyboard's frame reaches the screen's bottom edge, under the home indicator.
            let covered = max(0, keyboardHeight - proxy.safeAreaInsets.bottom)
            let layout = SyncModeLayout(
                width: proxy.size.width,
                height: proxy.size.height,
                hasBottomInset: proxy.safeAreaInsets.bottom > 0,
                keyboardHeight: editors.isTyping ? covered : 0
            )
            VStack(spacing: 0) {
                SyncModeHeader()
                    .frame(height: SyncModeLayout.headerHeight - SyncModeLayout.headerTopGap)
                    .padding(.top, SyncModeLayout.headerTopGap)
                // A scroll view only where the parts do not fit, so that elsewhere none can delay or
                // claim a touch on a pad.
                if layout.scrollOverflow > 0 {
                    ScrollViewReader { scroller in
                        ScrollView {
                            VStack(spacing: 0) {
                                parts(layout)
                                // The keyboard's room the pads could not give, scrolled to the
                                // bottom, puts the steppers just above it.
                                Color.clear
                                    .frame(height: layout.keyboardOverflow)
                                    .id(Part.end)
                            }
                        }
                        .onChange(of: editors.open, initial: true) { _, open in
                            reveal(open, with: scroller)
                        }
                        // The keyboard's height arrives after the field opens.
                        .onChange(of: layout.keyboardOverflow) {
                            reveal(editors.open, with: scroller)
                        }
                    }
                } else {
                    // Height past the pads' full height stays above the card.
                    parts(layout)
                        .frame(maxHeight: .infinity, alignment: .top)
                }
                Group {
                    switch shownCard(layout) {
                    case .full: FullPlaybackCard()
                    case .compact: PlaybackCard()
                    }
                }
                .padding(.top, SyncModeLayout.cardTopGap)
            }
            .padding(.horizontal, layout.sideMargin)
            .padding(.bottom, layout.bottomPadding)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: layout.padHeight)
            // As tall as the content; the detent's height leaves out the bottom safe area. Where
            // that is taller than the screen allows, the sheet is the large sheet and the layout
            // fits in it.
            .presentationDetents([.height(layout.fittedHeight)])
        }
        // The keyboard covers the parts below the steppers; the pads make room above it instead
        // of the whole sheet moving up.
        .ignoresSafeArea(.keyboard)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { note in
            let frame = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect
            keyboardHeight = frame?.height ?? 0
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            keyboardHeight = 0
        }
        .environment(editors)
        // `Done` has set a value being typed by now; any other close drops it with the rest.
        .onDisappear { editors.discard() }
        .preferredColorScheme(.dark)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(Theme.sheetRadius)
        // Surface, as the other sheets have; the parts sit on surface raised to stand out on it.
        .presentationBackground(Theme.surface)
    }

    /// The layout's card, or in a debug build the compact one where the screenshot scene asks for it.
    private func shownCard(_ layout: SyncModeLayout) -> SyncModeLayout.Card {
        #if DEBUG
        if ScreenshotScene.current == .trackSyncCompact { return .compact }
        #endif
        return layout.card
    }

    /// Scrolls the stepper being typed in, Tempo or Offset, into view once it is laid out.
    private func reveal(_ open: InlineEditors.Part?, with scroller: ScrollViewProxy) {
        guard open == .tempo || open == .offset else { return }
        Task { @MainActor in
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                scroller.scrollTo(Part.end, anchor: .bottom)
            }
        }
    }

    /// Everything between the header and the playback card.
    private func parts(_ layout: SyncModeLayout) -> some View {
        VStack(spacing: 0) {
            TapPads(showsHandIcon: layout.showsHandIcon)
                .frame(height: layout.padHeight)
                .padding(.top, SyncModeLayout.padTopGap)
            SyncSteppers()
                .padding(.top, SyncModeLayout.padGap)
            CountInRow()
                .padding(.top, SyncModeLayout.countInTopGap)
            MixRow()
                .padding(.top, SyncModeLayout.mixTopGap)
        }
    }
}

/// The sheet's title row, set as the other sheets set theirs: `Sync` with the file name 2 pt
/// below it at the left, and `Done` at the right, which saves the song's changes and closes.
private struct SyncModeHeader: View {
    @Environment(MetronomeModel.self) private var model
    @Environment(InlineEditors.self) private var editors: InlineEditors?

    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Sync")
                    .textStyle(.sheetTitle)
                    .foregroundStyle(Theme.dialWhite)
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                Text(model.loadedTrack?.fileName ?? "")
                    .textStyle(.subtitle)
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                // A tempo or offset being typed is set first, so that Done can save it.
                editors?.close()
                model.finishSyncMode()
            } label: {
                Text("Done")
                    .textStyle(.doneButton)
                    .foregroundStyle(Theme.amber)
                    // The text sits at the right edge; the touch area is at least 44 × 44.
                    .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Done")
            .accessibilityHint(model.hasSyncModeChangesToSave ? "Saves the song" : "")
        }
    }
}

/// Tap tempo above the Tempo stepper and Tap on beat 1 above the Offset stepper, 10 pt apart and
/// sharing the width equally, as the steppers do.
private struct TapPads: View {
    let showsHandIcon: Bool

    var body: some View {
        HStack(spacing: 10) {
            TapTempoPad(showsHandIcon: showsHandIcon)
            TapOnBeat1Pad(showsHandIcon: showsHandIcon)
        }
    }
}

/// Sets the song's tempo by the plain tap tempo's rules (7.11). Works stopped and playing and is
/// never dimmed. While a series is open, from a tap until it would start over two seconds later,
/// the title reads `Tap again`.
private struct TapTempoPad: View {
    @Environment(MetronomeModel.self) private var model
    @Environment(InlineEditors.self) private var editors: InlineEditors?
    let showsHandIcon: Bool

    @State private var series = TapTempoSeries()

    var body: some View {
        SyncTapPad(pad: .tapTempo, showsHandIcon: showsHandIcon, onTouch: tap) {
            TapTempoLabels(isTapping: series.isTapping) { TapPadTitle(text: $0) }
        }
        .accessibilityRepresentation {
            Button("Tap tempo", action: tap)
        }
        .endsTapTempoSeries($series)
    }

    private func tap() {
        editors?.commitTyping()
        model.syncTapTempo(at: ProcessInfo.processInfo.systemUptime)
        series.tapped()
    }
}

/// Sets the offset from the place being heard (7.11). It works only while the file itself plays;
/// otherwise it is dimmed and a touch does nothing.
private struct TapOnBeat1Pad: View {
    @Environment(MetronomeModel.self) private var model
    @Environment(InlineEditors.self) private var editors: InlineEditors?
    let showsHandIcon: Bool

    var body: some View {
        // Whether the file has started is read from the engine and not observed, so it is read
        // again while playing. The timeline stays in place, so a touch survives Start and Stop.
        TimelineView(.animation(minimumInterval: 0.1, paused: !model.isPlaying)) { _ in pad }
    }

    private var pad: some View {
        // Read at most every 0.1 s, so it only dims the pad. A touch always goes to the model,
        // which takes it only when it can count, so none is lost as the file starts.
        let canTap = model.canTapDownbeat
        return SyncTapPad(pad: .tapOnBeat1, showsHandIcon: showsHandIcon, onTouch: tap) {
            TapPadTitle(text: "Tap on beat 1")
        }
        // A button for VoiceOver, dimmed when a tap cannot count.
        .accessibilityRepresentation {
            Button("Tap on beat 1", action: tap)
                .disabled(!canTap)
        }
        .opacity(canTap ? 1 : 0.4)
    }

    /// An offset being typed is set first, as − / + set it, and the tap then acts on it.
    private func tap() {
        editors?.commitTyping()
        model.tapDownbeat()
    }
}

/// One tap pad: the amber tint fill, a 1.5 pt amber outline and 24 pt corners, with the hand icon
/// and the title centred 8 pt apart, or the title alone on a short pad. A touch counts when the
/// finger comes down, so a slide or the lift adds nothing. While the click plays the pad pulses
/// as a playing stage mode tile does, on the beats `pad` flashes on (`SyncPad`).
private struct SyncTapPad<Title: View>: View {
    @Environment(MetronomeModel.self) private var model
    let pad: SyncPad
    let showsHandIcon: Bool
    let onTouch: () -> Void
    @ViewBuilder let title: Title

    /// True while a finger is down; back to false when the touch ends or is cancelled.
    @GestureState private var isPressed = false
    /// Counts the flashes, so that each one replays the flash.
    @State private var flashes = 0

    private static var cornerRadius: CGFloat { Theme.cardRadius }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
        VStack(spacing: 8) {
            if showsHandIcon {
                Image(systemName: "hand.tap")
                    .textStyle(.padSymbol)
                    .foregroundStyle(Theme.amber)
            }
            title
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Stage mode's beat pulse: Tap on beat 1 with an accented beat's wash, Tap tempo with a
        // plain beat's, beat 1 included; no glow between flashes.
        .modifier(BeatPulseWash(
            shape: shape, fill: Theme.amberTint, isOn: model.isPlaying, trigger: flashes,
            isStrong: pad == .tapOnBeat1, restingGlow: 0
        ))
        .overlay(shape.strokeBorder(Theme.amber, lineWidth: 1.5))
        .contentShape(shape)
        .gesture(
            DragGesture(minimumDistance: 0)
                .updating($isPressed) { _, pressed, _ in pressed = true }
        )
        .onChange(of: isPressed) { _, pressed in
            if pressed { onTouch() }
        }
        // The beat that sounded, as the tiles and the haptic take it.
        .onChange(of: model.lastBeat) { _, beat in
            guard let beat, pad.flashes(onBeat: beat.beat, canTapDownbeat: model.canTapDownbeat) else { return }
            flashes += 1
        }
    }
}

/// A pad's title: 20 pt heavy dial white on one line, scaled down when the pad is too narrow for it.
private struct TapPadTitle: View {
    let text: String

    var body: some View {
        Text(text)
            .textStyle(.padTitle)
            .foregroundStyle(Theme.dialWhite)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }
}
