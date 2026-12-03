import Foundation
import Testing
@testable import Metronome

private struct StartFailed: Error {}

@MainActor
struct StageModeModelTests {
    private let engine = FakeClickEngine()
    private let haptics = FakeHaptics()
    private let store = SettingsStore(defaults: UserDefaults(suiteName: UUID().uuidString)!)
    private let libraryStore = LibraryStore(defaults: UserDefaults(suiteName: UUID().uuidString)!)

    private func makeModel() -> MetronomeModel {
        MetronomeModel(
            engine: engine, store: store, haptics: haptics, libraryStore: libraryStore, trackFiles: .temporary()
        )
    }

    /// A model with songs A 96, B 120 and C 168 in a setlist, in that order. B is in 3/4 so that
    /// creating it does not name the metronome's own settings and load it.
    private func modelWithSetlist() -> (model: MetronomeModel, a: UUID, b: UUID, c: UUID, setlist: UUID) {
        let model = makeModel()
        let songs = [(96, TimeSignature.fourFour), (120, .threeFour), (168, .sevenEight)].enumerated().map {
            model.createSong(
                name: ["A", "B", "C"][$0.offset],
                settings: MetronomeSettings(bpm: $0.element.0, timeSignature: $0.element.1, accents: [1]),
                addingTo: nil)!
        }
        let setlist = model.makeSetlist()
        songs.forEach { model.setSong($0.id, inSetlist: setlist, included: true) }
        return (model, songs[0].id, songs[1].id, songs[2].id, setlist)
    }

    // MARK: - Entering

    @Test func enteringFromTheLoadedSetlistMarksTheLoadedSong() {
        let (model, _, b, _, setlist) = modelWithSetlist()
        model.loadSong(b, from: setlist)
        model.enterStageMode(setlistID: setlist)
        #expect(model.stageMode == StageMode(setlistID: setlist))
        #expect(model.stageTiles.map(\.mark) == [.none, .active, .none])
    }

    /// A song D, in no setlist, created next to the setlist of `modelWithSetlist`.
    private func songOutsideTheSetlist(in model: MetronomeModel) -> UUID {
        model.createSong(
            name: "D", settings: MetronomeSettings(bpm: 77, timeSignature: .twoFour, accents: [1]), addingTo: nil)!.id
    }

    /// Entering made the setlist the active one with `song` loaded from it, stopped, and `Done`
    /// keeps it so.
    private func expectActive(
        _ model: MetronomeModel, song: UUID, setlist: UUID, marks: [StageTile.Mark]
    ) {
        #expect(model.loadedSongID == song)
        #expect(model.loadedFromSetlistID == setlist)
        #expect(model.stageTiles.map(\.mark) == marks)
        #expect(model.isPlaying == false)
        #expect(engine.startCount == 0)
        model.leaveStageMode()
        #expect(model.stageMode == nil)
        #expect(model.loadedSongID == song)
        #expect(model.loadedFromSetlistID == setlist)
    }

    @Test func enteringWithNothingLoadedLoadsTheFirstSongFromTheSetlist() {
        let (model, a, _, _, setlist) = modelWithSetlist()
        model.unloadSong()
        model.enterStageMode(setlistID: setlist)
        #expect(model.settings.bpm == 96)
        expectActive(model, song: a, setlist: setlist, marks: [.active, .none, .none])
    }

    @Test func enteringWithASongOnItsOwnLoadsTheFirstSongAsItsRowWould() {
        let (model, a, _, _, setlist) = modelWithSetlist()
        let d = songOutsideTheSetlist(in: model)
        model.loadSong(d, from: nil)
        model.setBPM(130)
        model.enterStageMode(setlistID: setlist)
        // As a tap on the first song's row: another song's unsaved edits are dropped.
        #expect(model.settings.bpm == 96)
        #expect(model.isEdited == false)
        expectActive(model, song: a, setlist: setlist, marks: [.active, .none, .none])
    }

    @Test func enteringWithASongFromAnotherSetlistLoadsTheFirstSong() {
        let (model, a, _, _, setlist) = modelWithSetlist()
        let d = songOutsideTheSetlist(in: model)
        let other = model.makeSetlist()
        model.setSong(d, inSetlist: other, included: true)
        model.loadSong(d, from: other)
        model.enterStageMode(setlistID: setlist)
        expectActive(model, song: a, setlist: setlist, marks: [.active, .none, .none])
    }

    @Test func enteringWithASongOfTheSetlistLoadedOnItsOwnKeepsItWithItsEdits() {
        let (model, _, b, _, setlist) = modelWithSetlist()
        model.loadSong(b, from: nil)
        model.setBPM(130)
        model.enterStageMode(setlistID: setlist)
        #expect(model.settings.bpm == 130)
        #expect(model.isEdited)
        expectActive(model, song: b, setlist: setlist, marks: [.none, .active, .none])
    }

    @Test func enteringWithASongOfTheSetlistLoadedFromAnotherKeepsItWithItsEdits() {
        let (model, _, b, _, setlist) = modelWithSetlist()
        let other = model.makeSetlist()
        model.setSong(b, inSetlist: other, included: true)
        model.loadSong(b, from: other)
        model.setBPM(130)
        model.enterStageMode(setlistID: setlist)
        #expect(model.settings.bpm == 130)
        #expect(model.isEdited)
        expectActive(model, song: b, setlist: setlist, marks: [.none, .active, .none])
    }

    @Test func enteringFromTheLoadedSetlistKeepsItsSong() {
        let (model, _, b, _, setlist) = modelWithSetlist()
        model.loadSong(b, from: setlist)
        model.enterStageMode(setlistID: setlist)
        expectActive(model, song: b, setlist: setlist, marks: [.none, .active, .none])
    }

    @Test func enteringChangesNothingOnTheMetronome() {
        let (model, _, b, _, setlist) = modelWithSetlist()
        model.loadSong(b, from: setlist)
        model.setBPM(130)
        model.enterStageMode(setlistID: setlist)
        #expect(model.stageMode != nil)
        #expect(model.settings.bpm == 130)
        #expect(model.isEdited)
        #expect(model.loadedSongID == b)
        #expect(engine.startCount == 0)
    }

    @Test func stageModeCannotBeEnteredWhilePlayingOrEmpty() {
        let (model, _, _, _, setlist) = modelWithSetlist()
        model.togglePlayback()
        #expect(model.canEnterStageMode(setlistID: setlist) == false)
        model.enterStageMode(setlistID: setlist)
        #expect(model.stageMode == nil)
        model.togglePlayback()

        let empty = model.makeSetlist()
        #expect(model.canEnterStageMode(setlistID: empty) == false)
        model.enterStageMode(setlistID: empty)
        #expect(model.stageMode == nil)
        #expect(model.canEnterStageMode(setlistID: UUID()) == false)
    }

    // MARK: - Tiles

    @Test func aTapLoadsFromTheSetlistAndStarts() {
        let (model, _, _, c, setlist) = modelWithSetlist()
        model.enterStageMode(setlistID: setlist)
        let selections = haptics.selectionCount
        model.tapStageTile(c)
        #expect(model.loadedSongID == c)
        #expect(model.loadedFromSetlistID == setlist)
        #expect(model.isPlaying)
        #expect(engine.startCount == 1)
        #expect(model.stagePlayingSongID == c)
        #expect(haptics.transportCount == 1)
        #expect(haptics.selectionCount == selections)
        #expect(model.stageTiles.map(\.mark) == [.none, .none, .playing])
    }

    @Test func aTapDropsAnotherSongsUnsavedEdits() {
        let (model, a, b, _, setlist) = modelWithSetlist()
        model.loadSong(a, from: setlist)
        model.setBPM(99)
        model.enterStageMode(setlistID: setlist)
        model.tapStageTile(b)
        #expect(model.loadedSongID == b)
        #expect(model.settings.bpm == 120)
    }

    @Test func theLoadedSongsOwnTileKeepsItsEdits() {
        let (model, a, _, _, setlist) = modelWithSetlist()
        model.loadSong(a, from: setlist)
        model.setBPM(99)
        model.enterStageMode(setlistID: setlist)
        model.tapStageTile(a)
        #expect(model.settings.bpm == 99)
        #expect(model.isPlaying)
        #expect(engine.startedSettings.last?.bpm == 99)
    }

    @Test func tappingThePlayingTileStopsAndKeepsItMarked() {
        let (model, _, b, _, setlist) = modelWithSetlist()
        model.enterStageMode(setlistID: setlist)
        model.tapStageTile(b)
        model.tapStageTile(b)
        #expect(model.isPlaying == false)
        #expect(engine.stopCount == 1)
        #expect(haptics.transportCount == 2)
        #expect(model.stageTiles.map(\.mark) == [.none, .active, .none])
    }

    @Test func stoppingTheLastSongKeepsItMarked() {
        let (model, _, _, c, setlist) = modelWithSetlist()
        model.enterStageMode(setlistID: setlist)
        model.tapStageTile(c)
        model.tapStageTile(c)
        #expect(model.isPlaying == false)
        #expect(model.stageMode != nil)
        #expect(model.stageTiles.map(\.mark) == [.none, .none, .active])
    }

    @Test func otherTilesDoNothingWhileOnePlays() {
        let (model, a, _, c, setlist) = modelWithSetlist()
        model.enterStageMode(setlistID: setlist)
        model.tapStageTile(a)
        model.tapStageTile(c)
        #expect(model.loadedSongID == a)
        #expect(model.isPlaying)
        #expect(engine.startCount == 1)
        #expect(haptics.transportCount == 1)
    }

    @Test func doneDoesNothingWhileATilePlays() {
        let (model, a, _, _, setlist) = modelWithSetlist()
        model.enterStageMode(setlistID: setlist)
        model.tapStageTile(a)
        #expect(model.canLeaveStageMode == false)
        model.leaveStageMode()
        #expect(model.stageMode != nil)
        model.tapStageTile(a)
        #expect(model.canLeaveStageMode)
        model.leaveStageMode()
        #expect(model.stageMode == nil)
        #expect(model.loadedSongID == a)
        #expect(model.stageTiles.isEmpty)
    }

    // MARK: - Stopping by itself

    @Test func anInterruptionKeepsThePlayedSongMarked() {
        let (model, a, _, _, setlist) = modelWithSetlist()
        model.enterStageMode(setlistID: setlist)
        model.tapStageTile(a)
        engine.onStopped?()
        #expect(model.isPlaying == false)
        #expect(model.stageMode != nil)
        #expect(model.stageTiles.map(\.mark) == [.active, .none, .none])
    }

    @Test func leavingTheForegroundKeepsThePlayedSongMarked() {
        let (model, a, _, _, setlist) = modelWithSetlist()
        model.enterStageMode(setlistID: setlist)
        model.tapStageTile(a)
        model.appDidLeaveForeground()
        #expect(model.isPlaying == false)
        #expect(model.stageTiles.map(\.mark) == [.active, .none, .none])
    }

    @Test func aFailedStartMarksTheTappedTile() {
        let (model, _, b, _, setlist) = modelWithSetlist()
        model.enterStageMode(setlistID: setlist)
        engine.startError = StartFailed()
        model.tapStageTile(b)
        #expect(model.isPlaying == false)
        #expect(model.stageTiles.map(\.mark) == [.none, .active, .none])
    }

    @Test func theScreenStaysAwakeWhileStageModeIsShown() {
        let (model, _, _, _, setlist) = modelWithSetlist()
        #expect(model.keepScreenAwake == false)
        #expect(model.screenStaysAwake == false)
        model.enterStageMode(setlistID: setlist)
        #expect(model.screenStaysAwake)
        model.leaveStageMode()
        #expect(model.screenStaysAwake == false)
    }

    // MARK: - Backing tracks

    /// The bench's song with a track, first in a setlist, and a song without one after it.
    private func trackModelInStageMode(
        _ bench: TrackTestBench, missing: Bool = false
    ) throws -> (model: MetronomeModel, song: UUID) {
        let model = try bench.makeModel(missing: missing)
        let song = try #require(model.loadedSongID)
        let setlist = model.makeSetlist()
        model.setSong(song, inSetlist: setlist, included: true)
        _ = try #require(
            model.createSong(name: "Following", settings: MetronomeSettings(bpm: 90, timeSignature: .fourFour, accents: [1]), addingTo: setlist))
        model.enterStageMode(setlistID: setlist)
        return (model, song)
    }

    @Test func aTileWithATrackCountsIn() throws {
        let bench = try TrackTestBench()
        let (model, song) = try trackModelInStageMode(bench)
        model.tapStageTile(song)
        let started = try #require(bench.engine.startedTracks.last)
        #expect(started.startTime < 0)
        #expect(model.isPlayingTrack)
        #expect(model.stagePlayingSongID == song)
    }

    @Test func theSameTileAgainStartsFromTheTop() throws {
        let bench = try TrackTestBench()
        let (model, song) = try trackModelInStageMode(bench)
        model.tapStageTile(song)
        bench.engine.trackTime = 80
        model.tapStageTile(song)
        #expect(model.isPlaying == false)
        #expect(model.trackPosition == 80)
        model.tapStageTile(song)
        #expect(bench.engine.startedTracks.count == 2)
        let started = try #require(bench.engine.startedTracks.last)
        #expect(started.startTime < 0)
    }

    @Test func theLoadedSongsTilePlaysItsUnsavedOffsetAndCountInFromTheTop() throws {
        let bench = try TrackTestBench()
        let (model, song) = try trackModelInStageMode(bench)
        #expect(model.loadedSongID == song)
        model.nudgeOffset(by: 2)
        model.setCountIn(.oneBar)
        model.seekTrack(to: 30)
        model.tapStageTile(song)
        let started = try #require(bench.engine.startedTracks.last)
        #expect(started.offset == 0.5)
        #expect(started.startTime == 0.5 - 2.0)
        #expect(started.firstClickIndex == -4)
        #expect(model.trackSettings?.offset == 50)
        #expect(model.isEdited)
    }

    @Test func theEndOfTheTrackKeepsItsSongMarked() throws {
        let bench = try TrackTestBench()
        let (model, song) = try trackModelInStageMode(bench)
        model.tapStageTile(song)
        bench.engine.onTrackEnded?()
        #expect(model.isPlaying == false)
        #expect(model.stageTiles.map(\.mark) == [.active, .none])
    }

    @Test func theTrackMarksFollowTheBackingTracksSwitch() throws {
        let bench = try TrackTestBench()
        let (model, _) = try trackModelInStageMode(bench)
        #expect(model.backingTracksOn)
        #expect(model.stageTiles.map(\.showsTrackMark) == [true, false])
        model.toggleBackingTracks()
        #expect(model.stageTiles.map(\.showsTrackMark) == [false, false])
    }

    // MARK: - The count-in on the playing tile

    private func sound(_ engine: FakeClickEngine, _ beat: Int, left: Int) {
        engine.onBeat?(ScheduledBeat(beat: beat, isAccented: beat == 1, sampleTime: 0, countInBeatsLeft: left))
    }

    @Test func thePlayingTileCountsInWithTheDocksNumber() throws {
        let bench = try TrackTestBench()
        let (model, song) = try trackModelInStageMode(bench)
        model.tapStageTile(song)
        #expect(model.stageTrackTime == StageTrackTime(time: 0, length: 222, countdown: 4))
        #expect(model.stageTrackTime?.label == "4 / 3:42")
        sound(bench.engine, 1, left: 8)
        sound(bench.engine, 3, left: 6)
        #expect(model.stageTrackTime?.elapsed == model.countInNumber.map(CountInCountdown.label))
        #expect(model.stageTrackTime?.elapsed == "3")
        // The file starts under the last count-in beats; the countdown stays.
        sound(bench.engine, 4, left: 1)
        bench.engine.trackTime = 0.2
        #expect(model.stageTrackTime?.elapsed == "1")
        #expect(model.stageTrackTime?.isCountdown == true)
        // Beat 1 at the offset: the time again.
        sound(bench.engine, 1, left: 0)
        bench.engine.trackTime = 0.5
        #expect(model.stageTrackTime == StageTrackTime(time: 0.5, length: 222, countdown: nil))
        #expect(model.stageTrackTime?.label == "0:00 / 3:42")
    }

    @Test func withCountInOffThePlayingTileShowsTheTime() throws {
        let bench = try TrackTestBench()
        let model = try bench.makeModel(countIn: .off)
        let song = try #require(model.loadedSongID)
        let setlist = model.makeSetlist()
        model.setSong(song, inSetlist: setlist, included: true)
        model.enterStageMode(setlistID: setlist)
        model.tapStageTile(song)
        #expect(model.countInNumber == nil)
        #expect(model.stageTrackTime?.isCountdown == false)
        #expect(model.stageTrackTime?.elapsed == "0:00")
    }

    @Test func awayFromTheStartThePlayingTileShowsTheTime() throws {
        let bench = try TrackTestBench()
        let (model, song) = try trackModelInStageMode(bench)
        // A tile always starts from the top; the rule is the dock's, tried with a start at 0:30.
        model.seekTrack(to: 30)
        model.togglePlayback()
        #expect(model.stagePlayingSongID == song)
        #expect(model.countInNumber == nil)
        bench.engine.trackTime = 30
        #expect(model.stageTrackTime == StageTrackTime(time: 30, length: 222, countdown: nil))
        #expect(model.stageTrackTime?.label == "0:30 / 3:42")
    }

    @Test func withoutAPlayableTrackThereIsNoTrackTime() throws {
        let bench = try TrackTestBench()
        let (missing, song) = try trackModelInStageMode(bench, missing: true)
        missing.tapStageTile(song)
        #expect(missing.stageTrackTime == nil)

        let other = try TrackTestBench()
        let (off, offSong) = try trackModelInStageMode(other)
        off.setBackingTracksOn(false)
        off.tapStageTile(offSong)
        #expect(off.countInNumber == nil)
        #expect(off.stageTrackTime == nil)
    }

    // MARK: - The mode switch

    @Test func theModeSwitchWorksWhileStoppedAndIsDimmedWhileATilePlays() throws {
        let bench = try TrackTestBench()
        let (model, song) = try trackModelInStageMode(bench)
        #expect(model.modeSegments == DockModeSegment.segments(backingTracksOn: true, isPlaying: false))
        #expect(model.modeSegments.map(\.isSelected) == [false, true])
        model.tapStageTile(song)
        #expect(model.stagePlayingSongID == song)
        #expect(model.modeSegments.map(\.isDimmed) == [true, true])
        model.tapStageTile(song)
        #expect(model.modeSegments.map(\.isDimmed) == [false, false])
    }

    @Test func theModeSwitchIsDimmedWhileASongWithoutATilePlays() {
        let (model, a, _, _, setlist) = modelWithSetlist()
        model.enterStageMode(setlistID: setlist)
        model.tapStageTile(a)
        // As a change from another device would: the playing song leaves the setlist.
        model.setSong(a, inSetlist: setlist, included: false)
        #expect(model.isPlaying)
        #expect(model.stagePlayingSongID == nil)
        #expect(model.modeSegments.map(\.isDimmed) == [true, true])
        let ticks = haptics.selectionCount
        model.setBackingTracksOn(!model.backingTracksOn)
        #expect(haptics.selectionCount == ticks)
    }

    @Test func aChangeInStageModeIsTheDocksChange() throws {
        let bench = try TrackTestBench()
        let (model, song) = try trackModelInStageMode(bench)
        let setlist = try #require(model.stageMode?.setlistID)
        model.seekTrack(to: 70)
        let ticks = bench.haptics.selectionCount
        model.setBackingTracksOn(false)
        #expect(model.backingTracksOn == false)
        #expect(bench.settingsStore.loadBackingTracksOn() == false)
        #expect(bench.haptics.selectionCount == ticks + 1)
        #expect(model.modeSegments.map(\.isSelected) == [true, false])
        // Nothing else changes: the loaded song, its setlist, the track's position, the active tile.
        #expect(model.loadedSongID == song)
        #expect(model.loadedFromSetlistID == setlist)
        #expect(model.trackPosition == 70)
        #expect(model.stageTiles.map(\.mark) == [.active, .none])
        #expect(model.stageTiles.map(\.showsTrackMark) == [false, false])
        #expect(model.isPlaying == false)
        #expect(bench.engine.startCount == 0)

        // The selected segment does nothing.
        model.setBackingTracksOn(false)
        #expect(bench.haptics.selectionCount == ticks + 1)

        model.leaveStageMode()
        #expect(model.playerContent == .metronome)
        #expect(bench.relaunch().backingTracksOn == false)
    }

    @Test func turningTheSwitchOnInStageModeShowsTheTrackMarksAgain() throws {
        let bench = try TrackTestBench()
        let (model, _) = try trackModelInStageMode(bench)
        model.setBackingTracksOn(false)
        model.setBackingTracksOn(true)
        #expect(model.stageTiles.map(\.showsTrackMark) == [true, false])
        #expect(model.stageTiles.map(\.mark) == [.active, .none])
        model.leaveStageMode()
        #expect(model.playerContent == .track)
    }

    @Test func theSwitchDoesNothingWhileATilePlays() throws {
        let bench = try TrackTestBench()
        let (model, song) = try trackModelInStageMode(bench)
        model.tapStageTile(song)
        let ticks = bench.haptics.selectionCount
        model.setBackingTracksOn(false)
        #expect(model.backingTracksOn)
        #expect(bench.haptics.selectionCount == ticks)
        #expect(model.stageTiles.map(\.showsTrackMark) == [true, false])
    }

    @Test func aTrackWhoseFileIsMissingStillShowsTheMark() throws {
        let bench = try TrackTestBench()
        let (model, _) = try trackModelInStageMode(bench, missing: true)
        #expect(model.stageTiles.map(\.showsTrackMark) == [true, false])
    }

    @Test func aMissingFilePlaysTheClickAlone() throws {
        let bench = try TrackTestBench()
        let (model, song) = try trackModelInStageMode(bench, missing: true)
        model.tapStageTile(song)
        #expect(model.isPlaying)
        #expect(bench.engine.startedTracks.isEmpty)
        #expect(model.stagePlayingSongID == song)
    }
}
