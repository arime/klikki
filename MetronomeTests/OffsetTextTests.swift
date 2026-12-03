import Testing
@testable import Metronome

struct OffsetTextTests {
    /// A 222 s file: hundredths 0...22200.
    private let range = 0...22200

    @Test func theOffsetIsShownInSecondsWithTwoDecimals() {
        #expect(OffsetText.shown(48) == "0.48")
        #expect(OffsetText.shown(5) == "0.05")
        #expect(OffsetText.shown(2540) == "25.40")
        #expect(OffsetText.shown(0) == "0.00")
    }

    @Test func asManyWholeSecondDigitsAsTheLongestOffsetHas() {
        #expect(OffsetText.maxIntegerDigits(for: range) == 3)
        #expect(OffsetText.maxIntegerDigits(for: 0...950) == 1)
        #expect(OffsetText.filtered("12345", maxIntegerDigits: 3) == "123")
    }

    @Test func digitsAndOneSeparatorAreKeptWithAtMostTwoDecimals() {
        #expect(OffsetText.filtered("0.75", maxIntegerDigits: 3) == "0.75")
        #expect(OffsetText.filtered("0.756", maxIntegerDigits: 3) == "0.75")
        #expect(OffsetText.filtered("1.2.3", maxIntegerDigits: 3) == "1.23")
        #expect(OffsetText.filtered("a1-b2", maxIntegerDigits: 3) == "12")
        #expect(OffsetText.filtered("١٢", maxIntegerDigits: 3) == "")
    }

    @Test func aCommaIsTheSeparatorTooAndIsShownAsAPoint() {
        #expect(OffsetText.filtered("0,75", maxIntegerDigits: 3) == "0.75")
        #expect(OffsetText.filtered("1,", maxIntegerDigits: 3) == "1.")
        #expect(OffsetText.filtered("1,2.3", maxIntegerDigits: 3) == "1.23")
    }

    @Test func theFirstCharacterTypedReplacesTheOffsetShown() {
        #expect(OffsetText.firstEdit("0.507", shown: "0.50", maxIntegerDigits: 3) == "7")
        #expect(OffsetText.firstEdit("0.50,", shown: "0.50", maxIntegerDigits: 3) == ".")
        // Deleting edits the offset shown.
        #expect(OffsetText.firstEdit("0.5", shown: "0.50", maxIntegerDigits: 3) == "0.5")
    }

    @Test func nothingOrNoNumberTypedLeavesTheOffsetItHad() {
        #expect(OffsetText.committed("", before: 48, range: range) == 48)
        #expect(OffsetText.committed(".", before: 48, range: range) == 48)
        #expect(OffsetText.committed(",", before: 48, range: range) == 48)
        #expect(OffsetText.committed("x", before: 48, range: range) == 48)
    }

    @Test func anOffsetInTheRangeIsSetAsTyped() {
        #expect(OffsetText.committed("0.75", before: 48, range: range) == 75)
        #expect(OffsetText.committed("0,75", before: 48, range: range) == 75)
        #expect(OffsetText.committed("1.5", before: 48, range: range) == 150)
        #expect(OffsetText.committed("2", before: 48, range: range) == 200)
        #expect(OffsetText.committed("3.", before: 48, range: range) == 300)
        #expect(OffsetText.committed(".5", before: 48, range: range) == 50)
        #expect(OffsetText.committed("0", before: 48, range: range) == 0)
    }

    @Test func anOffsetPastTheFileGoesToItsEnd() {
        #expect(OffsetText.committed("999", before: 48, range: range) == 22200)
        #expect(OffsetText.committed("222.01", before: 48, range: range) == 22200)
        #expect(OffsetText.committed("5", before: 48, range: 0...420) == 420)
    }

    @Test func aFileOfUnknownLengthTakesAnyOffset() {
        #expect(OffsetText.committed("99999.99", before: 48, range: 0...Int.max) == 9_999_999)
    }
}
