import Foundation
import Testing
@testable import Metronome

/// The count-in's countdown in the elapsed time's place (6.12, 6.13, 7.10, 13): one bar's beats
/// counted down, each number held for as many count-in beats as the count-in has bars.
struct CountInCountdownTests {
    private let rate = 48_000.0
    private let start: Int64 = 2_400

    /// The countdown each scheduled beat shows, from the first click to beat 1 at the offset.
    private func shown(_ signature: TimeSignature, _ countIn: CountIn, offset: TimeInterval = 0.48) -> [Int?] {
        let grid = TrackGrid(offset: offset, bpm: 120, beatsPerBar: signature.beatsPerBar)
        var clock = TrackBeatClock(
            sampleRate: rate, startSampleTime: start,
            startTime: grid.startTime(countIn: countIn), firstClickIndex: grid.firstClickIndex(countIn: countIn)
        )
        let beats = clock.beats(
            before: clock.sampleTime(forFileTime: offset) + 1, notBefore: start, endTime: 100, grid: grid, accents: [1]
        )
        return beats.map {
            CountInCountdown.after($0, bars: countIn.rawValue, beatsPerBar: signature.beatsPerBar)
        }
    }

    @Test func fourFourWithOneBarCountsFourToOne() {
        #expect(shown(.fourFour, .oneBar) == [4, 3, 2, 1, nil])
    }

    @Test func fourFourWithTwoBarsHoldsEachNumberForTwoBeats() {
        #expect(shown(.fourFour, .twoBars) == [4, 4, 3, 3, 2, 2, 1, 1, nil])
    }

    @Test func threeFourWithOneBarCountsThreeToOne() {
        #expect(shown(.threeFour, .oneBar) == [3, 2, 1, nil])
    }

    @Test func sevenEightWithTwoBarsCountsSevenToOneOverFourteenClicks() {
        #expect(shown(.sevenEight, .twoBars) == [7, 7, 6, 6, 5, 5, 4, 4, 3, 3, 2, 2, 1, 1, nil])
    }

    @Test func twelveEightWithOneBarCountsTwelveToOne() {
        #expect(shown(.twelveEight, .oneBar) == Array((1...12).reversed()) + [nil])
    }

    @Test func nothingAboveTheBeatsPerBarIsEverShown() {
        for signature in TimeSignature.allCases {
            for countIn in [CountIn.oneBar, .twoBars] {
                let numbers = shown(signature, countIn).compactMap { $0 }
                #expect(numbers.max() == signature.beatsPerBar)
                #expect(numbers.min() == 1)
            }
        }
        // More beats left than the count-in had, as after a faster tempo mid count-in.
        #expect(CountInCountdown.shown(beatsLeft: 11, bars: 2, beatsPerBar: 4) == 4)
    }

    @Test func countInOffShowsNone() {
        #expect(shown(.fourFour, .off) == [nil])
        #expect(CountInCountdown.atStart(firstClickIndex: 0, startTime: 0, beatsPerBar: 4) == nil)
    }

    @Test func beforeTheFirstClickItShowsTheBeatsPerBar() {
        #expect(CountInCountdown.atStart(firstClickIndex: -8, startTime: -3.52, beatsPerBar: 4) == 4)
        #expect(CountInCountdown.atStart(firstClickIndex: -14, startTime: -3.52, beatsPerBar: 7) == 7)
    }

    @Test func anOffsetLongerThanTheCountInShowsNoneAtStart() {
        // The file starts at once at 0:00; the count-in's clicks come later.
        #expect(CountInCountdown.atStart(firstClickIndex: -8, startTime: 0, beatsPerBar: 4) == nil)
        // Its clicks still count down when they come.
        #expect(shown(.fourFour, .twoBars, offset: 6) == [4, 4, 3, 3, 2, 2, 1, 1, nil])
    }

    @Test func theCountdownIsReadWithItsNumber() {
        #expect(CountInCountdown.label(4) == "4")
        #expect(CountInCountdown.spoken(4) == "Count-in, 4")
        #expect(CountInCountdown.spoken(1) == "Count-in, 1")
    }
}

/// The countdown as the model shows it while a track plays, in 4/4.
@MainActor
@Suite
struct CountInCountdownModelTests {
    private let bench: TrackTestBench
    private var engine: FakeClickEngine { bench.engine }

    init() throws {
        bench = try TrackTestBench()
    }

    private func sound(_ beat: Int, left: Int) {
        engine.onBeat?(ScheduledBeat(beat: beat, isAccented: beat == 1, sampleTime: 0, countInBeatsLeft: left))
    }

    @Test func twoBarsShowFourAtStartAndStepDownEveryOtherBeat() throws {
        let model = try bench.makeModel(countIn: .twoBars)
        model.togglePlayback()
        #expect(model.countInNumber == 4)
        var shown: [Int?] = []
        for (beat, left) in zip([1, 2, 3, 4, 1, 2, 3, 4, 1], [8, 7, 6, 5, 4, 3, 2, 1, 0]) {
            sound(beat, left: left)
            shown.append(model.countInNumber)
        }
        #expect(shown == [4, 4, 3, 3, 2, 2, 1, 1, nil])
    }

    @Test func oneBarCountsFourToOne() throws {
        let model = try bench.makeModel(countIn: .oneBar)
        model.togglePlayback()
        #expect(model.countInNumber == 4)
        sound(1, left: 4)
        #expect(model.countInNumber == 4)
        sound(2, left: 3)
        #expect(model.countInNumber == 3)
        sound(4, left: 1)
        #expect(model.countInNumber == 1)
    }

    @Test func itStaysOnceTheFileHasStarted() throws {
        let model = try bench.makeModel(countIn: .twoBars)
        model.togglePlayback()
        sound(4, left: 1)
        // The file starts offset seconds before beat 1.
        engine.trackTime = 0.2
        #expect(model.isCountingIn == false)
        #expect(model.countInNumber == 1)
    }

    @Test func anOffsetLongerThanTheCountInCountsDownMidFile() throws {
        let model = try bench.makeModel(countIn: .twoBars)
        model.nudgeOffset(by: 400)
        model.togglePlayback()
        #expect(model.countInNumber == nil)
        engine.trackTime = 0.6
        sound(1, left: 8)
        #expect(model.countInNumber == 4)
        sound(1, left: 0)
        #expect(model.countInNumber == nil)
    }

    @Test func countInOffShowsNone() throws {
        let model = try bench.makeModel(countIn: .off)
        model.togglePlayback()
        #expect(model.countInNumber == nil)
    }

    @Test func aStartAwayFromZeroShowsNone() throws {
        let model = try bench.makeModel(countIn: .twoBars)
        model.seekTrack(to: 30)
        model.togglePlayback()
        #expect(model.countInNumber == nil)
    }

    @Test func stopEndsTheCountdown() throws {
        let model = try bench.makeModel(countIn: .twoBars)
        model.togglePlayback()
        sound(1, left: 8)
        model.togglePlayback()
        #expect(model.countInNumber == nil)
        #expect(model.trackPosition == 0)
    }
}
