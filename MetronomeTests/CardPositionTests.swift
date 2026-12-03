import Testing
@testable import Metronome

/// Where a row sits in a library card (8): the ends carry the card's corners, and every row but
/// the last has a divider below it.
struct CardPositionTests {
    @Test func onlyTheLastRowHasNoDividerBelowIt() {
        let lasts = (0..<4).map { CardPosition(index: $0, count: 4).isLast }
        #expect(lasts == [false, false, false, true])
    }

    @Test func onlyTheFirstRowHasTheTopCorners() {
        let firsts = (0..<4).map { CardPosition(index: $0, count: 4).isFirst }
        #expect(firsts == [true, false, false, false])
    }

    @Test func aSingleRowIsBothEnds() {
        let position = CardPosition(index: 0, count: 1)
        #expect(position.isFirst)
        #expect(position.isLast)
    }
}
