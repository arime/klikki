import CoreGraphics
import Foundation
import Testing
@testable import Metronome

/// Where a row dragged by its handle in the setlist editor goes (9.2).
struct EditorDragTests {
    private let row: CGFloat = 72

    @Test func lessThanHalfARowStaysInPlace() {
        #expect(EditorDrag.place(from: 3, travel: 35, rowHeight: row, count: 8) == 3)
        #expect(EditorDrag.place(from: 3, travel: -35, rowHeight: row, count: 8) == 3)
    }

    @Test func pastHalfARowMovesOnePlace() {
        #expect(EditorDrag.place(from: 3, travel: 37, rowHeight: row, count: 8) == 4)
        #expect(EditorDrag.place(from: 3, travel: -37, rowHeight: row, count: 8) == 2)
    }

    /// A fast drag reports its place rarely: the row goes all the way to the finger at once.
    @Test func aFastDragCatchesUpWithTheFinger() {
        #expect(EditorDrag.place(from: 0, travel: 4 * 72 + 10, rowHeight: row, count: 8) == 4)
        #expect(EditorDrag.place(from: 7, travel: -5 * 72 - 40, rowHeight: row, count: 8) == 1)
    }

    @Test func theRowStopsAtEitherEnd() {
        #expect(EditorDrag.place(from: 2, travel: 20 * 72, rowHeight: row, count: 8) == 7)
        #expect(EditorDrag.place(from: 2, travel: -20 * 72, rowHeight: row, count: 8) == 0)
    }

    // MARK: - The held row

    @Test func theHeldRowFollowsTheFinger() {
        #expect(EditorDrag.offset(from: 3, travel: 50, rowHeight: row, count: 8) == 50)
        #expect(EditorDrag.offset(from: 3, travel: -101.5, rowHeight: row, count: 8) == -101.5)
        #expect(EditorDrag.offset(from: 3, travel: 0, rowHeight: row, count: 8) == 0)
    }

    @Test func theHeldRowCannotLeaveTheCard() {
        #expect(EditorDrag.offset(from: 2, travel: 20 * 72, rowHeight: row, count: 8) == 5 * row)
        #expect(EditorDrag.offset(from: 2, travel: -20 * 72, rowHeight: row, count: 8) == -2 * row)
        #expect(EditorDrag.offset(from: 0, travel: -30, rowHeight: row, count: 8) == 0)
        #expect(EditorDrag.offset(from: 7, travel: 30, rowHeight: row, count: 8) == 0)
        #expect(EditorDrag.offset(from: 0, travel: 30, rowHeight: row, count: 1) == 0)
    }

    // MARK: - The rows making way

    /// Dragged down from 1 to 4, the rows it passed each move up a place; the others stay.
    @Test func rowsPassedGoingDownMoveUpAPlace() {
        let shown = (0..<8).map { EditorDrag.shownIndex(of: $0, from: 1, to: 4) }
        #expect(shown == [0, 4, 1, 2, 3, 5, 6, 7])
    }

    /// Dragged up from 5 to 2, the rows it passed each move down a place; the others stay.
    @Test func rowsPassedGoingUpMoveDownAPlace() {
        let shown = (0..<8).map { EditorDrag.shownIndex(of: $0, from: 5, to: 2) }
        #expect(shown == [0, 1, 3, 4, 5, 2, 6, 7])
    }

    @Test func aRowBackInItsOwnPlaceMovesNothing() {
        let shown = (0..<5).map { EditorDrag.shownIndex(of: $0, from: 2, to: 2) }
        #expect(shown == [0, 1, 2, 3, 4])
    }

    /// Each place shows one row: the held row at its place, every other place the row that
    /// `shownIndex` puts there.
    @Test func eachPlaceShowsTheRowThatIsShownThere() {
        for start in 0..<5 {
            for place in 0..<5 {
                for slot in 0..<5 {
                    let row = EditorDrag.rowShown(at: slot, from: start, to: place)
                    #expect(EditorDrag.shownIndex(of: row, from: start, to: place) == slot, "\(start) \(place) \(slot)")
                }
            }
        }
    }

    /// A row making way comes into a place from the place it was shown at before: from below
    /// while the held row goes down past it, from above while it goes up, and back into its own
    /// place from the side the held row took it to.
    @Test func aRowMakingWayComesFromWhereItWas() {
        // Held row from 1 down to 4: row 3 is shown at 2, having come up from below.
        #expect(EditorDrag.entrySide(of: 3, at: 2, from: 1) == 1)
        // Held row from 5 up to 2: row 3 is shown at 4, having come down from above.
        #expect(EditorDrag.entrySide(of: 3, at: 4, from: 5) == -1)
        // The held row going back: row 3 returns to its place from above after making way up,
        // and from below after making way down.
        #expect(EditorDrag.entrySide(of: 3, at: 3, from: 1) == -1)
        #expect(EditorDrag.entrySide(of: 3, at: 3, from: 5) == 1)
    }

    /// The order shown while the row is held is the order written to the draft on release, for
    /// every start and place.
    @Test func theOrderWrittenIsTheOrderShown() {
        let ids = (0..<5).map { _ in UUID() }
        for start in ids.indices {
            for place in ids.indices {
                var shown = ids
                for index in ids.indices {
                    shown[EditorDrag.shownIndex(of: index, from: start, to: place)] = ids[index]
                }
                var draft = SetlistDraft(newWith: ids)
                draft.move(fromOffsets: [start], toOffset: EditorDrag.destination(from: start, to: place))
                #expect(draft.songIDs == shown, "from \(start) to \(place)")
            }
        }
    }

    // MARK: - Letting go

    /// Let go between two places, the row settles into the nearer one.
    @Test func theRowSettlesIntoTheNearerPlace() {
        #expect(EditorDrag.settleOffset(from: 3, travel: 100, rowHeight: row, count: 8) == 72)
        #expect(EditorDrag.settleOffset(from: 3, travel: 30, rowHeight: row, count: 8) == 0)
        #expect(EditorDrag.settleOffset(from: 3, travel: -110, rowHeight: row, count: 8) == -144)
    }

    // MARK: - Scrolling near the list's edges

    /// A list whose visible part runs from 100 to 600, the held row 72 tall.
    private func speed(rowTop: CGFloat, canGoUp: Bool = true, canGoDown: Bool = true) -> CGFloat {
        EditorDrag.scrollSpeed(
            rowTop: rowTop, rowHeight: row, visibleTop: 100, visibleBottom: 600,
            canGoUp: canGoUp, canGoDown: canGoDown
        )
    }

    @Test func aRowAwayFromTheEdgesScrollsNothing() {
        #expect(speed(rowTop: 300) == 0)
        #expect(speed(rowTop: 100 + EditorDrag.scrollZone) == 0)
        #expect(speed(rowTop: 600 - 72 - EditorDrag.scrollZone) == 0)
    }

    @Test func theListScrollsFasterTowardsItsEdges() {
        let half = EditorDrag.scrollZone / 2
        #expect(speed(rowTop: 100 + half) == -EditorDrag.maxScrollSpeed / 2)
        #expect(speed(rowTop: 100) == -EditorDrag.maxScrollSpeed)
        #expect(speed(rowTop: 600 - 72 - half) == EditorDrag.maxScrollSpeed / 2)
        #expect(speed(rowTop: 600 - 72) == EditorDrag.maxScrollSpeed)
    }

    @Test func aRowPastTheEdgeScrollsAtFullSpeed() {
        #expect(speed(rowTop: 60) == -EditorDrag.maxScrollSpeed)
        #expect(speed(rowTop: 580) == EditorDrag.maxScrollSpeed)
    }

    /// A row already at the card's first or last place takes the list no further that way.
    @Test func aRowAtTheCardsEndScrollsNoFurther() {
        #expect(speed(rowTop: 100, canGoUp: false) == 0)
        #expect(speed(rowTop: 600 - 72, canGoDown: false) == 0)
        #expect(speed(rowTop: 100, canGoDown: false) == -EditorDrag.maxScrollSpeed)
    }

    @Test func theScrollStopsAtTheContentsEnds() {
        #expect(EditorDrag.scrolledOffset(from: 50, by: -80, lowest: 0, highest: 900) == 0)
        #expect(EditorDrag.scrolledOffset(from: 880, by: 80, lowest: 0, highest: 900) == 900)
        #expect(EditorDrag.scrolledOffset(from: 300, by: 12.5, lowest: 0, highest: 900) == 312.5)
        // Content shorter than the list does not scroll.
        #expect(EditorDrag.scrolledOffset(from: 0, by: 40, lowest: 0, highest: -100) == 0)
    }

    @Test func theRowSettlesAtTheCardsEnds() {
        #expect(EditorDrag.settleOffset(from: 2, travel: 20 * 72, rowHeight: row, count: 8) == 5 * row)
        #expect(EditorDrag.settleOffset(from: 2, travel: -20 * 72, rowHeight: row, count: 8) == -2 * row)
    }

    // MARK: - How high a setlist's view's held row reaches (8.3)

    /// At rest the card is 60 pt down the list, under the pills: the held row reaches into the
    /// 20 pt gap above the card, up to the pills.
    @Test func theHeldRowReachesUpToThePills() {
        #expect(EditorDrag.reachTop(cardTop: 60, gap: 20) == 40)
        #expect(EditorDrag.reachTop(cardTop: 25, gap: 20) == 5)
    }

    /// With the pills scrolled away it is cut at the list's top, under the fixed top row.
    @Test func theHeldRowNeverReachesAboveTheList() {
        #expect(EditorDrag.reachTop(cardTop: 12, gap: 20) == 0)
        #expect(EditorDrag.reachTop(cardTop: -300, gap: 20) == 0)
    }
}
