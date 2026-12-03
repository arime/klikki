import Foundation
import Testing
@testable import Metronome

/// The loose track: a backing track chosen on the dock with nothing loaded, belonging to no song
/// (4, 6.12). Kept on this device with the plain settings, never synced, and gone once a song is
/// loaded.
@MainActor
@Suite
struct LooseTrackModelTests {
    private let bench: TrackTestBench
    private var engine: FakeClickEngine { bench.engine }
    private var haptics: FakeHaptics { bench.haptics }
    private var trackFiles: TrackFileStore { bench.trackFiles }
    private let plainSettings = MetronomeSettings(bpm: 100, timeSignature: .fourFour, accents: [1])

    init() throws {
        bench = try TrackTestBench()
    }

    /// Nothing loaded, Backing tracks on, the plain settings at 100 BPM in 4/4, and a library with
    /// "Song", which has a playable track, and "Plain", which has none.
    private struct Setup {
        let model: MetronomeModel
        let song: Song
        let plain: Song
    }

    private func makeModel() throws -> Setup {
        let moment = Date()
        var library = Library()
        let added = [
            library.addSong(name: "Song", settings: MetronomeSettings(), track: try bench.makeTrack(), now: moment),
            library.addSong(
                name: "Plain", settings: MetronomeSettings(bpm: 90, timeSignature: .fourFour, accents: [1]), now: moment
            ),
        ]
        let song = try #require(added[0])
        let plain = try #require(added[1])
        bench.libraryStore.save(LibraryState(library: library))
        bench.settingsStore.save(plainSettings)
        bench.settingsStore.saveBackingTracksOn(true)
        return Setup(model: bench.relaunch(), song: song, plain: plain)
    }

    private func picked(_ name: String = "Take.wav", offset: Int = 31) throws -> PickedTrack {
        PickedTrack(url: try bench.sourceFile(named: name), fileName: name, offset: offset)
    }

    private func unstorable() -> PickedTrack {
        PickedTrack(url: bench.root.appending(path: "Gone/Take.wav"), fileName: "Take.wav", offset: 48)
    }

    /// Chooses `Take.wav`, at 0.31 s, as the loose track and returns it.
    @discardableResult
    private func chooseLooseTrack(on model: MetronomeModel) throws -> BackingTrack {
        #expect(model.trackCard.pill == .chooseFile(.looseTrack))
        #expect(model.chooseFile(try picked(), for: .looseTrack))
        return try #require(model.looseTrack)
    }

    // MARK: - Choosing a file

    @Test func nothingLoadedOffersChooseFile() throws {
        let model = try makeModel().model
        #expect(model.looseTrack == nil)
        #expect(model.trackCard == .nothingLoaded)
        #expect(model.trackCard.text == "No track selected")
        #expect(model.trackCard.pill == .chooseFile(.looseTrack))
        #expect(model.trackCard.hasFile == false)
        #expect(model.isTrackInUse == false)
    }

    @Test func choosingAFileWithNothingLoadedMakesTheLooseTrack() throws {
        let setup = try makeModel()
        let model = setup.model
        let library = model.library
        let pick = try picked()
        #expect(model.chooseFile(pick, for: .looseTrack))
        let track = try #require(model.looseTrack)
        #expect(track.fileName == "Take.wav")
        #expect(track.offset == 31)
        #expect(track.countIn == .twoBars)
        #expect(track.mix == 0)
        #expect(trackFiles.hasFile(track.fileID))
        #expect(model.loadedSongID == nil)
        #expect(model.loadedTrack == track)
        #expect(model.library == library)
        #expect(model.isTrackInUse)
        #expect(model.isTrackPlayable)
        #expect(model.trackCard == .playable(fileName: "Take.wav"))
        #expect(model.trackCard.pill == .sync)
        #expect(model.trackCard.hasFile)
        #expect(model.trackCard.accessibilityLabel == "Backing track, Take.wav")
        #expect(model.trackSettings == track.settings)
        #expect(model.settings == plainSettings)
        #expect(model.isEdited == false)
        #expect(model.isSaveOffered == false)
        #expect(model.trackPosition == 0)
        #expect(model.position == nil)
        #expect(FileManager.default.fileExists(atPath: pick.url.path()))
    }

    @Test func theLooseTrackPlaysAtThePlainSettingsWithItsCountIn() throws {
        let model = try makeModel().model
        try chooseLooseTrack(on: model)
        model.togglePlayback()
        #expect(model.isPlaying)
        let started = try #require(engine.startedTracks.first)
        #expect(started.offset == 0.31)
        #expect(started.startTime < 0)
        #expect(engine.startedSettings.last == plainSettings)
    }

    @Test func choosingALooseTrackWhilePlayingStops() throws {
        let model = try makeModel().model
        model.togglePlayback()
        #expect(model.isPlaying)
        try chooseLooseTrack(on: model)
        #expect(model.isPlaying == false)
        #expect(engine.stopCount == 1)
        #expect(model.trackPosition == 0)
        model.togglePlayback()
        #expect(engine.startedTracks.count == 1)
    }

    @Test func aLooseTrackThatCannotBeStoredChangesNothing() throws {
        let model = try makeModel().model
        model.togglePlayback()
        #expect(model.chooseFile(unstorable(), for: .looseTrack) == false)
        #expect(model.looseTrack == nil)
        #expect(model.trackCard == .nothingLoaded)
        #expect(model.isPlaying)
        #expect(engine.stopCount == 0)
        #expect(bench.settingsStore.loadLooseTrack() == nil)
    }

    @Test func aPickForTheLooseTrackIsDroppedOnceASongIsLoaded() throws {
        let setup = try makeModel()
        let model = setup.model
        // The pill was tapped with nothing loaded; a song is loaded while the file is read.
        model.loadSong(setup.plain.id, from: nil)
        let files = Set((try? FileManager.default.contentsOfDirectory(atPath: trackFiles.directory.path())) ?? [])
        #expect(model.chooseFile(try picked(), for: .looseTrack))
        #expect(model.looseTrack == nil)
        #expect(model.loadedTrack == nil)
        #expect(Set((try? FileManager.default.contentsOfDirectory(atPath: trackFiles.directory.path())) ?? []) == files)
    }

    @Test func withBackingTracksOffTheLooseTrackIsLeftAlone() throws {
        let model = try makeModel().model
        let track = try chooseLooseTrack(on: model)
        model.toggleBackingTracks()
        #expect(model.playerContent == .metronome)
        #expect(model.isTrackInUse == false)
        model.togglePlayback()
        #expect(engine.startedTracks.isEmpty)
        model.togglePlayback()
        model.toggleBackingTracks()
        #expect(model.looseTrack == track)
        #expect(model.isTrackPlayable)
    }

    // MARK: - Kept between launches

    @Test func theLooseTrackIsKeptBetweenLaunches() throws {
        let model = try makeModel().model
        try chooseLooseTrack(on: model)
        model.nudgeOffset(by: 4)
        model.setCountIn(.oneBar)
        model.setMix(0.5)
        let kept = try #require(model.looseTrack)
        #expect(kept.offset == 35)
        #expect(kept.countIn == .oneBar)
        #expect(kept.mix == 0.5)
        #expect(bench.settingsStore.loadLooseTrack() == kept)

        let relaunched = bench.relaunch()
        #expect(relaunched.looseTrack == kept)
        #expect(relaunched.trackSettings == kept.settings)
        #expect(relaunched.isTrackPlayable)
        #expect(relaunched.trackCard == .playable(fileName: "Take.wav"))
        #expect(relaunched.isEdited == false)
    }

    @Test func aLooseTrackWhoseFileIsGoneAtLaunchIsDropped() throws {
        let model = try makeModel().model
        let track = try chooseLooseTrack(on: model)
        try FileManager.default.removeItem(at: try #require(trackFiles.url(for: track.fileID)))

        let relaunched = bench.relaunch()
        #expect(relaunched.looseTrack == nil)
        #expect(relaunched.trackCard == .nothingLoaded)
        #expect(relaunched.trackCard.pill == .chooseFile(.looseTrack))
        #expect(relaunched.trackSettings == nil)
        #expect(bench.settingsStore.loadLooseTrack() == nil)
    }

    @Test func settingsStoreKeepsAndForgetsTheLooseTrack() {
        let store = SettingsStore(defaults: UserDefaults(suiteName: UUID().uuidString)!)
        #expect(store.loadLooseTrack() == nil)
        let track = BackingTrack(fileID: UUID(), fileName: "Take.wav", offset: 31, countIn: .oneBar, mix: -0.25)
        store.saveLooseTrack(track)
        #expect(store.loadLooseTrack() == track)
        store.saveLooseTrack(nil)
        #expect(store.loadLooseTrack() == nil)
    }

    // MARK: - Loading, unloading and removing

    @Test func loadingASongDiscardsTheLooseTrackAndItsFile() throws {
        let setup = try makeModel()
        let model = setup.model
        let track = try chooseLooseTrack(on: model)
        model.loadSong(setup.plain.id, from: nil)
        #expect(model.looseTrack == nil)
        #expect(trackFiles.hasFile(track.fileID) == false)
        #expect(bench.settingsStore.loadLooseTrack() == nil)
        #expect(model.trackCard == .noTrack(songID: setup.plain.id))
        #expect(trackFiles.hasFile(try #require(setup.song.track?.fileID)))

        model.unloadSong()
        #expect(model.looseTrack == nil)
        #expect(model.trackCard == .nothingLoaded)
        #expect(bench.relaunch().looseTrack == nil)
    }

    @Test func loadingASongWhileTheLooseTrackPlaysStops() throws {
        let setup = try makeModel()
        let model = setup.model
        try chooseLooseTrack(on: model)
        model.togglePlayback()
        model.loadSong(setup.plain.id, from: nil)
        #expect(model.isPlaying == false)
        #expect(engine.stopCount == 1)
        #expect(model.settings == setup.plain.settings)
    }

    @Test func namingThePlainSettingsLoadsTheSongAndDiscardsTheLooseTrack() throws {
        let model = try makeModel().model
        let track = try chooseLooseTrack(on: model)
        model.togglePlayback()
        let song = try #require(model.createSong(name: "Named", settings: model.settings, addingTo: nil))
        #expect(model.loadedSongID == song.id)
        #expect(song.track == nil)
        #expect(model.looseTrack == nil)
        #expect(trackFiles.hasFile(track.fileID) == false)
        #expect(model.isPlaying == false)
    }

    @Test func unloadLeavesNoLooseTrack() throws {
        let setup = try makeModel()
        let model = setup.model
        model.loadSong(setup.song.id, from: nil)
        model.setBPM(133)
        model.unloadSong()
        #expect(model.looseTrack == nil)
        #expect(model.loadedTrack == nil)
        #expect(model.trackSettings == nil)
        #expect(model.trackCard == .nothingLoaded)
        #expect(model.settings.bpm == 133)
        #expect(trackFiles.hasFile(try #require(setup.song.track?.fileID)))
        #expect(bench.relaunch().looseTrack == nil)
    }

    @Test func removeDeletesTheLooseTrackAndItsFile() throws {
        let model = try makeModel().model
        let track = try chooseLooseTrack(on: model)
        let ticks = haptics.selectionCount
        model.removeLooseTrack()
        #expect(model.looseTrack == nil)
        #expect(trackFiles.hasFile(track.fileID) == false)
        #expect(bench.settingsStore.loadLooseTrack() == nil)
        #expect(model.trackCard == .nothingLoaded)
        #expect(model.trackCard.pill == .chooseFile(.looseTrack))
        #expect(model.trackSettings == nil)
        #expect(model.isTrackPlayable == false)
        #expect(haptics.selectionCount == ticks + 1)
        #expect(model.settings == plainSettings)
        #expect(bench.relaunch().looseTrack == nil)
    }

    @Test func removingTheLooseTrackWhileItPlaysStops() throws {
        let model = try makeModel().model
        try chooseLooseTrack(on: model)
        model.togglePlayback()
        model.removeLooseTrack()
        #expect(model.isPlaying == false)
        #expect(engine.stopCount == 1)
    }

    @Test func removeDoesNothingWithASongLoaded() throws {
        let setup = try makeModel()
        let model = setup.model
        model.loadSong(setup.song.id, from: nil)
        let track = model.loadedTrack
        model.removeLooseTrack()
        #expect(model.loadedTrack == track)
    }

    @Test func theHeaderMenuOffersRemoveBackingTrackOnlyForALooseTrack() {
        #expect(HeaderMenuItems(hasSong: false, isEdited: false, hasLooseTrack: true).groups
            == [[.saveAsNewSong], [.removeBackingTrack], [.settings]])
        #expect(HeaderMenuItems(hasSong: false, isEdited: false, hasLooseTrack: false).groups
            == [[.saveAsNewSong], [.settings]])
        #expect(HeaderMenuItems(hasSong: true, isEdited: false, hasLooseTrack: true).groups
            == [[.duplicateSong, .addToSetlist], [.unload], [.settings]])
    }

    // MARK: - Save as new song

    @Test func saveAsNewSongTakesTheLooseTrack() throws {
        let model = try makeModel().model
        try chooseLooseTrack(on: model)
        model.setCountIn(.off)
        model.setMix(-0.5)
        let loose = try #require(model.looseTrack)
        model.togglePlayback()
        let song = try #require(model.saveAsNewSong(name: "Taken", settings: model.settings, track: .keep))
        #expect(song.track == loose)
        #expect(model.library.song(id: song.id)?.track == loose)
        #expect(model.loadedSongID == song.id)
        #expect(model.looseTrack == nil)
        #expect(bench.settingsStore.loadLooseTrack() == nil)
        #expect(trackFiles.hasFile(loose.fileID))
        #expect(model.trackCard == .playable(fileName: "Take.wav"))
        #expect(model.trackSettings == loose.settings)
        #expect(model.isEdited == false)
        #expect(model.isPlaying == false)

        // From then on it is the song's: unloading does not make it loose again.
        model.unloadSong()
        #expect(model.looseTrack == nil)
        #expect(trackFiles.hasFile(loose.fileID))
    }

    @Test func saveAsNewSongWithTheLooseTrackRemovedHasNoTrack() throws {
        let model = try makeModel().model
        let loose = try chooseLooseTrack(on: model)
        let song = try #require(model.saveAsNewSong(name: "Bare", settings: model.settings, track: .remove))
        #expect(song.track == nil)
        #expect(model.looseTrack == nil)
        #expect(trackFiles.hasFile(loose.fileID) == false)
    }

    @Test func saveAsNewSongWithAnotherFileKeepsTheCountInAndMix() throws {
        let model = try makeModel().model
        let loose = try chooseLooseTrack(on: model)
        model.setCountIn(.oneBar)
        model.setMix(0.25)
        let song = try #require(model.saveAsNewSong(
            name: "Other", settings: model.settings, track: .attach(try picked("Other.wav", offset: 7))
        ))
        let track = try #require(song.track)
        #expect(track.fileID != loose.fileID)
        #expect(track.fileName == "Other.wav")
        #expect(track.offset == 7)
        #expect(track.countIn == .oneBar)
        #expect(track.mix == 0.25)
        #expect(model.looseTrack == nil)
        #expect(trackFiles.hasFile(loose.fileID) == false)
        #expect(trackFiles.hasFile(track.fileID))
    }

    @Test func saveAsNewSongThatCannotStoreItsFileKeepsTheLooseTrack() throws {
        let model = try makeModel().model
        let loose = try chooseLooseTrack(on: model)
        #expect(model.saveAsNewSong(name: "Other", settings: model.settings, track: .attach(unstorable())) == nil)
        #expect(model.looseTrack == loose)
        #expect(model.loadedSongID == nil)
        #expect(trackFiles.hasFile(loose.fileID))
    }

    // MARK: - Sync mode

    @Test func syncModeDoneKeepsTheChangesAsThePlainSettings() throws {
        let model = try makeModel().model
        try chooseLooseTrack(on: model)
        let library = model.library
        let writes = bench.libraryDefaults.writes
        model.enterSyncMode()
        #expect(model.isSyncModeShown)
        model.setBPM(130)
        model.nudgeOffset(by: 2)
        model.setCountIn(.oneBar)
        model.setMix(0.5)
        #expect(model.hasSyncModeChangesToSave == false)
        let successes = haptics.successCount
        model.finishSyncMode()
        #expect(model.isSyncModeShown == false)
        #expect(model.settings.bpm == 130)
        let loose = try #require(model.looseTrack)
        #expect(loose.offset == 33)
        #expect(loose.countIn == .oneBar)
        #expect(loose.mix == 0.5)
        #expect(model.trackSettings == loose.settings)
        #expect(model.library == library)
        #expect(bench.libraryDefaults.writes == writes)
        #expect(haptics.successCount == successes)
        #expect(model.isSaveOffered == false)

        let relaunched = bench.relaunch()
        #expect(relaunched.settings.bpm == 130)
        #expect(relaunched.looseTrack == loose)
    }

    @Test func syncModeSwipedDownSetsTheLooseTrackBack() throws {
        let model = try makeModel().model
        let chosen = try chooseLooseTrack(on: model)
        model.enterSyncMode()
        model.setBPM(130)
        model.nudgeOffset(by: 2)
        model.setCountIn(.off)
        model.setMix(-1)
        model.cancelSyncMode()
        #expect(model.isSyncModeShown == false)
        #expect(model.settings == plainSettings)
        #expect(model.looseTrack == chosen)
        #expect(model.trackSettings == chosen.settings)
        #expect(bench.relaunch().looseTrack == chosen)
    }

    // MARK: - Track files and iCloud

    @Test func theFileStoresCleanUpKeepsTheLooseTracksFile() throws {
        let model = try makeModel().model
        let loose = try chooseLooseTrack(on: model)
        // Saving the library cleans up the files no song refers to.
        let other = MetronomeSettings(bpm: 77, timeSignature: .threeFour, accents: [1])
        #expect(model.createSong(name: "Elsewhere", settings: other, addingTo: nil) != nil)
        #expect(model.loadedSongID == nil)
        #expect(model.looseTrack == loose)
        #expect(trackFiles.hasFile(loose.fileID))
    }

    @Test func theLooseTrackIsNeverSentToICloudNorChangedFromIt() throws {
        let cloud = FakeCloudStore()
        let a = makeDevice(cloud: cloud), b = makeDevice(cloud: cloud)
        let loose = try chooseLooseTrack(on: a.model)
        // A change to the library sends everything; the loose track is not in it.
        let song = try #require(a.model.createSong(
            name: "Sent", settings: MetronomeSettings(bpm: 77, timeSignature: .threeFour, accents: [1]), addingTo: nil
        ))
        let sent = cloud.storage.values.map { String(decoding: $0, as: UTF8.self) }
        #expect(!sent.isEmpty)
        #expect(sent.allSatisfy { !$0.localizedCaseInsensitiveContains(loose.fileID.uuidString) })
        #expect(sent.allSatisfy { !$0.contains("Take.wav") })
        #expect(a.files.hasFile(loose.fileID))

        cloud.send(.changed, toDevice: 1)
        #expect(b.model.library.song(id: song.id) != nil)
        #expect(b.model.looseTrack == nil)

        // Changes arriving from the other device leave the loose track as it is.
        b.model.renameSong(song.id, to: "Renamed")
        cloud.send(.changed, toDevice: 0)
        #expect(a.model.library.song(id: song.id)?.name == "Renamed")
        #expect(a.model.looseTrack == loose)
        #expect(a.files.hasFile(loose.fileID))
    }

    private func makeDevice(cloud: FakeCloudStore) -> (model: MetronomeModel, files: TrackFileStore) {
        let files = TrackFileStore(directory: bench.root.appending(path: UUID().uuidString))
        let store = SettingsStore(defaults: UserDefaults(suiteName: UUID().uuidString)!)
        store.saveBackingTracksOn(true)
        let model = MetronomeModel(
            engine: FakeClickEngine(),
            store: store,
            haptics: FakeHaptics(),
            libraryStore: LibraryStore(defaults: UserDefaults(suiteName: UUID().uuidString)!),
            sync: LibrarySync(cloud: cloud, defaults: UserDefaults(suiteName: UUID().uuidString)!, syncingDelay: .seconds(3600)),
            trackFiles: files,
            lengthOfTrack: { _ in 222 }
        )
        model.setSyncEnabled(true)
        return (model, files)
    }
}
