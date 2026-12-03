import Foundation
import Testing
@testable import Metronome

struct TrackBeatClockTests {
    private let rate = 48_000.0
    private let start: Int64 = 2_400

    private func clock(startTime: TimeInterval = 0, firstClickIndex: Int = 0) -> TrackBeatClock {
        TrackBeatClock(sampleRate: rate, startSampleTime: start, startTime: startTime, firstClickIndex: firstClickIndex)
    }

    @Test func theCountInEndsOnTheOffset() {
        let grid = TrackGrid(offset: 0.48, bpm: 120, beatsPerBar: 4)
        var clock = clock(startTime: grid.startTime(countIn: .twoBars), firstClickIndex: grid.firstClickIndex(countIn: .twoBars))
        let offset = clock.sampleTime(forFileTime: 0.48)
        let beats = clock.beats(before: offset + 1, notBefore: start, endTime: 100, grid: grid, accents: [1])
        #expect(beats.count == 9)
        #expect(beats.prefix(8).allSatisfy { $0.sampleTime < offset })
        #expect(beats.map(\.beat) == [1, 2, 3, 4, 1, 2, 3, 4, 1])
        #expect(beats.first?.sampleTime == start)
        #expect(beats.last?.sampleTime == offset)
    }

    @Test func aBeatBeforeTheOffsetIsACountInBeat() {
        let grid = TrackGrid(offset: 0.48, bpm: 120, beatsPerBar: 4)
        var clock = clock(startTime: grid.startTime(countIn: .twoBars), firstClickIndex: -8)
        let beats = clock.beats(
            before: clock.sampleTime(forFileTime: 0.48) + 1, notBefore: start, endTime: 100, grid: grid, accents: [1]
        )
        #expect(beats.map(\.isCountIn) == Array(repeating: true, count: 8) + [false])
    }

    @Test func noClickBeforeTheOffsetWithoutACountIn() {
        let grid = TrackGrid(offset: 2.0, bpm: 120, beatsPerBar: 4)
        var clock = clock()
        let beats = clock.beats(before: clock.sampleTime(forFileTime: 3), notBefore: start, endTime: 100, grid: grid, accents: [1])
        #expect(clock.sampleTime(forFileTime: 0) == start)
        #expect(beats.first?.sampleTime == clock.sampleTime(forFileTime: 2.0))
        #expect(beats.first?.beat == 1)
    }

    @Test func startingMidFileJoinsOnTheNextGridBeat() {
        let grid = TrackGrid(offset: 0.48, bpm: 120, beatsPerBar: 7)
        var clock = clock(startTime: 30.1)
        let beats = clock.beats(before: clock.sampleTime(forFileTime: 31), notBefore: start, endTime: 100, grid: grid, accents: [1])
        #expect(beats.first?.sampleTime == clock.sampleTime(forFileTime: 30.48))
        #expect(beats.first?.beat == grid.barBeat(ofBeat: 60))
    }

    @Test func accentsFollowTheBarBeat() {
        let grid = TrackGrid(offset: 0, bpm: 120, beatsPerBar: 4)
        var clock = clock()
        let beats = clock.beats(before: clock.sampleTime(forFileTime: 2.9), notBefore: start, endTime: 100, grid: grid, accents: [1, 3])
        #expect(beats.map(\.beat) == [1, 2, 3, 4, 1, 2])
        #expect(beats.map(\.isAccented) == [true, false, true, false, true, false])
    }

    @Test func beatsAlreadyReturnedAreNotReturnedAgain() {
        let grid = TrackGrid(offset: 0, bpm: 120, beatsPerBar: 4)
        var clock = clock()
        let horizon = clock.sampleTime(forFileTime: 1.2)
        let first = clock.beats(before: horizon, notBefore: start, endTime: 100, grid: grid, accents: [1])
        let again = clock.beats(before: horizon, notBefore: start, endTime: 100, grid: grid, accents: [1])
        let later = clock.beats(before: clock.sampleTime(forFileTime: 1.7), notBefore: start, endTime: 100, grid: grid, accents: [1])
        #expect(first.map(\.sampleTime) == [0, 0.5, 1.0].map { clock.sampleTime(forFileTime: $0) })
        #expect(again.isEmpty)
        #expect(later.map(\.sampleTime) == [clock.sampleTime(forFileTime: 1.5)])
        #expect(later.map(\.beat) == [4])
    }

    @Test func aSlowerTempoMovesLaterBeatsOntoTheNewGrid() {
        let fast = TrackGrid(offset: 0.48, bpm: 120, beatsPerBar: 4)
        let slow = TrackGrid(offset: 0.48, bpm: 60, beatsPerBar: 4)
        var clock = clock()
        let before = clock.beats(before: clock.sampleTime(forFileTime: 2.2), notBefore: start, endTime: 100, grid: fast, accents: [1])
        let after = clock.beats(before: clock.sampleTime(forFileTime: 6), notBefore: start, endTime: 100, grid: slow, accents: [1])
        #expect(before.count == 4)
        #expect(after.map(\.sampleTime) == [2.48, 3.48, 4.48, 5.48].map { clock.sampleTime(forFileTime: $0) })
        #expect(after.map(\.beat) == [3, 4, 1, 2])
    }

    @Test func aNudgedOffsetMovesLaterBeats() {
        let grid = TrackGrid(offset: 0.48, bpm: 120, beatsPerBar: 4)
        let nudged = TrackGrid(offset: 0.49, bpm: 120, beatsPerBar: 4)
        var clock = clock()
        let before = clock.beats(before: clock.sampleTime(forFileTime: 2.2), notBefore: start, endTime: 100, grid: grid, accents: [1])
        let after = clock.beats(before: clock.sampleTime(forFileTime: 3.7), notBefore: start, endTime: 100, grid: nudged, accents: [1])
        #expect(before.count == 4)
        let unmoved = [2.48, 2.98, 3.48].map { clock.sampleTime(forFileTime: $0) }
        #expect(after.map(\.sampleTime) == unmoved.map { $0 + 480 })
    }

    @Test func aNewGridBeatRightAfterTheLastOneIsSkipped() {
        let grid = TrackGrid(offset: 0, bpm: 120, beatsPerBar: 4)
        // 0.1 of a 0.5 s interval later than the old grid.
        let moved = TrackGrid(offset: 0.05, bpm: 120, beatsPerBar: 4)
        var clock = clock()
        let before = clock.beats(before: clock.sampleTime(forFileTime: 1.7), notBefore: start, endTime: 100, grid: grid, accents: [1])
        let after = clock.beats(before: clock.sampleTime(forFileTime: 2.3), notBefore: start, endTime: 100, grid: moved, accents: [1])
        #expect(before.last?.sampleTime == clock.sampleTime(forFileTime: 1.5))
        #expect(after.map(\.sampleTime) == [clock.sampleTime(forFileTime: 2.05)])
    }

    @Test func rapidTempoChangesNeverBunchOrStall() {
        // Mid-file, so every tempo step moves the grid under the next beat by a large amount.
        let startTime = 120.0
        var clock = clock(startTime: startTime)
        var beats: [(sampleTime: Int64, interval: Double)] = []
        var skipped = 0
        let step = Int64(0.025 * rate)
        for call in 0..<200 {
            // 120 up to 180 and back, 5 BPM per call.
            let phase = call % 24
            let bpm = 120 + 5 * (phase <= 12 ? phase : 24 - phase)
            let grid = TrackGrid(offset: 0.48, bpm: bpm, beatsPerBar: 4)
            let now = start + Int64(call) * step
            let horizon = now + Int64(0.150 * rate), earliest = now + Int64(0.005 * rate)
            // The grid's next beat after the last one returned, which the gap rule may skip.
            var candidate: Int64?
            if let last = beats.last?.sampleTime {
                var index = grid.firstIndex(atOrAfter: clock.fileTime(atSampleTime: max(last, earliest)))
                while clock.sampleTime(forFileTime: grid.time(ofBeat: index)) <= last
                    || clock.sampleTime(forFileTime: grid.time(ofBeat: index)) < earliest {
                    index += 1
                }
                candidate = clock.sampleTime(forFileTime: grid.time(ofBeat: index))
            }
            let returned = clock.beats(before: horizon, notBefore: earliest, endTime: 1_000, grid: grid, accents: [1])
            if let candidate, let last = beats.last, candidate < horizon,
               Double(candidate - last.sampleTime) < 0.75 * min(last.interval, grid.beatInterval * rate) {
                #expect(returned.first?.sampleTime != candidate)
                skipped += 1
            }
            beats += returned.map { ($0.sampleTime, grid.beatInterval * rate) }
        }
        #expect(beats.count >= 10)
        #expect(skipped >= 1)
        for (earlier, later) in zip(beats, beats.dropFirst()) {
            let gap = Double(later.sampleTime - earlier.sampleTime)
            let larger = max(earlier.interval, later.interval)
            // The gap rule: 3/4 of the shorter of the two beats' intervals.
            #expect(gap >= 0.75 * min(earlier.interval, later.interval) - 1)
            #expect(gap <= 2.0 * larger)
        }
    }

    @Test func aSlowerTempoSkipsANewBeatCloserThanThreeQuartersOfTheOldBeat() {
        let fast = TrackGrid(offset: 0, bpm: 120, beatsPerBar: 4)
        let slow = TrackGrid(offset: 0, bpm: 100, beatsPerBar: 4)
        var clock = clock()
        let before = clock.beats(before: clock.sampleTime(forFileTime: 1.7), notBefore: start, endTime: 100, grid: fast, accents: [1])
        let after = clock.beats(before: clock.sampleTime(forFileTime: 3.1), notBefore: start, endTime: 100, grid: slow, accents: [1])
        #expect(before.last?.sampleTime == clock.sampleTime(forFileTime: 1.5))
        // 1.8 is 0.3 s after 1.5, less than 3/4 of the faster tempo's 0.5 s beat: skipped.
        #expect(after.map(\.sampleTime) == [2.4, 3.0].map { clock.sampleTime(forFileTime: $0) })
        // The skipped beat still counts: 2.4 is beat 4 of the new grid, so beat 1, accented.
        #expect(after.map(\.beat) == [1, 2])
        #expect(after.map(\.isAccented) == [true, false])
    }

    @Test func aMovedOffsetSkipsANewBeatCloserThanThreeQuartersOfABeat() {
        let grid = TrackGrid(offset: 0, bpm: 120, beatsPerBar: 4)
        let moved = TrackGrid(offset: 0.3, bpm: 120, beatsPerBar: 4)
        var clock = clock()
        _ = clock.beats(before: clock.sampleTime(forFileTime: 1.7), notBefore: start, endTime: 100, grid: grid, accents: [1])
        let after = clock.beats(before: clock.sampleTime(forFileTime: 2.9), notBefore: start, endTime: 100, grid: moved, accents: [1])
        // 1.8 is 0.3 s after the last click at 1.5: skipped; 2.3 is beat 1 of the moved grid.
        #expect(after.map(\.sampleTime) == [2.3, 2.8].map { clock.sampleTime(forFileTime: $0) })
        #expect(after.map(\.beat) == [1, 2])
    }

    @Test func aSmallOffsetNudgeEarlierSkipsNothing() {
        let grid = TrackGrid(offset: 0.48, bpm: 120, beatsPerBar: 4)
        let nudged = TrackGrid(offset: 0.47, bpm: 120, beatsPerBar: 4)
        var clock = clock()
        _ = clock.beats(before: clock.sampleTime(forFileTime: 2.2), notBefore: start, endTime: 100, grid: grid, accents: [1])
        let after = clock.beats(before: clock.sampleTime(forFileTime: 3.7), notBefore: start, endTime: 100, grid: nudged, accents: [1])
        #expect(after.map(\.sampleTime) == [2.47, 2.97, 3.47].map { clock.sampleTime(forFileTime: $0) })
        #expect(after.map(\.beat) == [1, 2, 3])
    }

    @Test func theSameGridEveryCallReturnsEveryBeat() {
        let grid = TrackGrid(offset: 0.48, bpm: 137, beatsPerBar: 4)
        var clock = clock(startTime: 30)
        var beats: [ScheduledBeat] = []
        var now = start
        while now < clock.sampleTime(forFileTime: 40) {
            beats += clock.beats(
                before: now + Int64(0.150 * rate), notBefore: now + Int64(0.005 * rate),
                endTime: 100, grid: grid, accents: [1]
            )
            now += Int64(0.025 * rate)
        }
        let first = grid.firstIndex(atOrAfter: clock.fileTime(atSampleTime: start + Int64(0.005 * rate)))
        let expected = (first..<(first + beats.count)).map { clock.sampleTime(forFileTime: grid.time(ofBeat: $0)) }
        #expect(beats.count >= 22)
        #expect(beats.map(\.sampleTime) == expected)
    }

    /// The engine's loop: a call every 25 ms, handing out beats 150 ms ahead, from a run mid-file.
    private func run(
        _ clock: inout TrackBeatClock, from now: Int64, ticks: Int, grid: (Int) -> TrackGrid
    ) -> [(sampleTime: Int64, interval: Double, beat: Int)] {
        var beats: [(sampleTime: Int64, interval: Double, beat: Int)] = []
        for tick in 0..<ticks {
            let now = now + Int64(tick) * Int64(0.025 * rate)
            let grid = grid(tick)
            beats += clock.beats(
                before: now + Int64(0.150 * rate), notBefore: now + Int64(0.005 * rate),
                endTime: 1_000, grid: grid, accents: [1]
            ).map { ($0.sampleTime, grid.beatInterval * rate, $0.beat) }
        }
        return beats
    }

    @Test(arguments: [1, -1])
    func aHeldTempoStepperNeverStuttersAndSettlesWithinABeat(step: Int) {
        // 10 steps a second (every 4th call) for 3 seconds, then the final tempo for 3 seconds.
        let startTime = 95.3
        var clock = clock(startTime: startTime)
        let finalBPM = 120 + 30 * step
        let held = 120, settled = 240
        let grid: (Int) -> TrackGrid = { tick in
            let bpm = tick < held ? 120 + step * (tick / 4) : finalBPM
            return TrackGrid(offset: 0.48, bpm: bpm, beatsPerBar: 4)
        }
        let beats = run(&clock, from: start, ticks: held + settled, grid: grid)
        for (earlier, later) in zip(beats, beats.dropFirst()) {
            let gap = Double(later.sampleTime - earlier.sampleTime)
            #expect(gap >= 0.75 * min(earlier.interval, later.interval) - 1)
            // Never silent for two beats of either tempo.
            #expect(gap < 2 * max(earlier.interval, later.interval))
        }
        // After the last change every beat is on the final grid, numbered from the offset.
        let final = TrackGrid(offset: 0.48, bpm: finalBPM, beatsPerBar: 4)
        let lastChange = start + Int64(held) * Int64(0.025 * rate)
        let afterChange = beats.filter { $0.sampleTime > lastChange + Int64(0.150 * rate) }
        #expect(afterChange.count >= 4)
        for beat in afterChange {
            let index = final.firstIndex(atOrAfter: clock.fileTime(atSampleTime: beat.sampleTime))
            #expect(clock.sampleTime(forFileTime: final.time(ofBeat: index)) == beat.sampleTime)
            #expect(beat.beat == final.barBeat(ofBeat: index))
        }
        if let first = afterChange.first, let lastBefore = beats.last(where: { $0.sampleTime <= lastChange + Int64(0.150 * rate) }) {
            #expect(Double(first.sampleTime - lastBefore.sampleTime) < 0.75 * lastBefore.interval + final.beatInterval * rate + 1)
        }
    }

    @Test func aHeldOffsetStepperKeepsEveryClick() {
        // 0.01 s earlier ten times a second at 120 BPM: the click comes 0.05 s early each beat.
        var clock = clock(startTime: 40)
        let held = 160
        let beats = run(&clock, from: start, ticks: held) { tick in
            TrackGrid(offset: 1.0 - 0.01 * Double(tick / 4), bpm: 120, beatsPerBar: 4)
        }
        let gaps = zip(beats, beats.dropFirst()).map { Double($1.sampleTime - $0.sampleTime) / rate }
        #expect(beats.count >= 8)
        #expect(gaps.allSatisfy { $0 > 0.40 && $0 < 0.55 })
    }

    @Test func aBeatBeforeTheEarliestIsDropped() {
        let grid = TrackGrid(offset: 0, bpm: 120, beatsPerBar: 4)
        var clock = clock()
        let beats = clock.beats(
            before: clock.sampleTime(forFileTime: 2.2), notBefore: clock.sampleTime(forFileTime: 0.7),
            endTime: 100, grid: grid, accents: [1]
        )
        #expect(beats.map(\.sampleTime) == [1.0, 1.5, 2.0].map { clock.sampleTime(forFileTime: $0) })
        #expect(beats.map(\.beat) == [3, 4, 1])
    }

    @Test func aTempoChangeDuringTheCountInKeepsItOnTheGridFromTheOffset() {
        let fast = TrackGrid(offset: 0.48, bpm: 120, beatsPerBar: 4)
        let slow = TrackGrid(offset: 0.48, bpm: 100, beatsPerBar: 4)
        var clock = clock(startTime: fast.startTime(countIn: .twoBars), firstClickIndex: fast.firstClickIndex(countIn: .twoBars))
        let before = clock.beats(
            before: clock.sampleTime(forFileTime: -2.9), notBefore: start, endTime: 100, grid: fast, accents: [1]
        )
        // -3.52 and -3.02.
        #expect(before.map(\.sampleTime) == (-8...(-7)).map { clock.sampleTime(forFileTime: fast.time(ofBeat: $0)) })
        let after = clock.beats(
            before: clock.sampleTime(forFileTime: 0.48) + 1, notBefore: start, endTime: 100, grid: slow, accents: [1]
        )
        // Counted back from the offset at 0.6 s a beat; -3.12 is too close to -3.02 and is skipped.
        #expect(after.map(\.sampleTime) == (-5...0).map { clock.sampleTime(forFileTime: slow.time(ofBeat: $0)) })
        #expect(after.map(\.beat) == [4, 1, 2, 3, 4, 1])
        #expect(after.last?.sampleTime == clock.sampleTime(forFileTime: 0.48))
    }

    @Test(arguments: [44_100.0, 48_000.0])
    func beatTimesDoNotDriftOverTenMinutes(sampleRate: Double) {
        let grid = TrackGrid(offset: 0.48, bpm: 137, beatsPerBar: 4)
        var clock = TrackBeatClock(sampleRate: sampleRate, startSampleTime: start, startTime: 0, firstClickIndex: 0)
        var beats: [ScheduledBeat] = []
        let step = Int64(0.025 * sampleRate)
        var now = start
        while beats.count <= 1370 {
            beats += clock.beats(
                before: now + Int64(0.150 * sampleRate), notBefore: now + Int64(0.005 * sampleRate),
                endTime: 1_000, grid: grid, accents: [1]
            )
            now += step
        }
        let exact = Double(start) + (0.48 + 1370 * 60 / 137) * sampleRate
        #expect(abs(Double(beats[1370].sampleTime) - exact) <= 1)
    }

    @Test func noBeatAtOrAfterTheEndOfTheFile() {
        let grid = TrackGrid(offset: 0, bpm: 120, beatsPerBar: 4)
        var clock = clock()
        let beats = clock.beats(before: clock.sampleTime(forFileTime: 5), notBefore: start, endTime: 2.0, grid: grid, accents: [1])
        let more = clock.beats(before: clock.sampleTime(forFileTime: 10), notBefore: start, endTime: 2.0, grid: grid, accents: [1])
        #expect(beats.map(\.sampleTime) == [0, 0.5, 1.0, 1.5].map { clock.sampleTime(forFileTime: $0) })
        #expect(more.isEmpty)
    }

    @Test func aTimeSignatureChangeTakesTheBarFromTheOffset() {
        let fourFour = TrackGrid(offset: 0.48, bpm: 120, beatsPerBar: 4)
        let threeFour = TrackGrid(offset: 0.48, bpm: 120, beatsPerBar: 3)
        var clock = clock()
        let before = clock.beats(before: clock.sampleTime(forFileTime: 3.2), notBefore: start, endTime: 100, grid: fourFour, accents: [1])
        let after = clock.beats(before: clock.sampleTime(forFileTime: 3.6), notBefore: start, endTime: 100, grid: threeFour, accents: [1])
        #expect(before.map(\.beat) == [1, 2, 3, 4, 1, 2])
        #expect(after.map(\.sampleTime) == [clock.sampleTime(forFileTime: threeFour.time(ofBeat: 6))])
        #expect(after.first?.beat == threeFour.barBeat(ofBeat: 6))
        #expect(after.first?.beat == 1)
        #expect(after.first?.isAccented == true)
    }
}
