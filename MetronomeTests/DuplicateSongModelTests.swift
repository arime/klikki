import Foundation
import Testing
@testable import Metronome

/// A clock the tests move by hand, so that a later change really is later.
@MainActor
private final class Clock {
    private var current = Date(timeIntervalSince1970: 2_000_000_000)

    func now() -> Date {
        current
    }

    func advance() {
        current += 10
    }
}

/// Duplicate song (10.4): a copy with a backing track of its own, its file copied under a new
/// identifier (5.1).
@MainActor
@Suite
struct DuplicateSongModelTests {
    private let bench: TrackTestBench
    private var engine: FakeClickEngine { bench.engine }
    private var trackFiles: TrackFileStore { bench.trackFiles }
    private let cloud = FakeCloudStore()
    private let clock = Clock()

    init() throws {
        bench = try TrackTestBench()
    }

    /// The model and the three songs of its setlist "Gig", in this order.
    private struct Setup {
        let model: MetronomeModel
        /// Loaded from the setlist: 120 BPM, 4/4, a track at 0.48 s with a one-bar count-in and
        /// the mix at -0.5, with its file unless `missing`.
        let song: Song
        /// 90 BPM, no track.
        let plain: Song
        /// 140 BPM, a playable track.
        let other: Song
        let setlist: UUID
    }

    private func makeModel(missing: Bool = false) throws -> Setup {
        let moment = Date()
        var library = Library()
        let songTrack = try bench.makeTrack(countIn: .oneBar, mix: -0.5, missing: missing)
        let otherTrack = try bench.makeTrack()
        let added = [
            library.addSong(name: "Song", settings: MetronomeSettings(), track: songTrack, now: moment),
            library.addSong(
                name: "Plain", settings: MetronomeSettings(bpm: 90, timeSignature: .fourFour, accents: [1]), now: moment
            ),
            library.addSong(
                name: "Other", settings: MetronomeSettings(bpm: 140, timeSignature: .fourFour, accents: [1]),
                track: otherTrack, now: moment
            ),
        ]
        let song = try #require(added[0])
        let plain = try #require(added[1])
        let other = try #require(added[2])
        let setlist = library.addSetlist(name: "Gig", now: moment)
        for id in [song.id, plain.id, other.id] {
            library.add(id, toSetlist: setlist.id, now: moment)
        }
        bench.libraryStore.save(LibraryState(library: library, loadedSongID: song.id, loadedFromSetlistID: setlist.id))
        return Setup(model: bench.relaunch(), song: song, plain: plain, other: other, setlist: setlist.id)
    }

    private func picked(_ name: String = "Take.wav", offset: Int = 48) throws -> PickedTrack {
        PickedTrack(url: try bench.sourceFile(named: name), fileName: name, offset: offset)
    }

    /// The names of the copies in the track file store, each its file identifier and extension.
    private func storedFiles() -> Set<String> {
        Set((try? FileManager.default.contentsOfDirectory(atPath: trackFiles.directory.path())) ?? [])
    }

    /// When each part of the song's record last changed.
    private func partTimes(of id: UUID, in model: MetronomeModel) -> [String: Date] {
        model.library.songRecords[id]?.parts.mapValues(\.time) ?? [:]
    }

    /// The song's tempo as its tempo part and its track part hold them.
    private func partTempos(of id: UUID, in model: MetronomeModel) -> (tempo: JSONValue?, track: JSONValue?) {
        let parts = model.library.songRecords[id]?.parts
        let tempo = parts?[SongRecord.tempoKey]?.value
        guard case .object(let fields)? = parts?[SongRecord.trackKey]?.value else { return (tempo, nil) }
        return (tempo, fields[SongRecord.trackTempoKey])
    }

    // MARK: - The copy's file

    @Test func theCopyHasItsOwnFile() throws {
        let setup = try makeModel()
        let model = setup.model
        let originalTimes = partTimes(of: setup.song.id, in: model)
        let copy = try #require(model.duplicateSong(setup.song.id, name: "Song copy", settings: setup.song.settings, loading: false))
        let track = try #require(copy.track)
        let original = try #require(setup.song.track)
        #expect(track.fileID != original.fileID)
        #expect(trackFiles.hasFile(track.fileID))
        #expect(trackFiles.hasFile(original.fileID))
        #expect(track.fileName == original.fileName)
        #expect(track.offset == original.offset)
        #expect(track.countIn == .oneBar)
        #expect(track.mix == -0.5)
        #expect(copy.name == "Song copy")
        #expect(copy.settings == setup.song.settings)
        #expect(model.library.songs.count == 4)
        #expect(model.library.song(id: copy.id) == copy)
        // The original's record is not written.
        #expect(partTimes(of: setup.song.id, in: model) == originalTimes)
        #expect(model.library.song(id: setup.song.id) == setup.song)
        // Saved on the device as well.
        #expect(bench.libraryStore.load().library.song(id: copy.id) == copy)
    }

    @Test func theCopysRecordHoldsItsTempoInTheTempoAndTrackParts() throws {
        let setup = try makeModel()
        let model = setup.model
        var settings = setup.song.settings
        settings.setBPM(130)
        let copy = try #require(model.duplicateSong(setup.song.id, name: "Song copy", settings: settings, loading: false))
        #expect(copy.settings.bpm == 130)
        let tempos = partTempos(of: copy.id, in: model)
        #expect(tempos.tempo == .number(130))
        #expect(tempos.track == .number(130))
        // The original's parts keep its own tempo.
        let original = partTempos(of: setup.song.id, in: model)
        #expect(original.tempo == .number(120))
        #expect(original.track == .number(120))
    }

    @Test func theCopyIsInNoSetlistAndNotLoaded() throws {
        let setup = try makeModel()
        let model = setup.model
        let members = model.library.songs(inSetlist: setup.setlist)
        let lastUsed = model.library.setlist(id: setup.setlist)?.lastUsed
        let copy = try #require(model.duplicateSong(setup.song.id, name: "Song copy", settings: setup.song.settings, loading: false))
        #expect(model.loadedSongID == setup.song.id)
        #expect(model.loadedFromSetlistID == setup.setlist)
        #expect(model.library.songs(inSetlist: setup.setlist) == members)
        #expect(model.library.setlists.allSatisfy { !$0.songIDs.contains(copy.id) })
        #expect(model.library.setlist(id: setup.setlist)?.lastUsed == lastUsed)
        #expect(model.lastPlayed[copy.id] == nil)
    }

    @Test func aCopyIsNotLoadedEvenWhenItNamesTheCurrentSettings() throws {
        let setup = try makeModel()
        let model = setup.model
        model.unloadSong()
        let copy = try #require(model.duplicateSong(setup.plain.id, name: "Plain copy", settings: model.settings, loading: false))
        #expect(copy.settings == model.settings)
        #expect(model.loadedSongID == nil)
        #expect(model.lastPlayed[copy.id] == nil)
    }

    @Test func replacingTheOriginalsFileLeavesTheCopys() throws {
        let setup = try makeModel()
        let model = setup.model
        let copy = try #require(model.duplicateSong(setup.song.id, name: "Song copy", settings: setup.song.settings, loading: false))
        let copyTimes = partTimes(of: copy.id, in: model)
        model.editSong(setup.song.id, name: "Song", settings: setup.song.settings, track: .attach(try picked("New.wav")))
        let copyTrack = try #require(copy.track)
        #expect(trackFiles.hasFile(copyTrack.fileID))
        #expect(model.library.song(id: copy.id)?.track == copy.track)
        #expect(partTimes(of: copy.id, in: model) == copyTimes)
        // The original's old file is gone; the copy's is not.
        #expect(trackFiles.hasFile(try #require(setup.song.track?.fileID)) == false)
    }

    @Test func removingTheCopysTrackLeavesTheOriginals() throws {
        let setup = try makeModel()
        let model = setup.model
        let copy = try #require(model.duplicateSong(setup.song.id, name: "Song copy", settings: setup.song.settings, loading: false))
        model.editSong(copy.id, name: "Song copy", settings: copy.settings, track: .remove)
        #expect(model.library.song(id: copy.id)?.track == nil)
        #expect(trackFiles.hasFile(try #require(copy.track?.fileID)) == false)
        #expect(trackFiles.hasFile(try #require(setup.song.track?.fileID)))
        #expect(model.library.song(id: setup.song.id)?.track == setup.song.track)
        #expect(model.isTrackPlayable)
    }

    @Test func deletingTheOriginalKeepsTheCopysFile() throws {
        let setup = try makeModel()
        let model = setup.model
        let copy = try #require(model.duplicateSong(setup.song.id, name: "Song copy", settings: setup.song.settings, loading: false))
        model.deleteSong(setup.song.id)
        #expect(trackFiles.hasFile(try #require(copy.track?.fileID)))
        #expect(trackFiles.hasFile(try #require(setup.song.track?.fileID)) == false)
        #expect(model.library.song(id: copy.id)?.track == copy.track)
    }

    @Test func aMissingOriginalGivesAMissingCopy() throws {
        let setup = try makeModel(missing: true)
        let model = setup.model
        let original = try #require(setup.song.track)
        let copy = try #require(model.duplicateSong(setup.song.id, name: "Song copy", settings: setup.song.settings, loading: false))
        let track = try #require(copy.track)
        #expect(track.fileID != original.fileID)
        #expect(trackFiles.hasFile(track.fileID) == false)
        #expect(model.hasTrackFile(for: copy) == false)
        #expect(track.fileName == original.fileName)
        #expect(track.offset == original.offset)
        #expect(track.countIn == original.countIn)
        #expect(track.mix == original.mix)

        // A file picked for the original's missing track is stored under the original's identifier only.
        #expect(model.chooseFileForLoadedTrack(try picked("Song.m4a"), for: original.fileID))
        #expect(trackFiles.hasFile(original.fileID))
        #expect(trackFiles.hasFile(track.fileID) == false)
        #expect(model.library.song(id: copy.id)?.track == copy.track)
    }

    @Test func aFileThatCannotBeCopiedSavesNothing() throws {
        let setup = try makeModel()
        let model = setup.model
        let library = model.library
        let saved = bench.libraryStore.load()
        let files = storedFiles()
        let directory = trackFiles.directory.path()
        let manager = FileManager.default
        try manager.setAttributes([.posixPermissions: 0o555], ofItemAtPath: directory)
        defer { try? manager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: directory) }
        model.togglePlayback()
        #expect(model.duplicateSong(setup.song.id, name: "Song copy", settings: setup.song.settings, loading: false) == nil)
        #expect(model.duplicateSong(setup.song.id, name: "Song copy", settings: setup.song.settings, loading: true) == nil)
        #expect(model.library == library)
        #expect(bench.libraryStore.load() == saved)
        #expect(storedFiles() == files)
        #expect(model.loadedSongID == setup.song.id)
        #expect(model.isPlaying)
        #expect(engine.stopCount == 0)
    }

    // MARK: - Changes made in the editor

    @Test func aCopyWithItsTrackRemovedHasNone() throws {
        let setup = try makeModel()
        let model = setup.model
        let files = storedFiles()
        let copy = try #require(
            model.duplicateSong(setup.song.id, name: "Song copy", settings: setup.song.settings, track: .remove, loading: false)
        )
        #expect(copy.track == nil)
        #expect(model.library.songRecords[copy.id]?.parts[SongRecord.trackKey] == nil)
        #expect(storedFiles() == files)
    }

    @Test func aCopyOfASongWithoutATrackHasNone() throws {
        let setup = try makeModel()
        let model = setup.model
        let files = storedFiles()
        let copy = try #require(model.duplicateSong(setup.plain.id, name: "Plain copy", settings: setup.plain.settings, loading: false))
        #expect(copy.track == nil)
        #expect(storedFiles() == files)
    }

    @Test func aCopyWithAReplacedFileKeepsTheCountInAndMix() throws {
        let setup = try makeModel()
        let model = setup.model
        let copy = try #require(
            model.duplicateSong(
                setup.song.id, name: "Song copy", settings: setup.song.settings, track: .attach(try picked(offset: 31)),
                loading: false
            )
        )
        let track = try #require(copy.track)
        #expect(track.offset == 31)
        #expect(track.countIn == .oneBar)
        #expect(track.mix == -0.5)
        #expect(track.fileName == "Take.wav")
        #expect(track.fileID != setup.song.track?.fileID)
        #expect(trackFiles.hasFile(track.fileID))
        #expect(trackFiles.hasFile(try #require(setup.song.track?.fileID)))
    }

    @Test func anEmptyNameMakesNoCopy() throws {
        let setup = try makeModel()
        let model = setup.model
        let library = model.library
        let files = storedFiles()
        #expect(model.duplicateSong(setup.song.id, name: "  ", settings: setup.song.settings, loading: false) == nil)
        #expect(model.duplicateSong(UUID(), name: "Gone copy", settings: setup.song.settings, loading: false) == nil)
        #expect(model.library == library)
        #expect(storedFiles() == files)
    }

    // MARK: - From the header menu

    @Test func duplicatingFromTheHeaderLoadsTheCopyOnItsOwn() throws {
        let setup = try makeModel()
        let model = setup.model
        model.seekTrack(to: 30)
        let copy = try #require(model.duplicateSong(setup.song.id, name: "Song copy", settings: setup.song.settings, loading: true))
        #expect(model.loadedSongID == copy.id)
        #expect(model.loadedFromSetlistID == nil)
        #expect(model.position == nil)
        #expect(model.isEdited == false)
        #expect(model.lastPlayed[copy.id] != nil)
        #expect(model.trackSettings == copy.track?.settings)
        #expect(model.trackPosition == 0)
        #expect(model.isTrackPlayable)
        #expect(model.library.song(id: setup.song.id) == setup.song)
        #expect(bench.libraryStore.load().loadedSongID == copy.id)
    }

    @Test func duplicatingFromTheHeaderWhilePlayingAPlayableTrackStops() throws {
        let setup = try makeModel()
        let model = setup.model
        model.togglePlayback()
        _ = try #require(model.duplicateSong(setup.song.id, name: "Song copy", settings: setup.song.settings, loading: true))
        #expect(model.isPlaying == false)
        #expect(engine.stopCount == 1)
    }

    @Test func duplicatingASongWithoutATrackWhilePlayingKeepsPlaying() throws {
        let setup = try makeModel()
        let model = setup.model
        model.loadSong(setup.plain.id, from: setup.setlist)
        model.togglePlayback()
        let copy = try #require(model.duplicateSong(setup.plain.id, name: "Plain copy", settings: setup.plain.settings, loading: true))
        #expect(model.loadedSongID == copy.id)
        #expect(model.isPlaying)
        #expect(engine.stopCount == 0)
    }

    // MARK: - Another device

    /// One phone with sync on the shared fake iCloud, with its own track files.
    private func makeDevice() -> (model: MetronomeModel, files: TrackFileStore) {
        let files = TrackFileStore(directory: bench.root.appending(path: UUID().uuidString))
        let clock = clock
        let store = SettingsStore(defaults: UserDefaults(suiteName: UUID().uuidString)!)
        store.saveBackingTracksOn(true)
        let model = MetronomeModel(
            engine: FakeClickEngine(),
            store: store,
            haptics: FakeHaptics(),
            libraryStore: LibraryStore(defaults: UserDefaults(suiteName: UUID().uuidString)!),
            sync: LibrarySync(cloud: cloud, defaults: UserDefaults(suiteName: UUID().uuidString)!, syncingDelay: .seconds(3600)),
            now: { clock.now() },
            trackFiles: files,
            lengthOfTrack: { _ in 222 }
        )
        model.setSyncEnabled(true)
        return (model, files)
    }

    @Test func theCopysTrackArrivesMissingOnAnotherDevice() throws {
        let a = makeDevice(), b = makeDevice()
        clock.advance()
        let settings = MetronomeSettings(bpm: 100, timeSignature: .fourFour, accents: [1])
        let song = try #require(a.model.createSong(name: "Song", settings: settings, addingTo: nil, track: try picked()))
        let fileID = try #require(song.track?.fileID)
        cloud.send(.changed, toDevice: 1)
        try b.files.store(try bench.sourceFile(named: "Take.wav"), as: fileID)
        let arrived = try #require(b.model.library.song(id: song.id))
        #expect(b.model.hasTrackFile(for: arrived))

        clock.advance()
        let copy = try #require(a.model.duplicateSong(song.id, name: "Song copy", settings: settings, loading: false))
        #expect(a.model.hasTrackFile(for: copy))
        cloud.send(.changed, toDevice: 1)
        let bCopy = try #require(b.model.library.song(id: copy.id))
        let track = try #require(bCopy.track)
        #expect(track.fileID != fileID)
        #expect(track == copy.track)
        #expect(b.model.hasTrackFile(for: bCopy) == false)
        #expect(b.model.hasTrackFile(for: arrived))
        #expect(b.files.hasFile(fileID))
    }
}
