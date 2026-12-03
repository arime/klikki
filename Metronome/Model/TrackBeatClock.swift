import Foundation

/// Places grid beats on the player's timeline. File time `startTime` sounds at `startSampleTime`.
///
/// Each beat's sample time is worked out from its own index on the grid, so rounding never
/// accumulates into drift, and the grid may change from call to call.
struct TrackBeatClock: Sendable {
    private let sampleRate: Double
    private let startSampleTime: Int64
    private let startTime: TimeInterval
    private let firstClickIndex: Int
    private var lastSampleTime: Int64?
    /// The beat interval of the grid the last returned beat was on, in seconds.
    private var lastInterval: TimeInterval?

    /// After a change of the grid, a new beat closer to the last one than this share of the shorter
    /// of the old and the new beat interval is skipped. A click earlier than that sounds like an
    /// extra click between two beats, a stutter; skipping it makes the change one longer pause.
    /// Below 1, so a small nudge of the offset, or of the tempo near the offset, skips nothing.
    static let minimumGapShare = 0.75

    init(sampleRate: Double, startSampleTime: Int64, startTime: TimeInterval, firstClickIndex: Int) {
        self.sampleRate = sampleRate
        self.startSampleTime = startSampleTime
        self.startTime = startTime
        self.firstClickIndex = firstClickIndex
    }

    /// The sample time at which a file time sounds.
    func sampleTime(forFileTime time: TimeInterval) -> Int64 {
        startSampleTime + Int64(((time - startTime) * sampleRate).rounded())
    }

    /// The file time sounding at a sample time.
    func fileTime(atSampleTime sampleTime: Int64) -> TimeInterval {
        startTime + Double(sampleTime - startSampleTime) / sampleRate
    }

    /// In order, every grid beat not yet returned that falls before `horizon` and not before `earliest`.
    /// Only beats with index >= firstClickIndex and file time < endTime are returned.
    /// A beat closer to the last returned beat than `minimumGapShare` of the shorter of their two
    /// grids' beat intervals is skipped, so a change of the grid never puts a click between two beats.
    /// A skipped beat keeps its place in the bar: the bar beat follows from the grid index.
    mutating func beats(
        before horizon: Int64,
        notBefore earliest: Int64,
        endTime: TimeInterval,
        grid: TrackGrid,
        accents: Set<Int>
    ) -> [ScheduledBeat] {
        var result: [ScheduledBeat] = []
        while true {
            let gapSeconds = Self.minimumGapShare * min(grid.beatInterval, lastInterval ?? grid.beatInterval)
            let minimumGap = gapSeconds * sampleRate
            var lowest = fileTime(atSampleTime: earliest)
            if let lastSampleTime {
                lowest = max(lowest, fileTime(atSampleTime: lastSampleTime) + gapSeconds)
            }
            var index = max(firstClickIndex, grid.firstIndex(atOrAfter: lowest))
            // firstIndex allows a hair either side; settle it on whole samples.
            while !isLateEnough(sampleTime(forFileTime: grid.time(ofBeat: index)), earliest: earliest, minimumGap: minimumGap) {
                index += 1
            }
            let time = grid.time(ofBeat: index)
            let sampleTime = sampleTime(forFileTime: time)
            guard sampleTime < horizon, time < endTime else { break }
            let beat = grid.barBeat(ofBeat: index)
            result.append(
                ScheduledBeat(
                    beat: beat, isAccented: accents.contains(beat), sampleTime: sampleTime,
                    countInBeatsLeft: index < 0 ? -index : 0
                )
            )
            lastSampleTime = sampleTime
            lastInterval = grid.beatInterval
        }
        return result
    }

    private func isLateEnough(_ sampleTime: Int64, earliest: Int64, minimumGap: Double) -> Bool {
        guard sampleTime >= earliest else { return false }
        guard let lastSampleTime else { return true }
        return Double(sampleTime - lastSampleTime) >= minimumGap
    }
}
