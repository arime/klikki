import Foundation
import Testing
@testable import Metronome

/// Which row a hold on a setlist's view's list takes (8.3): only the songs' rows, counted from
/// the first song, never the pills above them.
@MainActor
struct ListHoldDragTests {
    @Test func aRowOfTheHeldSectionIsTakenAtItsPlace() {
        #expect(ListHoldDrag.index(of: IndexPath(item: 0, section: 1), heldSection: 1) == 0)
        #expect(ListHoldDrag.index(of: IndexPath(item: 5, section: 1), heldSection: 1) == 5)
    }

    @Test func aRowOfAnotherSectionIsNotTaken() {
        #expect(ListHoldDrag.index(of: IndexPath(item: 0, section: 0), heldSection: 1) == nil)
        #expect(ListHoldDrag.index(of: IndexPath(item: 3, section: 2), heldSection: 1) == nil)
    }
}
