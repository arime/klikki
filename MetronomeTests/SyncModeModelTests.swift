import Foundation
import Testing
@testable import Metronome

/// Sync mode while a track is in use: entering and leaving it, its transport buttons, and its
/// changes, which are edits of the song like those made on the metronome screen.
@MainActor
@Suite
struct SyncModeModelTests {
    private let bench: TrackTestBench
    private var engine: FakeClickEngine { bench.engine }
    private var haptics: FakeHaptics { bench.haptics }

    init() throws {
        bench = try TrackTestBench()
    }

    private func savedSong(_ model: MetronomeModel) -> Song? {
        model.loadedSongID.flatMap { bench.libraryStore.load().library.song(id: $0) }
    }

    // MARK: - Entering and leaving

    @Test func syncModeIsOffAtLaunch() throws {
        let model = try bench.makeModel()
        #expect(model.isSyncModeShown == false)
        model.enterSyncMode()
        #expect(model.isSyncModeShown)
        #expect(bench.relaunch().isSyncModeShown == false)
    }

    @Test func enteringAndLeavingLeavesPlaybackAsItIs() throws {
        let model = try bench.makeModel()
        model.togglePlayback()
        let ticks = haptics.selectionCount
        let transports = haptics.transportCount
        let successes = haptics.successCount
        model.enterSyncMode()
        #expect(model.isSyncModeShown)
        #expect(model.isPlaying)
        #expect(engine.stopCount == 0)
        model.cancelSyncMode()
        #expect(model.isSyncModeShown == false)
        #expect(model.isPlaying)
        #expect(engine.stopCount == 0)
        #expect(haptics.selectionCount == ticks)
        #expect(haptics.transportCount == transports)
        #expect(haptics.successCount == successes)
    }

    @Test func syncModeNeedsThePlayableFile() throws {
        let missing = try bench.makeModel(missing: true)
        missing.enterSyncMode()
        #expect(missing.isSyncModeShown == false)

        let model = try bench.makeModel()
        model.toggleBackingTracks()
        model.enterSyncMode()
        #expect(model.isSyncModeShown == false)
    }

    /// Closing the sheet any way but `Done`, as with a swipe down.
    @Test func cancellingSetsBackWhatSyncModeChangedAndSavesNothing() throws {
        let model = try bench.makeModel()
        model.enterSyncMode()
        let writes = bench.libraryDefaults.writes
        model.nudgeOffset(by: 1)
        model.nudgeBPM(by: 3)
        model.setCountIn(.off)
        model.setMix(0.4)
        model.cancelSyncMode()
        #expect(model.isSyncModeShown == false)
        #expect(bench.libraryDefaults.writes == writes)
        #expect(model.settings.bpm == 120)
        #expect(model.trackSettings == savedSong(model)?.track?.settings)
        #expect(model.isEdited == false)
        #expect(model.isSaveOffered == false)
    }

    @Test func cancellingKeepsTheEditsMadeBeforeSyncMode() throws {
        let model = try bench.makeModel()
        model.nudgeBPM(by: 5)
        model.selectTimeSignature(.threeFour)
        model.enterSyncMode()
        model.nudgeBPM(by: 1)
        model.nudgeOffset(by: 2)
        model.cancelSyncMode()
        #expect(model.settings.bpm == 125)
        #expect(model.settings.timeSignature == .threeFour)
        #expect(model.trackSettings?.offset == 48)
        #expect(model.isEdited)
        #expect(model.isSaveOffered)
        #expect(savedSong(model)?.settings.bpm == 120)
    }

    @Test func cancellingWhilePlayingCarriesOnWithTheValuesSetBack() throws {
        let model = try bench.makeModel()
        model.togglePlayback()
        engine.trackTime = 10
        model.enterSyncMode()
        model.nudgeOffset(by: 1)
        model.nudgeBPM(by: 1)
        model.cancelSyncMode()
        #expect(model.isPlaying)
        #expect(engine.stopCount == 0)
        #expect(engine.offsets.last == 0.48)
        #expect(engine.lastUpdate?.bpm == 120)
    }

    @Test func cancellingWithNothingChangedChangesNothing() throws {
        let model = try bench.makeModel()
        model.enterSyncMode()
        let ticks = haptics.selectionCount
        model.cancelSyncMode()
        #expect(model.isSyncModeShown == false)
        #expect(model.isEdited == false)
        #expect(haptics.selectionCount == ticks)
    }

    @Test func doneSavesWhatSyncModeChanged() throws {
        let model = try bench.makeModel()
        model.togglePlayback()
        model.enterSyncMode()
        model.nudgeBPM(by: 2)
        model.nudgeOffset(by: 1)
        let successes = haptics.successCount
        model.finishSyncMode()
        #expect(model.isSyncModeShown == false)
        #expect(model.isPlaying)
        #expect(engine.stopCount == 0)
        #expect(savedSong(model)?.settings.bpm == 122)
        #expect(savedSong(model)?.track?.offset == 49)
        #expect(model.isEdited == false)
        #expect(model.isSaveOffered == false)
        #expect(haptics.successCount == successes + 1)
    }

    @Test func doneLeavesATimeSignatureSetBeforeSyncModeUnsaved() throws {
        let model = try bench.makeModel()
        model.selectTimeSignature(.threeFour)
        model.enterSyncMode()
        let writes = bench.libraryDefaults.writes
        model.nudgeOffset(by: 1)
        #expect(model.hasSyncModeChangesToSave)
        model.finishSyncMode()
        #expect(bench.libraryDefaults.writes == writes + 1)
        #expect(savedSong(model)?.track?.offset == 49)
        #expect(savedSong(model)?.settings.timeSignature == .fourFour)
        #expect(model.settings.timeSignature == .threeFour)
        #expect(model.isEdited)
        #expect(model.isSaveOffered)
    }

    @Test func doneLeavesATempoSetBeforeSyncModeUnsavedWhenSyncModeLeftItAlone() throws {
        let model = try bench.makeModel()
        model.nudgeBPM(by: 5)
        model.enterSyncMode()
        model.nudgeOffset(by: 1)
        model.finishSyncMode()
        #expect(savedSong(model)?.settings.bpm == 120)
        #expect(savedSong(model)?.track?.offset == 49)
        #expect(model.settings.bpm == 125)
        #expect(model.isEdited)
        #expect(model.isSaveOffered)
    }

    @Test func doneSavesATempoSetBeforeSyncModeWhenSyncModeChangedIt() throws {
        let model = try bench.makeModel()
        model.nudgeBPM(by: 5)
        model.enterSyncMode()
        model.nudgeBPM(by: 1)
        model.finishSyncMode()
        #expect(savedSong(model)?.settings.bpm == 126)
        #expect(model.isEdited == false)
        #expect(model.isSaveOffered == false)
    }

    @Test(arguments: ["tempo", "offset", "count-in", "mix"])
    func doneSavesEachValueSyncModeChangedAndNoOther(value: String) throws {
        let model = try bench.makeModel()
        model.enterSyncMode()
        switch value {
        case "tempo": model.nudgeBPM(by: 2)
        case "offset": model.nudgeOffset(by: 2)
        case "count-in": model.setCountIn(.oneBar)
        default: model.setMix(-0.5)
        }
        let successes = haptics.successCount
        model.finishSyncMode()
        let saved = try #require(savedSong(model))
        #expect(saved.settings.bpm == (value == "tempo" ? 122 : 120))
        #expect(saved.track?.offset == (value == "offset" ? 50 : 48))
        #expect(saved.track?.countIn == (value == "count-in" ? .oneBar : .twoBars))
        #expect(saved.track?.mix == (value == "mix" ? -0.5 : 0))
        #expect(model.isEdited == false)
        #expect(model.isSaveOffered == false)
        #expect(haptics.successCount == successes + 1)
    }

    @Test func doneWithAValueChangedAndChangedBackWritesNothing() throws {
        let model = try bench.makeModel()
        model.nudgeOffset(by: 3)
        model.enterSyncMode()
        let writes = bench.libraryDefaults.writes
        model.nudgeBPM(by: 4)
        model.nudgeBPM(by: -4)
        model.nudgeOffset(by: 1)
        model.nudgeOffset(by: -1)
        #expect(model.hasSyncModeChangesToSave == false)
        model.finishSyncMode()
        #expect(bench.libraryDefaults.writes == writes)
        #expect(savedSong(model)?.track?.offset == 48)
        #expect(model.trackSettings?.offset == 51)
        #expect(model.isEdited)
    }

    @Test func doneWithNothingChangedOnlyCloses() throws {
        let model = try bench.makeModel()
        model.selectTimeSignature(.threeFour)
        model.enterSyncMode()
        #expect(model.hasSyncModeChangesToSave == false)
        let writes = bench.libraryDefaults.writes
        let successes = haptics.successCount
        model.finishSyncMode()
        #expect(model.isSyncModeShown == false)
        #expect(bench.libraryDefaults.writes == writes)
        #expect(haptics.successCount == successes)
        #expect(model.isSaveOffered)
    }

    @Test func doneLeavesTheLastPlayedTimeAlone() throws {
        let model = try bench.makeModel()
        let id = try #require(model.loadedSongID)
        let played = model.lastPlayed[id]
        model.enterSyncMode()
        model.nudgeOffset(by: 1)
        model.finishSyncMode()
        #expect(model.lastPlayed[id] == played)
    }

    @Test func outsideSyncModeThereIsNothingToSaveForIt() throws {
        let model = try bench.makeModel()
        model.nudgeBPM(by: 1)
        #expect(model.hasSyncModeChangesToSave == false)
    }

    @Test func doneOutsideSyncModeDoesNothing() throws {
        let model = try bench.makeModel()
        model.nudgeBPM(by: 1)
        model.finishSyncMode()
        #expect(model.isEdited)
    }

    @Test func leavingTheForegroundKeepsSyncModeAndTheEdit() throws {
        let model = try bench.makeModel()
        model.enterSyncMode()
        model.togglePlayback()
        model.nudgeOffset(by: 1)
        model.appDidLeaveForeground()
        #expect(model.isPlaying == false)
        #expect(model.isSyncModeShown)
        #expect(savedSong(model)?.track?.offset == 48)
        #expect(model.trackSettings?.offset == 49)
    }

    @Test func theSwitchCannotBeTurnedInSyncMode() throws {
        let model = try bench.makeModel()
        model.enterSyncMode()
        let ticks = haptics.selectionCount
        model.toggleBackingTracks()
        #expect(model.backingTracksOn)
        #expect(model.isSyncModeShown)
        #expect(haptics.selectionCount == ticks)
    }

    // MARK: - Typing the offset

    @Test func theOffsetRangeRunsFromZeroToTheFilesEnd() throws {
        let model = try bench.makeModel(length: 222.456)
        #expect(model.offsetRange == 0...22245)
    }

    @Test func aTypedOffsetIsAnEditWithATick() throws {
        let model = try bench.makeModel()
        model.togglePlayback()
        model.enterSyncMode()
        let ticks = haptics.selectionCount
        model.setOffset(75)
        #expect(model.trackSettings?.offset == 75)
        #expect(engine.offsets.last == 0.75)
        #expect(model.isSaveOffered)
        #expect(haptics.selectionCount == ticks + 1)
        #expect(savedSong(model)?.track?.offset == 48)
    }

    @Test func aTypedOffsetIsKeptInTheRange() throws {
        let model = try bench.makeModel(length: 222)
        model.setOffset(99_999)
        #expect(model.trackSettings?.offset == 22200)
        model.setOffset(-5)
        #expect(model.trackSettings?.offset == 0)
    }

    @Test func theSameOffsetTypedPlaysNoTick() throws {
        let model = try bench.makeModel()
        let ticks = haptics.selectionCount
        model.setOffset(48)
        #expect(haptics.selectionCount == ticks)
        #expect(model.isEdited == false)
    }

    // MARK: - Transport

    @Test func playInSyncModeCountsInAtZero() throws {
        let model = try bench.makeModel()
        model.enterSyncMode()
        model.togglePlayback()
        let started = try #require(engine.startedTracks.last)
        #expect(started.startTime == 0.48 - 4.0)
        #expect(started.firstClickIndex == -8)
    }

    @Test func toTheBeginningWhileStoppedGoesToZero() throws {
        let model = try bench.makeModel()
        model.enterSyncMode()
        model.seekTrack(to: 70)
        #expect(model.trackPosition == 70)
        let ticks = haptics.selectionCount
        model.goToTrackStart()
        #expect(model.trackPosition == 0)
        #expect(haptics.selectionCount == ticks)
    }

    @Test func toTheBeginningWhilePlayingCarriesOnWithoutCountIn() throws {
        let model = try bench.makeModel()
        model.enterSyncMode()
        model.togglePlayback()
        engine.trackTime = 30
        model.goToTrackStart()
        #expect(engine.seeks.last == 0)
        #expect(model.isPlaying)
        #expect(engine.startCount == 1)
    }

    @Test func toTheBeginningDuringTheCountInChangesNothing() throws {
        let model = try bench.makeModel()
        model.enterSyncMode()
        model.togglePlayback()
        engine.trackTime = -2
        model.goToTrackStart()
        #expect(engine.seeks.isEmpty)
        #expect(model.isPlaying)
    }

    @Test func toTheEndStopsAndGoesToZero() throws {
        let model = try bench.makeModel()
        model.enterSyncMode()
        model.togglePlayback()
        engine.trackTime = 30
        let transports = haptics.transportCount
        model.goToTrackEnd()
        #expect(model.isPlaying == false)
        #expect(engine.stopCount == 1)
        #expect(model.trackPosition == 0)
        #expect(model.loadedTrack != nil)
        #expect(haptics.transportCount == transports)
        model.togglePlayback()
        #expect(engine.startedTracks.last?.startTime == 0.48 - 4.0)

        model.togglePlayback()
        model.seekTrack(to: 70)
        model.goToTrackEnd()
        #expect(model.trackPosition == 0)
    }

    // MARK: - Time signature and accents

    @Test func aTimeSignatureInSyncModeIsAnEdit() throws {
        let model = try bench.makeModel()
        model.enterSyncMode()
        model.selectTimeSignature(.threeFour)
        #expect(model.loadedSong?.settings.timeSignature == .fourFour)
        #expect(model.settings.timeSignature == .threeFour)
        #expect(model.settings.accents == [1])
        #expect(model.isEdited)
        #expect(model.isSaveOffered)
        model.saveChanges()
        #expect(savedSong(model)?.settings.timeSignature == .threeFour)
    }

    @Test func anAccentInSyncModeIsAnEdit() throws {
        let model = try bench.makeModel()
        model.enterSyncMode()
        model.toggleAccent(beat: 3)
        #expect(model.loadedSong?.settings.accents == [1])
        #expect(model.isSaveOffered)
    }

    @Test func outsideSyncModeTheMeterIsNotSaved() throws {
        let model = try bench.makeModel()
        model.selectTimeSignature(.threeFour)
        #expect(model.loadedSong?.settings.timeSignature == .fourFour)
        #expect(model.isEdited)
    }

    @Test func syncModeWritesNothingUntilDone() throws {
        let model = try bench.makeModel()
        model.enterSyncMode()
        let writes = bench.libraryDefaults.writes
        model.toggleAccent(beat: 2)
        model.toggleAccent(beat: 3)
        model.nudgeOffset(by: 1)
        model.setCountIn(.off)
        model.setMix(0.4)
        model.nudgeBPM(by: 1)
        model.nudgeOffset(by: 1)
        #expect(bench.libraryDefaults.writes == writes)
        model.finishSyncMode()
        #expect(bench.libraryDefaults.writes == writes + 1)
        let saved = savedSong(model)
        // Accents are not Sync mode's to save: they stay an unsaved edit.
        #expect(saved?.settings.accents == [1])
        #expect(model.isEdited)
        #expect(saved?.settings.bpm == 121)
        #expect(saved?.track?.offset == 50)
        #expect(saved?.track?.countIn == .off)
        #expect(saved?.track?.mix == 0.4)
    }
}
