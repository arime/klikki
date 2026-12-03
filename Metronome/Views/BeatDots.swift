import SwiftUI

/// The beat dots' geometry and what VoiceOver reads for them (6.5, 13): one dot per beat in a
/// single row, sized by the number of beats, in 6/8, 9/8 and 12/8 in groups of three. Where the
/// row is wider than the space between the margins, every gap shrinks in the same proportion;
/// the dots keep their size.
enum BeatDotRow {
    /// The sizes for a number of beats. Gaps are measured between idle dots.
    struct Style: Equatable {
        let dotSize: CGFloat
        /// The sounding dot, grown about its own centre, so no other dot moves.
        let soundingSize: CGFloat
        let gap: CGFloat
        let gapInGroup: CGFloat
        let gapBetweenGroups: CGFloat
        /// The accented idle dot's amber ring.
        let ringWidth: CGFloat

        /// The accented sounding dot's glow: half the idle dot's size.
        var glowRadius: CGFloat { dotSize / 2 }
    }

    /// The size a dot is drawn at: an accented dot grows while it sounds; a dot that is not
    /// accented keeps its idle size, sounding or not.
    static func drawnSize(style: Style, isSounding: Bool, looksAccented: Bool) -> CGFloat {
        isSounding && looksAccented ? style.soundingSize : style.dotSize
    }

    /// 6 beats or fewer: 24 pt dots; 7 beats: 20 pt; 9 and 12 beats: 16 pt.
    static func style(for signature: TimeSignature) -> Style {
        switch signature.beatsPerBar {
        case ...6:
            Style(dotSize: 24, soundingSize: 28, gap: 16, gapInGroup: 10, gapBetweenGroups: 22, ringWidth: 2.5)
        case 7:
            Style(dotSize: 20, soundingSize: 24, gap: 14, gapInGroup: 14, gapBetweenGroups: 14, ringWidth: 2)
        default:
            Style(dotSize: 16, soundingSize: 20, gap: 12, gapInGroup: 7, gapBetweenGroups: 16, ringWidth: 2)
        }
    }

    /// The gaps between neighbouring dots, before any squeeze.
    static func naturalGaps(for signature: TimeSignature) -> [CGFloat] {
        let beats = signature.beatsPerBar
        let style = style(for: signature)
        guard beats > 1 else { return [] }
        return (1..<beats).map { beat in
            guard signature.groupsInThrees else { return style.gap }
            return beat % 3 == 0 ? style.gapBetweenGroups : style.gapInGroup
        }
    }

    /// The gaps that fit `availableWidth`: as they are, or all shrunk alike until the row fits.
    static func gaps(for signature: TimeSignature, availableWidth: CGFloat) -> [CGFloat] {
        let natural = naturalGaps(for: signature)
        let dots = CGFloat(signature.beatsPerBar) * style(for: signature).dotSize
        let total = natural.reduce(0, +)
        guard total > 0, dots + total > availableWidth else { return natural }
        let scale = max(availableWidth - dots, 0) / total
        return natural.map { $0 * scale }
    }

    /// The row's width with `gaps`.
    static func width(for signature: TimeSignature, availableWidth: CGFloat) -> CGFloat {
        CGFloat(signature.beatsPerBar) * style(for: signature).dotSize
            + gaps(for: signature, availableWidth: availableWidth).reduce(0, +)
    }

    /// "Accents, beats 1 and 5", "Accents, beat 1", "Accents, every beat" or "Accents, none".
    static func spokenAccents(_ accents: Set<Int>, beats: Int) -> String {
        let accented = accents.filter { (1...max(beats, 1)).contains($0) }.sorted()
        let list: String
        switch accented.count {
        case 0: list = "none"
        case beats: list = "every beat"
        case 1: list = "beat \(accented[0])"
        default:
            let numbers = accented.map(String.init)
            list = "beats \(numbers.dropLast().joined(separator: ", ")) and \(numbers.last ?? "")"
        }
        return "Accents, \(list)"
    }
}

/// One dot per beat in a row under the knob, showing each beat's accent and, while playing, the
/// beat that sounds. Not controls: the accents are set in the rhythm sheet. Read as one element.
/// The row is as tall as the tallest sounding dot in every signature, so nothing moves when the
/// signature changes.
struct BeatDots: View {
    @Environment(MetronomeModel.self) private var model
    /// The space between the side margins.
    let availableWidth: CGFloat

    var body: some View {
        let signature = model.settings.timeSignature
        let style = BeatDotRow.style(for: signature)
        let gaps = BeatDotRow.gaps(for: signature, availableWidth: availableWidth)
        HStack(spacing: 0) {
            ForEach(1...signature.beatsPerBar, id: \.self) { beat in
                if beat > 1 {
                    Color.clear.frame(width: gaps[beat - 2], height: 1)
                }
                BeatDot(
                    style: style,
                    isAccented: model.settings.accents.contains(beat),
                    isSounding: model.currentBeat == beat,
                    soundsAccented: model.lastBeat?.isAccented ?? false
                )
            }
        }
        .frame(height: MetronomeLayout.dotRowHeight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(BeatDotRow.spokenAccents(model.settings.accents, beats: signature.beatsPerBar))
    }
}

/// A beat dot. Sounding, an accented dot grows and is amber with a glow; one that is not accented
/// is dial white at its idle size. It
/// follows the beat as it was scheduled, so it always agrees with the click and the haptic. Idle
/// dots follow the setting.
private struct BeatDot: View {
    let style: BeatDotRow.Style
    let isAccented: Bool
    let isSounding: Bool
    /// Whether the beat that is sounding right now was scheduled as accented.
    let soundsAccented: Bool

    private var looksAccented: Bool {
        isSounding ? soundsAccented : isAccented
    }

    private var fill: Color {
        if isSounding { return looksAccented ? Theme.amber : Theme.dialWhite }
        return looksAccented ? Theme.amberTint : Theme.surfaceSelected
    }

    var body: some View {
        Circle()
            .fill(fill)
            .overlay(
                Circle().strokeBorder(Theme.amber, lineWidth: style.ringWidth)
                    .opacity(looksAccented && !isSounding ? 1 : 0)
            )
            .frame(width: style.dotSize, height: style.dotSize)
            // An accented dot grows about its own centre, so no other dot moves.
            .scaleEffect(
                BeatDotRow.drawnSize(style: style, isSounding: isSounding, looksAccented: looksAccented) / style.dotSize
            )
            .shadow(color: isSounding && looksAccented ? Theme.amber.opacity(Theme.beatGlow) : .clear, radius: style.glowRadius)
            // Lights at once on its beat; goes back to idle over 150 ms afterwards.
            .animation(isSounding ? nil : .easeOut(duration: 0.15), value: isSounding)
    }
}
