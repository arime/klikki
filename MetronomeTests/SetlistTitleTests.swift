import CoreGraphics
import Testing
@testable import Metronome

/// When a setlist's view shows its name small in the top row (8.3): once the large title has
/// scrolled up past the line where the list is cut under the top row.
struct SetlistTitleTests {
    /// A one-line title, 36 pt tall, 2 pt below the top of the list's content.
    private let titleBottom: CGFloat = 38

    @Test func atRestTheLargeTitleShows() {
        #expect(!SetlistTitle.showsSmallTitle(scrolled: 0, titleBottom: titleBottom))
    }

    @Test func pulledDownPastTheTopTheLargeTitleShows() {
        #expect(!SetlistTitle.showsSmallTitle(scrolled: -40, titleBottom: titleBottom))
    }

    @Test func justBeforeTheLargeTitleHasGoneTheTopRowStaysEmpty() {
        #expect(!SetlistTitle.showsSmallTitle(scrolled: 37.5, titleBottom: titleBottom))
    }

    @Test func asTheLargeTitleGoesTheSmallTitleShows() {
        #expect(SetlistTitle.showsSmallTitle(scrolled: 38, titleBottom: titleBottom))
    }

    @Test func pastTheLargeTitleTheSmallTitleShows() {
        #expect(SetlistTitle.showsSmallTitle(scrolled: 600, titleBottom: titleBottom))
    }

    @Test func aTwoLineTitleGoesLater() {
        #expect(!SetlistTitle.showsSmallTitle(scrolled: 60, titleBottom: 74))
        #expect(SetlistTitle.showsSmallTitle(scrolled: 74, titleBottom: 74))
    }

    @Test func scrollingBackBringsTheLargeTitleBack() {
        let shown = [600, 74, 38, 37, 0].map { SetlistTitle.showsSmallTitle(scrolled: $0, titleBottom: titleBottom) }
        #expect(shown == [true, true, true, false, false])
    }

    @Test func beforeTheTitleIsMeasuredTheSmallTitleDoesNotShow() {
        #expect(!SetlistTitle.showsSmallTitle(scrolled: 0, titleBottom: 0))
    }
}
