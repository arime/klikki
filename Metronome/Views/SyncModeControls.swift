import SwiftUI

/// The column the count-in and mix labels stand in, so their rows line up.
private let labelColumnWidth: CGFloat = 76

/// Tempo and Offset side by side, 10 pt apart, sharing the width equally. − and + repeat while
/// held; a change applies at once. The tempo is the song's, the one the dial shows. Tapping either
/// value types a new one in its place, and − or + while typing steps from the typed value. The time
/// signature stands 8 pt after Tempo's label, as plain text.
struct SyncSteppers: View {
    @Environment(MetronomeModel.self) private var model
    @Environment(InlineEditors.self) private var editors: InlineEditors?

    var body: some View {
        let bpm = model.settings.bpm
        let seconds = OffsetText.shown(model.trackSettings?.offset ?? 0)
        HStack(spacing: 10) {
            SyncStepper(
                label: "TEMPO", value: "\(bpm)", unit: nil,
                spokenName: "Tempo", spokenValue: "\(bpm) beats per minute",
                less: ("Slower", { nudgeBPM(by: -1) }),
                more: ("Faster", { nudgeBPM(by: 1) }),
                timeSignature: model.settings.timeSignature,
                typing: editors, typedPart: .tempo, typeLabel: "Type a tempo",
                typeValue: {
                    editors?.beginTempo(current: model.settings.bpm) { bpm in whileShown { model.setBPM(bpm) } }
                }
            )
            SyncStepper(
                label: "OFFSET", value: seconds, unit: "s",
                spokenName: "Offset", spokenValue: "\(seconds) seconds",
                less: ("Earlier", { nudgeOffset(by: -1) }),
                more: ("Later", { nudgeOffset(by: 1) }),
                typing: editors, typedPart: .offset, typeLabel: "Type an offset",
                typeValue: {
                    editors?.beginOffset(current: model.trackSettings?.offset ?? 0, range: model.offsetRange) { offset in
                        whileShown { model.setOffset(offset) }
                    }
                }
            )
        }
        .frame(height: SyncModeLayout.stepperHeight)
    }

    private func nudgeBPM(by delta: Int) {
        editors?.commitTyping()
        model.nudgeBPM(by: delta)
    }

    /// A typed value is set only while Sync mode is shown: a swipe down cancels it before the
    /// keyboard goes away, and the field's losing the keyboard then must not set what was typed.
    private func whileShown(_ set: () -> Void) {
        if model.isSyncModeShown { set() }
    }

    private func nudgeOffset(by steps: Int) {
        editors?.commitTyping()
        model.nudgeOffset(by: steps)
    }
}

/// A label and, 8 pt below it, a 52 pt surface-raised capsule holding −, the value and +, the
/// buttons on surface selected. The value is scaled down rather than cut when it is wider than
/// the room between the buttons. With `typeValue`, tapping the value types a new one in its place,
/// in the field `typing` holds while `typedPart` is open there, the unit staying 3 pt after it.
/// With `timeSignature`, it stands 8 pt after the label.
private struct SyncStepper: View {
    let label: String
    let value: String
    let unit: String?
    let spokenName: String
    let spokenValue: String
    let less: (label: String, step: () -> Void)
    let more: (label: String, step: () -> Void)
    var timeSignature: TimeSignature?
    var typing: InlineEditors?
    var typedPart: InlineEditors.Part?
    /// VoiceOver's action that does what tapping the value does.
    var typeLabel = ""
    var typeValue: (() -> Void)?

    /// The width the typed value and its unit take, and the room for them between − and +.
    @State private var typedWidth: CGFloat = 0
    @State private var typedRoom: CGFloat = 0

    private var typedScale: CGFloat {
        guard typedWidth > typedRoom, typedRoom > 0 else { return 1 }
        return max(typedRoom / typedWidth, 0.5)
    }

    private static let pillHeight = SyncModeLayout.stepperPillHeight
    private static let buttonSize: CGFloat = 40

    var body: some View {
        VStack(alignment: .leading, spacing: SyncModeLayout.stepperLabelGap) {
            HStack(spacing: 8) {
                SectionLabel(text: label, variant: .sync)
                    .lineLimit(1)
                if let timeSignature {
                    Text(timeSignature.rawValue)
                        .textStyle(.syncSignature)
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                        .accessibilityLabel("Time signature, \(timeSignature.rawValue)")
                }
            }
            .frame(
                height: SyncModeLayout.stepperHeight - SyncModeLayout.stepperLabelGap - Self.pillHeight,
                alignment: .leading
            )
            HStack(spacing: 0) {
                button("minus", less)
                if let typing, let typedPart, typing.open == typedPart {
                    typedValue(typing, part: typedPart)
                        .padding(.horizontal, 4)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    shownValue
                }
                button("plus", more)
            }
            .padding(6)
            .frame(height: Self.pillHeight)
            .background(Theme.surfaceRaised, in: Capsule())
        }
    }

    private var shownValue: some View {
        valueText
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .onTapGesture { typeValue?() }
            // Typing moves here from the other stepper with the keyboard staying up.
            .keepsKeyboardOnTap()
            .allowsHitTesting(typeValue != nil)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spokenName)
            .accessibilityValue(spokenValue)
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: more.step()
                case .decrement: less.step()
                @unknown default: break
                }
            }
            .accessibilityActions {
                if let typeValue { Button(typeLabel, action: typeValue) }
            }
    }

    /// The field in the value's place; a unit stays 3 pt after the field, which is then as wide as
    /// its text, so the two stand centred together as the value and its unit do. Wider than the
    /// room, they are scaled down together, down to half, as the value is.
    @ViewBuilder
    private func typedValue(_ typing: InlineEditors, part: InlineEditors.Part) -> some View {
        if let unit {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                InlineNumberField(editors: typing, part: part, font: TextStyle.syncValue.font, hugsText: true)
                unitText(unit)
            }
            .fixedSize()
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { typedWidth = $0 }
            .scaleEffect(typedScale)
            // No wider than the room, so the two steppers keep sharing the width equally.
            .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { typedRoom = $0 }
        } else {
            InlineNumberField(editors: typing, part: part, font: TextStyle.syncValue.font)
        }
    }

    private func unitText(_ unit: String) -> Text {
        Text(unit)
            .textStyle(.syncUnit)
            .foregroundStyle(Theme.amber)
    }

    private func button(_ symbol: String, _ action: (label: String, step: () -> Void)) -> some View {
        StepButton(
            symbol: symbol, label: action.label, size: Self.buttonSize, fill: Theme.surfaceSelected, symbolSize: 18,
            step: action.step
        )
    }

    /// One text, so the value and its unit scale down together; the unit stands 3 pt after the value.
    private var valueText: some View {
        var number = AttributedString(value)
        if unit != nil, let last = number.characters.indices.last {
            number[last...].kern = 3
        }
        var text = Text(number)
            .textStyle(.syncValue)
            .foregroundStyle(Theme.dialWhite)
        if let unit {
            text = text + unitText(unit)
        }
        return text
            .lineLimit(1)
            .minimumScaleFactor(0.5)
    }
}

/// `COUNT-IN` and the three options, 6 pt apart, on surface raised; the selected one is surface
/// selected, nothing amber.
struct CountInRow: View {
    @Environment(MetronomeModel.self) private var model

    var body: some View {
        HStack(spacing: 12) {
            SectionLabel(text: "COUNT-IN", variant: .sync)
                .lineLimit(1)
                .frame(width: labelColumnWidth, alignment: .leading)
            HStack(spacing: 6) {
                ForEach(CountIn.allCases, id: \.self, content: option)
            }
        }
        .frame(height: SyncModeLayout.countInHeight)
    }

    private func option(_ countIn: CountIn) -> some View {
        let isSelected = model.trackSettings?.countIn == countIn
        let title = switch countIn {
        case .off: "Off"
        case .oneBar: "1 bar"
        case .twoBars: "2 bars"
        }
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return Button {
            model.setCountIn(countIn)
        } label: {
            Text(title)
                .textStyle(.segmentLabel)
                .foregroundStyle(Theme.dialWhite)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity)
                .frame(height: SyncModeLayout.countInHeight)
                .background(isSelected ? Theme.surfaceSelected : Theme.surfaceRaised, in: shape)
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Count-in, \(title)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// `MIX`, then `Click`, the mix slider and `Track`, 12 pt apart.
struct MixRow: View {
    @Environment(MetronomeModel.self) private var model

    var body: some View {
        HStack(spacing: 12) {
            SectionLabel(text: "MIX", variant: .sync)
                .lineLimit(1)
                .frame(width: labelColumnWidth, alignment: .leading)
            Text("Click")
            MixSlider(position: model.trackSettings?.mix ?? 0) { model.setMix($0) }
            Text("Track")
        }
        .textStyle(.sliderLabel)
        .foregroundStyle(Theme.dialWhite)
        .lineLimit(1)
        .frame(height: SyncModeLayout.mixHeight)
    }
}

/// The mix between click and track: a line with a centre mark, and a knob that catches at the
/// centre. The line between the centre and the knob is amber. It reports positions in steps of
/// 0.5 dB, and only when the step changes.
struct MixSlider: View {
    let position: Double
    let onChange: (Double) -> Void

    /// The knob's centre where the drag began; back to nil when the drag ends or is cancelled.
    @GestureState private var dragStart: CGFloat?

    private static let bandHeight: CGFloat = 22
    private static let knobSize: CGFloat = 14
    private static let lineHeight: CGFloat = 4
    private static let touchSize: CGFloat = 44

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let midY = proxy.size.height / 2
            // The knob's centre travels between the line's ends, so it never overhangs them.
            let inset = Self.knobSize / 2
            let travel = max(width - Self.knobSize, 1)
            let centre = width / 2
            let knobX = inset + travel * (min(max(position, -1), 1) + 1) / 2
            ZStack(alignment: .topLeading) {
                Capsule()
                    .fill(Theme.line)
                    .frame(width: width, height: Self.lineHeight)
                    .position(x: centre, y: midY)
                Rectangle()
                    .fill(Theme.amber)
                    .frame(width: abs(knobX - centre), height: Self.lineHeight)
                    .position(x: (knobX + centre) / 2, y: midY)
                Rectangle()
                    .fill(Theme.tick)
                    .frame(width: 2, height: 12)
                    .position(x: centre, y: midY)
                Circle()
                    .fill(Theme.dialWhite)
                    .frame(width: Self.knobSize, height: Self.knobSize)
                    // The touch area reaches past the band, to at least 44 × 44.
                    .frame(width: Self.touchSize, height: Self.touchSize)
                    .contentShape(Rectangle())
                    .position(x: knobX, y: midY)
                    .gesture(knobDrag(knobX: knobX, inset: inset, travel: travel))
            }
        }
        .frame(height: Self.bandHeight)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(TrackMix.spoken(position))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: onChange(TrackMix.nextSpokenStep(from: position, upward: true))
            case .decrement: onChange(TrackMix.nextSpokenStep(from: position, upward: false))
            @unknown default: break
            }
        }
    }

    private func knobDrag(knobX: CGFloat, inset: CGFloat, travel: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 1)
            .updating($dragStart) { _, start, _ in
                if start == nil { start = knobX }
            }
            .onChanged { value in
                let x = (dragStart ?? knobX) + value.translation.width
                let next = TrackMix.quantised(TrackMix.position(forKnobAt: x - inset, width: travel))
                if next != position { onChange(next) }
            }
    }
}

/// Sync mode's compact card at the bottom, where the full-size card would leave the pads
/// too short (`SyncModeLayout`), on surface raised: the progress bar and, 14 pt below it, To the
/// beginning, Rewind, play / stop, Fast-forward and To the end, spread evenly with the outer two
/// at the edges. No file name and no Previous or Next song. The line's unplayed part, Rewind and
/// Fast-forward are surface selected, so they show on the card.
struct PlaybackCard: View {
    @Environment(MetronomeModel.self) private var model

    private static let transportHeight: CGFloat = 56

    var body: some View {
        VStack(spacing: 14) {
            TrackProgressBar(style: .card)
            HStack(spacing: 0) {
                TrackEndButton(isEnd: false)
                Spacer(minLength: 0)
                TrackSkipButton(isForward: false, fill: Theme.surfaceSelected)
                Spacer(minLength: 0)
                SyncPlayStopButton()
                Spacer(minLength: 0)
                TrackSkipButton(isForward: true, fill: Theme.surfaceSelected)
                Spacer(minLength: 0)
                TrackEndButton(isEnd: true)
            }
            .frame(height: Self.transportHeight)
        }
        .padding(.top, 12)
        .padding(.horizontal, 16)
        .padding(.bottom, 14)
        .frame(height: SyncModeLayout.compactCardHeight, alignment: .top)
        .background(Theme.surfaceRaised, in: RoundedRectangle(cornerRadius: Theme.sheetRadius, style: .continuous))
        .accessibilityElement(children: .contain)
    }
}

/// To the beginning and To the end, on both of Sync mode's cards: the arrow against a bar of
/// Previous and Next song, with no fill. Never dimmed.
struct TrackEndButton: View {
    @Environment(MetronomeModel.self) private var model
    let isEnd: Bool

    var body: some View {
        Button {
            if isEnd { model.goToTrackEnd() } else { model.goToTrackStart() }
        } label: {
            Image(systemName: isEnd ? "forward.end" : "backward.end")
                .textStyle(.iconButton)
                .foregroundStyle(Theme.dialWhite)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isEnd ? "To the end" : "To the beginning")
    }
}

/// The playback card's Start / Stop: a 56 pt amber circle with no glow and an ink play symbol when
/// stopped; while playing, as the Start / Stop pill, a surface circle with a 1.5 pt amber outline and
/// an amber square.
private struct SyncPlayStopButton: View {
    @Environment(MetronomeModel.self) private var model

    private static let size: CGFloat = 56

    var body: some View {
        let isPlaying = model.isPlaying
        Button {
            model.togglePlayback()
        } label: {
            ZStack {
                if isPlaying {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(Theme.amber)
                        .frame(width: 20, height: 20)
                } else {
                    Image(systemName: "play.fill")
                        .textStyle(.compactPlaySymbol)
                        .foregroundStyle(Theme.ink)
                        // The triangle's weight sits left of its frame's centre.
                        .offset(x: 2)
                }
            }
            .frame(width: Self.size, height: Self.size)
            .background(isPlaying ? Theme.surface : Theme.amber, in: Circle())
            .overlay(Circle().strokeBorder(Theme.amber, lineWidth: 1.5).opacity(isPlaying ? 1 : 0))
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isPlaying ? "Stop" : "Start")
    }
}
