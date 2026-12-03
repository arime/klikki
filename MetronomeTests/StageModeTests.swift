import CoreGraphics
import Foundation
import Testing
@testable import Metronome

@Suite struct StageModeTests {
    private let a = UUID(), b = UUID(), c = UUID(), x = UUID()

    private func song(
        _ id: UUID, _ name: String = "Song", bpm: Int = 120, _ signature: TimeSignature = .fourFour,
        track: BackingTrack? = nil
    ) -> Song {
        Song(
            id: id, name: name, settings: MetronomeSettings(bpm: bpm, timeSignature: signature, accents: [1]),
            track: track)
    }

    private var setlist: Setlist {
        Setlist(id: UUID(), name: "Friday", songIDs: [a, b, c], lastUsed: .distantPast)
    }

    private var songs: [Song] { [song(a), song(b), song(c)] }

    // MARK: The active song

    @Test func theLoadedSongIsActiveWhenItCameFromThisSetlist() {
        let setlist = setlist
        #expect(StageMode.activeSongID(in: setlist, loadedSongID: b, loadedFromSetlistID: setlist.id) == b)
    }

    @Test func noSongIsActiveWhenTheLoadedSongCameFromElsewhere() {
        let setlist = setlist
        #expect(StageMode.activeSongID(in: setlist, loadedSongID: b, loadedFromSetlistID: UUID()) == nil)
        #expect(StageMode.activeSongID(in: setlist, loadedSongID: b, loadedFromSetlistID: nil) == nil)
        #expect(StageMode.activeSongID(in: setlist, loadedSongID: nil, loadedFromSetlistID: nil) == nil)
        #expect(StageMode.activeSongID(in: setlist, loadedSongID: x, loadedFromSetlistID: setlist.id) == nil)
    }

    @Test func onlyAStoppedSetlistWithSongsCanBeEntered() {
        #expect(!StageMode.canEnter(songCount: 0, isPlaying: false))
        #expect(!StageMode.canEnter(songCount: 3, isPlaying: true))
        #expect(StageMode.canEnter(songCount: 3, isPlaying: false))
    }

    // MARK: Playing

    @Test func aTapWhileStoppedStartsThatSong() {
        #expect(StageMode.tap(on: c, playingSongID: nil, isPlaying: false) == .start(c))
    }

    @Test func aTapOnThePlayingTileStops() {
        #expect(StageMode.tap(on: b, playingSongID: b, isPlaying: true) == .stop)
    }

    @Test func otherTilesDoNothingWhileOnePlays() {
        #expect(StageMode.tap(on: a, playingSongID: b, isPlaying: true) == .nothing)
    }

    @Test func aSongPlayingWithoutATileLeavesDoneWorking() {
        #expect(StageMode.tap(on: a, playingSongID: nil, isPlaying: true) == .nothing)
        #expect(StageMode.canLeave(playingSongID: nil))
        let tiles = StageMode.tiles(for: songs, activeSongID: nil, isPlaying: true, backingTracksOn: true)
        #expect(tiles.map(\.isDimmed) == [true, true, true])
        #expect(tiles.map(\.mark) == [.none, .none, .none])
    }

    @Test func doneDoesNothingWhileATilePlays() {
        #expect(!StageMode.canLeave(playingSongID: b))
    }

    // MARK: Tiles

    @Test func tilesAreNumberedInTheSetlistsOrder() {
        let tiles = StageMode.tiles(for: songs, activeSongID: nil, isPlaying: false, backingTracksOn: true)
        #expect(tiles.map(\.number) == [1, 2, 3])
        #expect(tiles.map(\.id) == [a, b, c])
    }

    @Test func stoppedTheActiveTileIsMarked() {
        let tiles = StageMode.tiles(for: songs, activeSongID: b, isPlaying: false, backingTracksOn: true)
        #expect(tiles.map(\.mark) == [.none, .active, .none])
        #expect(tiles.map(\.isDimmed) == [false, false, false])
    }

    @Test func playingOnlyThePlayingTileIsUndimmed() {
        let tiles = StageMode.tiles(for: songs, activeSongID: c, isPlaying: true, backingTracksOn: true)
        #expect(tiles.map(\.mark) == [.none, .none, .playing])
        #expect(tiles.map(\.isDimmed) == [true, true, false])
    }

    @Test func noActiveSongMarksNothing() {
        let tiles = StageMode.tiles(for: songs, activeSongID: nil, isPlaying: false, backingTracksOn: true)
        #expect(tiles.map(\.mark) == [.none, .none, .none])
    }

    @Test func aTileReadsNumberNameTempoAndState() {
        let track = BackingTrack(fileID: UUID(), fileName: "Bridges.m4a", offset: 0)
        let songs = [
            song(a, "Harbour Lights", bpm: 96),
            song(b, "Copper Sky", bpm: 120),
            song(c, "Seven Bridges", bpm: 168, .sevenEight, track: track),
        ]
        let stopped = StageMode.tiles(for: songs, activeSongID: b, isPlaying: false, backingTracksOn: true)
        #expect(stopped[0].accessibilityLabel == "1, Harbour Lights, 96 beats per minute, 4/4")
        #expect(stopped[1].accessibilityLabel == "2, Copper Sky, 120 beats per minute, 4/4, loaded")
        let playing = StageMode.tiles(for: songs, activeSongID: c, isPlaying: true, backingTracksOn: true)
        #expect(
            playing[2].accessibilityLabel
                == "3, Seven Bridges, 168 beats per minute, 7/8, backing track, playing")
    }

    private var trackSongs: [Song] {
        let track = BackingTrack(fileID: UUID(), fileName: "Bridges.m4a", offset: 0)
        return [song(a, "Harbour Lights"), song(b, "Seven Bridges", bpm: 168, .sevenEight, track: track)]
    }

    @Test func aTileWithATrackShowsTheMarkOnlyWithBackingTracksOn() {
        for (activeSongID, isPlaying) in [(nil, false), (b, false), (b, true)] as [(UUID?, Bool)] {
            let on = StageMode.tiles(
                for: trackSongs, activeSongID: activeSongID, isPlaying: isPlaying, backingTracksOn: true)
            #expect(on.map(\.showsTrackMark) == [false, true])
            let off = StageMode.tiles(
                for: trackSongs, activeSongID: activeSongID, isPlaying: isPlaying, backingTracksOn: false)
            #expect(off.map(\.showsTrackMark) == [false, false])
        }
    }

    @Test func withBackingTracksOffATileDoesNotReadBackingTrack() {
        let off = StageMode.tiles(for: trackSongs, activeSongID: b, isPlaying: true, backingTracksOn: false)
        #expect(off[1].accessibilityLabel == "2, Seven Bridges, 168 beats per minute, 7/8, playing")
        let on = StageMode.tiles(for: trackSongs, activeSongID: nil, isPlaying: false, backingTracksOn: true)
        #expect(on[1].accessibilityLabel == "2, Seven Bridges, 168 beats per minute, 7/8, backing track")
    }

    @Test func theTrackTimeReadsPlaceAndLength() {
        #expect(StageTile.trackTimeLabel(31.7, of: 222) == "0:31 / 3:42")
        let time = StageTrackTime(time: 31.7, length: 222, countdown: nil)
        #expect(time.elapsed == "0:31")
        #expect(time.isCountdown == false)
        #expect(time.length == "3:42")
        #expect(time.label == "0:31 / 3:42")
    }

    @Test func theCountdownStandsInTheElapsedTimesPlace() {
        let time = StageTrackTime(time: 0, length: 222, countdown: 4)
        #expect(time.elapsed == "4")
        #expect(time.isCountdown)
        #expect(time.length == "3:42")
        #expect(time.label == "4 / 3:42")
        // Also once the file has started under it.
        #expect(StageTrackTime(time: 0.3, length: 222, countdown: 1).elapsed == "1")
    }

    /// The elapsed part's slot is the length's label with every digit 0: elapsed time never passes
    /// the length, and digits are of equal width, so every elapsed time and countdown fits it.
    @Test func theElapsedSlotIsAsWideAsTheLength() {
        #expect(StageTrackTime(time: 0, length: 222, countdown: 4).slotTemplate == "0:00")
        #expect(StageTrackTime(time: 5, length: 754, countdown: nil).slotTemplate == "00:00")
        #expect(StageTrackTime(time: 5, length: 3725, countdown: nil).slotTemplate == "00:00")
        #expect(StageTrackTime(time: 5, length: 6000, countdown: nil).slotTemplate == "000:00")
        #expect(StageTrackTime(time: 0, length: 222, countdown: 12).elapsed.count <= 3)
    }

    // MARK: Layout

    /// Scrolled to the top; the switch scrolls with the tiles.
    @Test func theModeSwitchAndTheTilesStand24Apart() {
        #expect(StageLayout.titleTop == 6)
        #expect(StageLayout.titleRowHeight == 48)
        #expect(StageLayout.modeSwitchGap == 24)
        #expect(StageLayout.modeSwitchHeight == 40)
        #expect(StageLayout.modeSwitchHeight == DockLayout.modeSwitchHeight)
        #expect(StageLayout.tilesGap == 24)
        #expect(StageLayout.gridTop == 142)
        #expect(StageLayout.tileGap == 10)
        #expect(StageLayout.bottomPadding == 16)
    }

    // MARK: Scrolling to a started tile

    /// Row `index` of eight 112 pt rows, 10 pt apart, under the mode switch: 88 pt down the content,
    /// which is 1070 pt tall with the bottom padding.
    private func row(_ index: Int) -> ClosedRange<CGFloat> {
        let top = 88 + CGFloat(index) * 122
        return top...(top + 112)
    }

    private func scroll(
        top: CGFloat, height: CGFloat = 500, content: CGFloat = 1070, row index: Int, hasNext: Bool = true
    ) -> CGFloat? {
        StageScroll.target(
            visibleTop: top, visibleHeight: height, contentHeight: content, row: row(index),
            previousRow: index > 0 ? row(index - 1) : nil, nextRow: hasNext ? row(index + 1) : nil,
            isFirstRow: index == 0)
    }

    @Test func aVisibleRowDoesNotScroll() {
        #expect(scroll(top: 0, row: 1) == nil)
        #expect(scroll(top: 300, row: 3) == nil)
    }

    @Test func aVisibleRowWithTheNextCutOffScrollsUpToShowTheNext() {
        // Row 2 ends at 444 in view; row 3 ends at 566, past the bottom at 500: 566 + 16 - 500.
        #expect(scroll(top: 0, row: 2) == 82)
        // Row 4 ends at 688, in view; row 5, from 698 to 810, is entirely below the bottom at 690.
        #expect(scroll(top: 190, row: 4) == 326)
    }

    @Test func bothRowsInViewWithThePaddingHiddenDoNotScroll() {
        // Row 3 ends at 566 and the bottom is at 570: the padding below it is cut off.
        #expect(scroll(top: 70, row: 2) == nil)
        // Row 2 starts at 332 and the top is at 320: the padding above it is cut off.
        #expect(scroll(top: 320, row: 3) == nil)
    }

    @Test func aRowPartlyHiddenAtTheBottomScrollsUpWithTheNextRow() {
        // Row 3 ends at 566 and row 4 at 688; 16 pt below it is 704, 204 pt past the bottom.
        #expect(scroll(top: 0, row: 3) == 204)
    }

    @Test func theLastRowScrollsUpToTheBottomPadding() {
        #expect(scroll(top: 500, row: 7, hasNext: false) == 570)
    }

    @Test func aRowPartlyHiddenAtTheTopScrollsDownWithThePreviousRow() {
        // Row 3 starts at 454, above the top at 500; row 2 starts at 332, and 16 pt above it is 316.
        #expect(scroll(top: 500, row: 3) == 316)
    }

    @Test func aVisibleRowWithThePreviousCutOffScrollsDownToShowIt() {
        // Row 3, from 454 to 566, and row 4 are in view; row 2 starts at 332, above the top at 400.
        #expect(scroll(top: 400, row: 3) == 316)
    }

    @Test func whenBothNeighboursAreCutOffTheNextWins() {
        // From 400 to 650: row 3 in view, row 2 cut off above and row 4, ending at 688, below.
        // 688 + 16 - 250 is 454, row 3's top.
        #expect(scroll(top: 400, height: 250, row: 3) == 454)
    }

    @Test func whenTheRowAndThePreviousDoNotFitTheTappedRowWins() {
        // Row 3 cut off at the top of a 200 pt view: its bottom, 566, stays at the bottom.
        #expect(scroll(top: 460, height: 200, row: 3) == 366)
    }

    @Test func theSecondRowShowsTheFirstWithTheMarginAboveClampedAtTheTop() {
        // Row 0 starts at 88: 16 pt above it is 72.
        #expect(scroll(top: 150, row: 1) == 72)
        // A first row 4 pt down the content would want -12: clamped at 0.
        let target = StageScroll.target(
            visibleTop: 50, visibleHeight: 500, contentHeight: 1070, row: 126...238, previousRow: 4...116,
            nextRow: 248...360, isFirstRow: false)
        #expect(target == 0)
    }

    @Test func theFirstRowScrollsToTheTop() {
        #expect(scroll(top: 150, row: 0) == 0)
        #expect(scroll(top: 20, row: 0) == 0)
        #expect(scroll(top: 0, row: 0) == nil)
    }

    @Test func whenTheRowAndTheNextDoNotFitTheTappedRowWins() {
        #expect(scroll(top: 300, height: 200, row: 3) == 454)
    }

    @Test func aGridThatFitsNeverScrolls() {
        for index in 0..<3 {
            #expect(scroll(top: 0, height: 500, content: 454, row: index) == nil)
        }
    }

    // MARK: Beat dots

    @Test func dotsAreLargerOnAccentedBeats() {
        let layout = StageBeatDots.layout(beatsPerBar: 4, accents: [1, 3], availableWidth: 134)
        #expect(layout.diameters == [12, 8, 12, 8])
        #expect(layout.gap == 5)
        #expect(layout.width == 55)
    }

    @Test func twelveDotsUseTheSmallSizes() {
        let layout = StageBeatDots.layout(beatsPerBar: 12, accents: [1], availableWidth: 134)
        #expect(layout.diameters.count == 12)
        #expect(layout.diameters[0] == 8)
        #expect(layout.diameters.dropFirst().allSatisfy { $0 == 5 })
        #expect(layout.gap == 3)
    }

    @Test func nineDotsUseTheSmallSizes() {
        let layout = StageBeatDots.layout(beatsPerBar: 9, accents: [1, 4, 7], availableWidth: 134)
        #expect(layout.diameters == [8, 5, 5, 8, 5, 5, 8, 5, 5])
        #expect(layout.gap == 3)
    }

    @Test func noWidthOrNoBeatsGiveNoNegativeOrNaNSizes() {
        for (beats, width) in [(4, -10), (4, 0), (12, -1), (0, 134), (0, 0), (-3, 134)] as [(Int, CGFloat)] {
            let layout = StageBeatDots.layout(beatsPerBar: beats, accents: [1], availableWidth: width)
            let values = layout.diameters + [layout.gap, layout.width]
            #expect(values.allSatisfy { !$0.isNaN && $0 >= 0 }, "\(beats) beats in \(width) pt")
        }
        #expect(StageBeatDots.layout(beatsPerBar: 0, accents: [], availableWidth: 134).diameters.isEmpty)
        #expect(StageBeatDots.layout(beatsPerBar: 0, accents: [], availableWidth: 134).width == 0)
    }

    @Test func twelveAccentedDotsFitANarrowTile() {
        let layout = StageBeatDots.layout(beatsPerBar: 12, accents: Set(1...12), availableWidth: 107)
        #expect(layout.width <= 107)
        #expect(Set(layout.diameters).count == 1)
        #expect(layout.gap < 3)
    }

    @Test func dotsAreNotScaledUp() {
        let layout = StageBeatDots.layout(beatsPerBar: 2, accents: [1], availableWidth: 300)
        #expect(layout.diameters == [12, 8])
        #expect(layout.gap == 5)
    }
}
