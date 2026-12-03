import SwiftUI

/// The dial's beat effects (12): how far the glow behind the number flashes and the number grows,
/// on a normal beat and on an accented one, with the same timing.
enum DialBeat {
    static let glowPeak = 0.30
    static let accentedGlowPeak = 0.50
    static let numberPulse = 1.04
    static let accentedNumberPulse = 1.06

    static func glowPeak(accented: Bool) -> Double {
        accented ? accentedGlowPeak : glowPeak
    }

    static func numberPulse(accented: Bool) -> Double {
        accented ? accentedNumberPulse : numberPulse
    }
}

/// The amber glow behind the BPM number: flashes to 30 % on each beat, 50 % on an accented one,
/// and decays over half the beat interval.
struct BeatGlow: View {
    let lastBeat: BeatEvent?
    let bpm: Int
    let diameter: CGFloat

    var body: some View {
        // Drawn at full strength at its centre; the keyframes set how far it flashes.
        RadialGradient(
            stops: [
                .init(color: Theme.amber, location: 0),
                .init(color: Theme.amber.opacity(1.0 / 3), location: 0.38),
                .init(color: Theme.amber.opacity(0), location: 0.66),
            ],
            center: .center,
            startRadius: 0,
            endRadius: diameter / 2
        )
        .frame(width: diameter, height: diameter)
        // Keyframes replayed on every beat: jump to full, then decay. Setting a value and
        // animating it back in one update could be merged away before it was drawn.
        .keyframeAnimator(initialValue: 0.0, trigger: lastBeat?.id) { view, level in
            view.opacity(level)
        } keyframes: { _ in
            MoveKeyframe(DialBeat.glowPeak(accented: lastBeat?.isAccented ?? false))
            CubicKeyframe(0.0, duration: BeatPulse.decay(bpm: bpm))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The number pulse: the BPM number scales 1.0 → 1.04, or 1.06 on an accented beat, and back
/// within half the beat interval on every beat. With Reduce Motion on, the trigger never changes,
/// so the number stays still.
struct NumberPulse: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let lastBeat: BeatEvent?
    let bpm: Int

    func body(content: Content) -> some View {
        content.keyframeAnimator(
            initialValue: 1.0,
            trigger: reduceMotion ? nil : lastBeat?.id
        ) { view, scale in
            view.scaleEffect(scale)
        } keyframes: { _ in
            MoveKeyframe(DialBeat.numberPulse(accented: lastBeat?.isAccented ?? false))
            CubicKeyframe(1.0, duration: BeatPulse.decay(bpm: bpm))
        }
    }
}

/// The fill of a stage mode tile or a Sync mode tap pad and, while `isOn`, the beat pulse: each
/// time `trigger` changes an amber wash over the fill flashes to 30 % when strong and 16 % when
/// not, and the amber glow around the shape to the beat glow, both fading over 0.25 s, the glow to
/// `restingGlow`. Driven by the beat, as the dial's number pulse is; with Reduce Motion on, the
/// trigger never changes, so the wash stays off and the glow rests.
struct BeatPulseWash: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let shape: RoundedRectangle
    let fill: Color
    let isOn: Bool
    let trigger: Int?
    let isStrong: Bool
    let restingGlow: Double

    /// The playing stage tile's glow between beats; the pads have none.
    nonisolated static let stageRestingGlow = 0.15
    private nonisolated static let peakGlow = Theme.beatGlow

    func body(content: Content) -> some View {
        let washPeak = isStrong ? 0.30 : 0.16
        let restingGlow = restingGlow
        content
            .keyframeAnimator(
                initialValue: 0.0,
                trigger: isOn && !reduceMotion ? trigger : nil
            ) { view, level in
                // `level` runs 1 → 0 after each beat.
                view
                    .background {
                        ZStack {
                            shape.fill(fill)
                            if isOn {
                                shape.fill(Theme.amber.opacity(washPeak * level))
                            }
                        }
                    }
                    .shadow(
                        color: isOn
                            ? Theme.amber.opacity(restingGlow + (Self.peakGlow - restingGlow) * level)
                            : .clear,
                        radius: 14)
            } keyframes: { _ in
                MoveKeyframe(1.0)
                LinearKeyframe(0.0, duration: 0.25, timingCurve: .easeOut)
            }
    }
}

enum BeatPulse {
    /// Half the beat interval, in seconds.
    static func decay(bpm: Int) -> Double {
        30 / Double(max(bpm, 1))
    }
}
