import CoreGraphics
import Testing
@testable import Metronome

/// The beat dots under the knob (6.5) and what VoiceOver reads for them (13).
struct BeatDotsTests {
    @Test func sixBeatsOrFewerHave24PointDots() {
        for signature in [TimeSignature.twoFour, .threeFour, .fourFour, .fiveFour, .sixEight] {
            let style = BeatDotRow.style(for: signature)
            #expect(style.dotSize == 24)
            #expect(style.soundingSize == 28)
            #expect(style.ringWidth == 2.5)
        }
        #expect(BeatDotRow.naturalGaps(for: .fourFour) == [16, 16, 16])
        #expect(BeatDotRow.width(for: .fourFour, availableWidth: 342) == 144)
    }

    @Test func sixEightStandsInTwoGroupsOfThree() {
        #expect(TimeSignature.allCases.filter(\.groupsInThrees) == [.sixEight, .nineEight, .twelveEight])
        #expect(BeatDotRow.naturalGaps(for: .sixEight) == [10, 10, 22, 10, 10])
        #expect(BeatDotRow.width(for: .sixEight, availableWidth: 342) == 206)
    }

    @Test func sevenBeatsHave20PointDots() {
        let style = BeatDotRow.style(for: .sevenEight)
        #expect(style.dotSize == 20)
        #expect(style.soundingSize == 24)
        #expect(style.ringWidth == 2)
        #expect(BeatDotRow.naturalGaps(for: .sevenEight) == Array(repeating: 14, count: 6))
        #expect(BeatDotRow.width(for: .sevenEight, availableWidth: 342) == 224)
    }

    @Test func nineAndTwelveBeatsHave16PointDotsInGroups() {
        for signature in [TimeSignature.nineEight, .twelveEight] {
            let style = BeatDotRow.style(for: signature)
            #expect(style.dotSize == 16)
            #expect(style.soundingSize == 20)
            #expect(style.ringWidth == 2)
        }
        #expect(BeatDotRow.naturalGaps(for: .nineEight) == [7, 7, 16, 7, 7, 16, 7, 7])
        #expect(BeatDotRow.width(for: .nineEight, availableWidth: 342) == 218)
        #expect(BeatDotRow.width(for: .twelveEight, availableWidth: 342) == 296)
    }

    @Test func theGlowScalesWithTheDot() {
        #expect(BeatDotRow.style(for: .fourFour).glowRadius == 12)
        #expect(BeatDotRow.style(for: .sevenEight).glowRadius == 10)
        #expect(BeatDotRow.style(for: .twelveEight).glowRadius == 8)
    }

    @Test func onlyAnAccentedSoundingDotGrows() {
        for signature in [TimeSignature.fourFour, .sevenEight, .twelveEight] {
            let style = BeatDotRow.style(for: signature)
            #expect(BeatDotRow.drawnSize(style: style, isSounding: true, looksAccented: true) == style.soundingSize)
            #expect(BeatDotRow.drawnSize(style: style, isSounding: true, looksAccented: false) == style.dotSize)
            #expect(BeatDotRow.drawnSize(style: style, isSounding: false, looksAccented: true) == style.dotSize)
        }
    }

    @Test func theDialMarksAnAccentedBeatMoreStrongly() {
        #expect(DialBeat.glowPeak(accented: false) == 0.30)
        #expect(DialBeat.glowPeak(accented: true) == 0.50)
        #expect(DialBeat.numberPulse(accented: false) == 1.04)
        #expect(DialBeat.numberPulse(accented: true) == 1.06)
    }

    @Test func theRowIsAsTallAsTheTallestSoundingDot() {
        let tallest = TimeSignature.allCases.map { BeatDotRow.style(for: $0).soundingSize }.max()
        #expect(tallest == 28)
        #expect(MetronomeLayout.dotRowHeight == 28)
    }

    @Test func onANarrowScreenTheGapsShrinkAlike() {
        // A 320 pt screen leaves 288 pt between its 16 pt margins.
        let gaps = BeatDotRow.gaps(for: .twelveEight, availableWidth: 288)
        let scale = 96.0 / 104
        #expect(gaps.count == 11)
        #expect(abs(gaps[0] - 7 * scale) < 0.0001)
        #expect(abs(gaps[2] - 16 * scale) < 0.0001)
        #expect(abs(BeatDotRow.width(for: .twelveEight, availableWidth: 288) - 288) < 0.0001)
        // The larger dots shrink their gaps the same way.
        let sevenGaps = BeatDotRow.gaps(for: .sevenEight, availableWidth: 200)
        #expect(abs(sevenGaps[0] - 60.0 / 6) < 0.0001)
        #expect(abs(BeatDotRow.width(for: .sevenEight, availableWidth: 200) - 200) < 0.0001)
    }

    @Test func aRowThatFitsKeepsItsGaps() {
        #expect(BeatDotRow.gaps(for: .fourFour, availableWidth: 288) == [16, 16, 16])
        #expect(BeatDotRow.gaps(for: .twelveEight, availableWidth: 296) == BeatDotRow.naturalGaps(for: .twelveEight))
    }

    @Test func theDotsReadTheAccents() {
        #expect(BeatDotRow.spokenAccents([1, 5], beats: 7) == "Accents, beats 1 and 5")
        #expect(BeatDotRow.spokenAccents([1, 3, 5], beats: 7) == "Accents, beats 1, 3 and 5")
        #expect(BeatDotRow.spokenAccents([1], beats: 4) == "Accents, beat 1")
        #expect(BeatDotRow.spokenAccents([1, 2, 3, 4], beats: 4) == "Accents, every beat")
        #expect(BeatDotRow.spokenAccents([], beats: 4) == "Accents, none")
    }
}
