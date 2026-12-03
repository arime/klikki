import Foundation

/// The count-in's countdown in the elapsed time's place on the progress bar (6.12, 6.13, 7.10):
/// one bar's beats counted down, from the beats per bar to 1, whatever the count-in's length, each
/// number held for as many count-in beats as the count-in has bars. It shows from the first
/// count-in click until beat 1 at the offset, also once the file has started under it, and
/// follows the beats as they were scheduled, so it agrees with the click.
enum CountInCountdown {
    /// What it shows from Start until the first beat sounds: the beats per bar when the count-in's
    /// clicks come first, before the file's start; nothing when the file starts at once, with the
    /// count-in Off, with an offset longer than the count-in, or away from 0:00.
    static func atStart(firstClickIndex: Int, startTime: TimeInterval, beatsPerBar: Int) -> Int? {
        startTime < 0 && firstClickIndex < 0 ? beatsPerBar : nil
    }

    /// The number shown with `beatsLeft` count-in beats left, the one sounding included, of a
    /// count-in of `bars` bars: ⌈beatsLeft / bars⌉, and never more than the beats per bar, also
    /// after a change of the tempo or the time signature during the count-in.
    static func shown(beatsLeft: Int, bars: Int, beatsPerBar: Int) -> Int {
        let bars = max(bars, 1)
        return min((beatsLeft + bars - 1) / bars, beatsPerBar)
    }

    /// What it shows once `beat` sounds: its number while it is a count-in beat, and nothing from
    /// beat 1 at the offset on.
    static func after(_ beat: ScheduledBeat, bars: Int, beatsPerBar: Int) -> Int? {
        beat.isCountIn ? shown(beatsLeft: beat.countInBeatsLeft, bars: bars, beatsPerBar: beatsPerBar) : nil
    }

    /// `4`, in the elapsed time's place.
    static func label(_ number: Int) -> String {
        "\(number)"
    }

    /// What VoiceOver reads for the progress bar while it counts down: the number shown.
    static func spoken(_ number: Int) -> String {
        "Count-in, \(number)"
    }
}
