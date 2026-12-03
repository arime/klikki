import Testing
@testable import Metronome

/// A song's position number in a setlist's view and editor (8.3, 9.2).
struct SetlistNumberTests {
    @Test func numbersHaveTwoDigits() {
        #expect(SetlistNumber.text(1) == "01")
        #expect(SetlistNumber.text(9) == "09")
        #expect(SetlistNumber.text(42) == "42")
    }

    @Test func aHundredHasThree() {
        #expect(SetlistNumber.text(100) == "100")
    }
}
