import CoreGraphics
import Testing
@testable import Metronome

/// A tap outside the focused field's box puts the keyboard away; one inside it keeps it (8).
struct KeyboardTapTests {
    private let field = CGRect(x: 0, y: 0, width: 342, height: 46)

    @Test func aTapOutsideTheFieldPutsTheKeyboardAway() {
        #expect(KeyboardTap.putsKeyboardAway(at: CGPoint(x: 100, y: 200), fieldBounds: field))
        #expect(KeyboardTap.putsKeyboardAway(at: CGPoint(x: 100, y: -1), fieldBounds: field))
    }

    @Test func aTapInsideTheFieldKeepsIt() {
        // The cursor's place in the text, and the ⓧ at the field's end.
        #expect(!KeyboardTap.putsKeyboardAway(at: CGPoint(x: 100, y: 23), fieldBounds: field))
        #expect(!KeyboardTap.putsKeyboardAway(at: CGPoint(x: 330, y: 23), fieldBounds: field))
    }

    @Test func withNoFieldsKeyboardUpATapDoesNothingToIt() {
        #expect(!KeyboardTap.putsKeyboardAway(at: CGPoint(x: 100, y: 200), fieldBounds: nil))
    }
}
