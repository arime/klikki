import CoreGraphics
import Testing
@testable import Metronome

/// The dock's rows and widths (6.7, 6.12) and its mode switch (7.12, 13).
struct DockTests {
    /// The dock between the 24 pt margins of a 390 pt screen.
    private let designWidth: CGFloat = 342

    @Test func theDockIs228WithItsThreeRows() {
        let rows = DockLayout.topPadding + DockLayout.modeSwitchHeight + DockLayout.rowGap
            + DockLayout.contentRowHeight + DockLayout.rowGap + DockLayout.transportHeight + DockLayout.bottomPadding
        #expect(rows == DockLayout.height)
        #expect(DockLayout.height == 228)
        #expect(DockLayout.height == MetronomeLayout.dockHeight)
    }

    @Test func theTransportRowIs310AndThePill198() {
        #expect(DockLayout.innerWidth(dockWidth: designWidth) == 318)
        #expect(DockLayout.transportWidth(dockWidth: designWidth) == 310)
        #expect(DockLayout.startStopWidth(dockWidth: designWidth) == 198)
    }

    @Test func trackRowsAre306WithA206Line() {
        #expect(DockLayout.trackRowWidth(dockWidth: designWidth) == 306)
        #expect(DockLayout.timeSlotWidth == 40)
        #expect(DockLayout.timeGap == 10)
        #expect(DockLayout.progressLineWidth(dockWidth: designWidth) == 206)
    }

    @Test func trackContentFillsTheContentRow() {
        #expect(DockLayout.fileNameRowHeight + DockLayout.progressBarHeight <= DockLayout.contentRowHeight)
        #expect(DockLayout.progressBarHeight == 22)
    }

    @Test func theModeSwitchReadsMetronomeAndBackingTrack() {
        let off = DockModeSegment.segments(backingTracksOn: false, isPlaying: false)
        #expect(off.map(\.title) == ["Metronome", "Backing track"])
        #expect(off.map(\.isSelected) == [true, false])
        #expect(off.map(\.backingTracksOn) == [false, true])
        #expect(off.map(\.isDimmed) == [false, false])

        let on = DockModeSegment.segments(backingTracksOn: true, isPlaying: false)
        #expect(on.map(\.isSelected) == [false, true])
    }

    @Test func theModeSwitchIsDimmedWhilePlaying() {
        let playing = DockModeSegment.segments(backingTracksOn: true, isPlaying: true)
        #expect(playing.map(\.isDimmed) == [true, true])
    }
}
