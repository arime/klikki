import Foundation
import Testing
@testable import Metronome

struct PlayCountTests {
    private func b(_ n: Int, countIn: Bool = false) -> ScheduledBeat {
        ScheduledBeat(beat: n, isAccented: n == 1, sampleTime: 0, countInBeatsLeft: countIn ? 1 : 0)
    }

    private func counting(_ beats: [Int], from start: TimeInterval = 0) -> PlayCount {
        var count = PlayCount()
        for (i, beat) in beats.enumerated() {
            count.count(b(beat), at: start + Double(i) * 0.5)
        }
        return count
    }

    @Test func startsAtZeroAndBarOne() {
        let count = PlayCount()
        #expect(count.elapsed(at: 100) == 0)
        #expect(count.bar == 1)
        #expect(count.readout(at: 100).time == "0:00")
        #expect(count.readout(at: 100).bar == "Bar 1")
    }

    @Test func theTimeRunsFromTheFirstCountedBeat() {
        var count = PlayCount()
        count.count(b(1), at: 10)
        #expect(count.elapsed(at: 94.9) == 84.9)
        #expect(count.readout(at: 94.9).time == "1:24")
    }

    @Test func everyBeatOneAfterTheFirstCountsABar() {
        var count = counting([1, 2, 3, 4, 1, 2])
        #expect(count.bar == 2)
        count.count(b(1), at: 10)
        #expect(count.bar == 3)
    }

    @Test func aBarCutShortStillCounts() {
        #expect(counting([1, 2, 1]).bar == 2)
    }

    @Test func aStartMidBarMakesThatBarOne() {
        var count = counting([3, 4])
        #expect(count.bar == 1)
        count.count(b(1), at: 10)
        #expect(count.bar == 2)
    }

    @Test func countInBeatsAreNotCounted() {
        var count = PlayCount()
        for (i, beat) in (1...4).enumerated() {
            count.count(b(beat, countIn: true), at: Double(i) * 0.5)
        }
        #expect(count.elapsed(at: 2) == 0)
        #expect(count.bar == 1)
        count.count(b(1), at: 2)
        #expect(count.elapsed(at: 3) == 1)
        #expect(count.bar == 1)
    }

    @Test func aCountInBeforeAStartMidBarMakesThatBarOne() {
        var count = PlayCount()
        for (i, beat) in (1...4).enumerated() {
            count.count(b(beat, countIn: true), at: Double(i) * 0.5)
        }
        count.count(b(3), at: 2)
        count.count(b(4), at: 2.5)
        #expect(count.bar == 1)
        #expect(count.elapsed(at: 3) == 1)
        count.count(b(1), at: 3)
        #expect(count.bar == 2)
    }

    @Test func stopKeepsTheTimeAndTheBar() {
        var count = PlayCount()
        count.count(b(1), at: 10)
        count.count(b(2), at: 10.5)
        count.count(b(1), at: 11)
        count.stop(at: 50)
        #expect(count.elapsed(at: 500) == 40)
        #expect(count.bar == 2)
    }

    @Test func restartCountsTheNextBeatAsBarOne() {
        var count = counting([1, 2, 1, 2, 1])
        #expect(count.bar == 3)
        count.restart()
        #expect(count.elapsed(at: 150) == 0)
        #expect(count.bar == 1)
        count.count(b(1), at: 200)
        #expect(count.bar == 1)
        #expect(count.elapsed(at: 201) == 1)
    }

    @Test func startCarriesTheTimeOn() {
        var count = PlayCount()
        count.count(b(1), at: 10)
        count.stop(at: 50)
        count.start(at: 100)
        #expect(count.elapsed(at: 100) == 40)
        // Nothing runs until the first counted beat after Start.
        #expect(count.elapsed(at: 105) == 40)
        count.count(b(1), at: 106)
        #expect(count.elapsed(at: 110) == 44)
        count.stop(at: 112)
        #expect(count.elapsed(at: 500) == 46)
    }

    @Test func startPlaysTheNextBarAfterTheOneShown() {
        var count = counting([1, 2, 3, 4, 1, 2])
        #expect(count.bar == 2)
        count.stop(at: 10)
        count.start(at: 20)
        #expect(count.bar == 2)
        count.count(b(1), at: 21)
        #expect(count.bar == 3)
        count.count(b(2), at: 21.5)
        count.count(b(1), at: 22)
        #expect(count.bar == 4)
    }

    @Test func startMidBarStillPlaysTheNextBar() {
        var count = counting([1, 2])
        count.stop(at: 5)
        count.start(at: 6)
        count.count(b(3), at: 7)
        #expect(count.bar == 2)
        count.count(b(4), at: 7.5)
        count.count(b(1), at: 8)
        #expect(count.bar == 3)
    }

    @Test func theFirstStartAfterARestartPlaysBarOne() {
        var count = counting([1, 2, 1])
        count.stop(at: 5)
        count.restart()
        count.start(at: 10)
        count.count(b(1), at: 11)
        #expect(count.bar == 1)
        #expect(count.elapsed(at: 12) == 1)
    }

    @Test func aStartThatCountsNothingLeavesTheReadout() {
        var count = counting([1, 2, 1])
        count.stop(at: 4)
        count.start(at: 10)
        count.stop(at: 11)
        #expect(count.bar == 2)
        #expect(count.elapsed(at: 50) == 4)
        count.start(at: 60)
        count.count(b(1), at: 61)
        #expect(count.bar == 3)
    }

    @Test func aCountInAfterStartIsNotCounted() {
        var count = counting([1, 2, 1])
        count.stop(at: 4)
        count.start(at: 10)
        for (i, beat) in (1...4).enumerated() {
            count.count(b(beat, countIn: true), at: 10 + Double(i) * 0.5)
        }
        #expect(count.bar == 2)
        #expect(count.elapsed(at: 12) == 4)
        count.count(b(1), at: 12)
        #expect(count.bar == 3)
        #expect(count.elapsed(at: 13) == 5)
    }

    @Test func theReadoutIsAtTheStartOnlyAtZeroAndBarOne() {
        var count = PlayCount()
        #expect(count.readout(at: 0).isAtStart)
        count.count(b(1), at: 10)
        #expect(count.readout(at: 10.9).isAtStart)
        #expect(!count.readout(at: 11).isAtStart)
        var barTwo = counting([1, 2, 1])
        #expect(!barTwo.readout(at: 0.5).isAtStart)
        barTwo.restart()
        #expect(barTwo.readout(at: 100).isAtStart)
    }

    @Test func theTimeIsShownAsMinutesThenHours() {
        #expect(PlayCount.timeLabel(0) == "0:00")
        #expect(PlayCount.timeLabel(3599.9) == "59:59")
        #expect(PlayCount.timeLabel(3600) == "1:00:00")
        #expect(PlayCount.timeLabel(3605) == "1:00:05")
        #expect(PlayCount.timeLabel(3727) == "1:02:07")
        #expect(PlayCount.timeLabel(-5) == "0:00")
    }

    @Test func theBarReadsBarAndItsNumber() {
        #expect(PlayCount.barLabel(1) == "Bar 1")
        #expect(PlayCount.barLabel(128) == "Bar 128")
    }

    @Test func theReadoutIsSpokenWithTheBar() {
        #expect(PlayCount.spoken(84, bar: 43) == "1 minute 24 seconds, bar 43")
        #expect(PlayCount.spoken(3727, bar: 1240) == "1 hour 2 minutes 7 seconds, bar 1240")
        #expect(PlayCount.spoken(0, bar: 1) == "0 seconds, bar 1")
        #expect(PlayCount.spoken(3600, bar: 2) == "1 hour, bar 2")
    }
}
