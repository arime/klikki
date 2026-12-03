import Foundation

enum Tempo {
    /// Every tempo the app sets, and the one place the range is stated. A stored tempo outside it,
    /// in a song, the settings or a record from iCloud, is read as the nearest end (`clamp`).
    static let range: ClosedRange<Int> = 30...270
    static let defaultBPM = 120

    static func clamp(_ bpm: Int) -> Int {
        min(max(bpm, range.lowerBound), range.upperBound)
    }

    private static var span: Double { Double(range.upperBound - range.lowerBound) }

    /// Position of a tempo along the dial arc, linear, 0 at 30 BPM and 1 at 270 BPM.
    static func arcFraction(for bpm: Int) -> Double {
        Double(clamp(bpm) - range.lowerBound) / span
    }

    static func bpm(forArcFraction fraction: Double) -> Int {
        let clamped = min(max(fraction, 0), 1)
        return clamp(range.lowerBound + Int((clamped * span).rounded()))
    }
}

enum DialGeometry {
    /// Degrees clockwise from 12 o'clock where the arc starts (the 7:30 position).
    static let arcStartDegrees = 225.0
    /// The arc runs clockwise over the top and ends at 4:30.
    static let arcSweepDegrees = 270.0

    /// Offset of the touch from the dial centre, y pointing down.
    /// Touches in the bottom gap clamp to the nearer end of the arc.
    static func arcFraction(dx: Double, dy: Double) -> Double {
        let clockwiseFromTop = atan2(dx, -dy) * 180 / .pi
        var relative = (clockwiseFromTop - arcStartDegrees).truncatingRemainder(dividingBy: 360)
        if relative < 0 { relative += 360 }
        if relative <= arcSweepDegrees { return relative / arcSweepDegrees }
        let gapMiddle = arcSweepDegrees + (360 - arcSweepDegrees) / 2
        return relative < gapMiddle ? 1 : 0
    }

    /// The scale's ticks stand on tempos, one every `tickStep` BPM from the slowest to the fastest:
    /// 49 ticks, the first at the arc's start and the last at its end, 5.625° apart.
    static let tickStep = 5
    static var tickTempos: [Int] { Array(stride(from: Tempo.range.lowerBound, through: Tempo.range.upperBound, by: tickStep)) }

    /// Every fourth tick from the first is long: 30, 50, 70 … 270 BPM, 150 at the top.
    static func isLongTick(tempo: Int) -> Bool {
        (tempo - Tempo.range.lowerBound) % (4 * tickStep) == 0
    }

    /// A tick is lit when its tempo is at or below the current tempo.
    static func isLitTick(tempo: Int, bpm: Int) -> Bool {
        tempo <= Tempo.clamp(bpm)
    }

    /// Degrees clockwise from 12 o'clock at which the pointer, and a tick, stand for a tempo:
    /// -135 at 30 BPM, 0 at 150 and 135 at 270.
    static func pointerDegrees(for bpm: Int) -> Double {
        arcStartDegrees - 360 + arcSweepDegrees * Tempo.arcFraction(for: bpm)
    }

    /// The dial's diameter in the design, and the largest it is drawn.
    static let designDial = 312.0
    /// The knob's face, 104 of the 300 pt dial's radius, as a fraction of the dial's diameter.
    static let faceFraction = 2 * 104.0 / 300
    /// The BPM number on the knob's face of the design dial.
    static let designNumberSize = 99.0

    /// The BPM number's font size, scaled with the dial. Two digits and three alike: 99 pt on the
    /// 312 pt dial, the largest whole size at which every three-digit tempo, measured on the
    /// glyphs' outlines while pulsed to 1.06, keeps at least 2 pt from the pointer (102 to 112 in
    /// the dial's 300 pt grid, 5 pt wide) and from the edge of the knob's face. The least gap is
    /// about 2.7 pt, at 244 BPM.
    static func numberSize(dialDiameter: Double) -> Double {
        designNumberSize * dialDiameter / designDial
    }

    /// True when the touch starts on the dial: anywhere within 0.55 dial diameters of the
    /// centre (165 pt on the 300 pt dial), number and knob included, as on a real knob.
    static func startsDrag(dx: Double, dy: Double, dialDiameter: Double) -> Bool {
        (dx * dx + dy * dy).squareRoot() <= 0.55 * dialDiameter + 1e-9
    }

    /// Radius of the circle at the centre where the finger's angle is ignored: 0.1 dial
    /// diameters (30 pt on the 300 pt dial). So close to the centre a tiny movement swings
    /// the angle a long way, and the tempo would jump.
    static func deadZoneRadius(dialDiameter: Double) -> Double {
        0.1 * dialDiameter
    }

    /// Degrees clockwise from 12 o'clock, for an offset from the dial centre with y pointing down.
    static func angle(dx: Double, dy: Double) -> Double {
        atan2(dx, -dy) * 180 / .pi
    }
}

/// A turn of the dial. It turns the knob by the angle the finger travels around the centre,
/// wherever on the dial it began, so a touch that does not move changes nothing and the
/// tempo never jumps to where the finger landed.
struct DialDrag: Equatable {
    /// Position along the arc, 0…1. Kept as a fraction so slow drags add up between whole BPM.
    private(set) var fraction: Double
    /// The finger's last angle, or nil while it is in the dead zone at the centre.
    private var lastAngle: Double?
    private let deadZoneRadius: Double

    init(startFraction: Double, dx: Double, dy: Double, dialDiameter: Double) {
        fraction = min(max(startFraction, 0), 1)
        deadZoneRadius = DialGeometry.deadZoneRadius(dialDiameter: dialDiameter)
        lastAngle = nil
        lastAngle = angle(dx: dx, dy: dy)
    }

    /// The finger's angle, or nil in the dead zone.
    private func angle(dx: Double, dy: Double) -> Double? {
        (dx * dx + dy * dy).squareRoot() < deadZoneRadius ? nil : DialGeometry.angle(dx: dx, dy: dy)
    }

    /// Moves the finger and returns the new position. The position stops at the ends of the
    /// arc, and turning back from an end takes effect at once. In the dead zone nothing
    /// changes, and on leaving it the turn carries on from where the finger comes out.
    @discardableResult
    mutating func move(dx: Double, dy: Double) -> Double {
        let current = angle(dx: dx, dy: dy)
        defer { lastAngle = current }
        guard let current, let lastAngle else { return fraction }
        var delta = current - lastAngle
        // The shorter way round, so crossing 6 o'clock is a small step and not a full turn.
        if delta > 180 { delta -= 360 } else if delta < -180 { delta += 360 }
        fraction = min(max(fraction + delta / DialGeometry.arcSweepDegrees, 0), 1)
        return fraction
    }
}

/// The rules for a tempo typed in place, the same on the dial, in Sync mode and in the song editor.
enum TempoText {
    /// As many digits as the fastest tempo has.
    static var maxDigits: Int { String(Tempo.range.upperBound).count }

    /// Keeps the digits 0 to 9 alone, however they arrived, up to `maxDigits` of them.
    static func filtered(_ text: String) -> String {
        String(text.filter { $0.isASCII && $0.isNumber }.prefix(maxDigits))
    }

    /// The field's text after its first edit. It opens showing the tempo with the cursor after it,
    /// so what is typed or pasted there replaces the tempo; a deletion or a digit put elsewhere
    /// edits it.
    static func firstEdit(_ text: String, shown: String) -> String {
        guard text.count > shown.count, text.hasPrefix(shown) else { return filtered(text) }
        return filtered(String(text.dropFirst(shown.count)))
    }

    /// The tempo the typed text sets: `before` when nothing is typed, and otherwise the
    /// number brought into the range.
    static func committed(_ text: String, before: Int) -> Int {
        guard let typed = Int(filtered(text)) else { return before }
        return Tempo.clamp(typed)
    }
}
