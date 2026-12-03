import Foundation

/// What the dock's readout shows and VoiceOver reads (6.7, 13).
struct PlayReadout: Equatable {
    let time: String
    let bar: String
    let spoken: String
    /// At `0:00` and `Bar 1`, where Reset is dimmed and does nothing.
    let isAtStart: Bool
}

/// The time and the bars played since the readout was last set to `0:00` and `Bar 1`: by Reset,
/// by a change of the loaded song, or at launch (7.13). Start carries it on. Times are system
/// uptimes.
struct PlayCount: Equatable {
    /// The bar being played, from 1.
    private(set) var bar = 1
    /// The time counted in runs that have ended, before the current one.
    private var earlier: TimeInterval = 0
    /// When the first counted beat of the current run sounded; nil until it has.
    private var firstBeat: TimeInterval?
    private var stoppedAt: TimeInterval?
    /// Whether a beat has been counted since the readout was set to `0:00` and `Bar 1`.
    private var hasCounted = false
    /// The first counted beat after Start plays the next bar after the one shown.
    private var startsNextBar = false

    init() {}

    #if DEBUG
    /// A count already running, for screenshot scenes.
    init(runningSince firstBeat: TimeInterval, bar: Int) {
        self.firstBeat = firstBeat
        self.bar = bar
        hasCounted = true
    }
    #endif

    /// Back to 0:00 and bar 1; the next counted beat starts the count. Reset, and a change of
    /// the loaded song.
    mutating func restart() {
        self = PlayCount()
    }

    /// Start carries the readout on: the time runs on from where it stopped, and the first bar
    /// counted is the next after the one shown, or bar 1 when nothing has been counted yet.
    mutating func start(at uptime: TimeInterval) {
        earlier = elapsed(at: uptime)
        firstBeat = nil
        stoppedAt = nil
        startsNextBar = hasCounted
    }

    /// Counts a beat that sounds at `uptime`. Count-in beats are skipped; the first counted beat
    /// of a run starts its bar whatever its beat number, and every beat 1 after it the next.
    mutating func count(_ beat: ScheduledBeat, at uptime: TimeInterval) {
        guard !beat.isCountIn else { return }
        if firstBeat == nil {
            firstBeat = uptime
            if startsNextBar { bar += 1 }
            startsNextBar = false
            hasCounted = true
        } else if beat.beat == 1 {
            bar += 1
        }
    }

    /// Freezes the time at `uptime`, until the next Start or restart.
    mutating func stop(at uptime: TimeInterval) {
        if stoppedAt == nil { stoppedAt = uptime }
    }

    func elapsed(at uptime: TimeInterval) -> TimeInterval {
        guard let firstBeat else { return earlier }
        return earlier + max((stoppedAt ?? uptime) - firstBeat, 0)
    }

    func readout(at uptime: TimeInterval) -> PlayReadout {
        let seconds = elapsed(at: uptime)
        return PlayReadout(
            time: Self.timeLabel(seconds), bar: Self.barLabel(bar), spoken: Self.spoken(seconds, bar: bar),
            isAtStart: Self.wholeSeconds(seconds) == 0 && bar == 1
        )
    }

    /// "0:00", "59:59", and from an hour on "1:02:07".
    static func timeLabel(_ seconds: TimeInterval) -> String {
        let whole = wholeSeconds(seconds)
        guard whole >= 3600 else { return TrackTime.label(Double(whole)) }
        let minutes = whole / 60 % 60, secs = whole % 60
        return "\(whole / 3600):\(minutes < 10 ? "0" : "")\(minutes):\(secs < 10 ? "0" : "")\(secs)"
    }

    /// "Bar 1", "Bar 128".
    static func barLabel(_ bar: Int) -> String {
        "Bar \(bar)"
    }

    /// "1 minute 24 seconds, bar 43", "1 hour 2 minutes 7 seconds, bar 1240", "1 hour, bar 2".
    static func spoken(_ seconds: TimeInterval, bar: Int) -> String {
        let whole = wholeSeconds(seconds)
        let hours = whole / 3600, rest = whole % 3600
        let time: String
        if hours == 0 {
            time = TrackTime.spoken(Double(rest))
        } else {
            let hourPart = hours == 1 ? "1 hour" : "\(hours) hours"
            time = rest == 0 ? hourPart : "\(hourPart) \(TrackTime.spoken(Double(rest)))"
        }
        return "\(time), bar \(bar)"
    }

    private static func wholeSeconds(_ seconds: TimeInterval) -> Int {
        seconds.isFinite ? max(Int(seconds.rounded(.down)), 0) : 0
    }
}
