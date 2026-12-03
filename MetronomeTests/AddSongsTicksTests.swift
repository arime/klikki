import Foundation
import Testing
@testable import Metronome

/// The Add songs screen's ticks (9.3), and a song made from its New song row.
@MainActor
struct AddSongsTicksTests {
    private let a = UUID(), b = UUID(), c = UUID(), d = UUID()

    // MARK: - The ticks

    @Test func candidatesAreTheSongsNotInTheList() {
        let setup = makeModel()
        let candidates = AddSongsTicks.candidates(
            sortedSongs: setup.model.library.sortedSongs, excluded: [setup["A"], setup["B"], setup["C"]])
        #expect(candidates == [setup["D"], setup["E"]])
    }

    @Test func togglingTicksAndUnticks() {
        var ticks = AddSongsTicks()
        ticks.toggle(a)
        ticks.toggle(b)
        ticks.toggle(a)
        #expect(ticks.ticked == [b])
        #expect(ticks.count == 1)
    }

    @Test func aCreatedSongIsTickedWithTheEarlierTicks() {
        var ticks = AddSongsTicks()
        ticks.toggle(a)
        ticks.created(d)
        #expect(ticks.ticked == [a, d])
    }

    @Test func addFollowsTheCandidatesOrder() {
        var ticks = AddSongsTicks()
        ticks.toggle(d)
        ticks.toggle(a)
        #expect(ticks.added(from: [a, b, c, d]) == [a, d])
    }

    @Test func keepOnlyDropsDeletedTicks() {
        var ticks = AddSongsTicks()
        ticks.toggle(a)
        ticks.toggle(b)
        ticks.keep(only: [b])
        #expect(ticks.ticked == [b])
    }

    // MARK: - A song made from the New song row

    @Test func aSongMadeFromAddSongsIsListedAndTicked() throws {
        let setup = makeModel()
        let made = try makeEncore(in: setup)
        #expect(made.candidates.contains(made.song))
        #expect(made.ticks.ticked == [setup["D"], made.song])
        #expect(setup.model.library.setlist(id: setup.gig)?.songIDs == [setup["A"], setup["B"], setup["C"]])
        #expect(made.draft.songIDs == [setup["A"], setup["B"], setup["C"]])
    }

    @Test func backingOutOfNewSongChangesNothing() {
        let setup = makeModel()
        var ticks = AddSongsTicks()
        ticks.toggle(setup["D"])
        #expect(setup.model.library.songs.count == 5)
        #expect(ticks.ticked == [setup["D"]])
        #expect(setup.model.library.setlist(id: setup.gig)?.songIDs == [setup["A"], setup["B"], setup["C"]])
    }

    @Test func theSetlistChangesOnlyWithTheEditorsSave() throws {
        let setup = makeModel()
        var made = try makeEncore(in: setup)
        made.draft.append(made.ticks.added(from: made.candidates))
        #expect(setup.model.library.setlist(id: setup.gig)?.songIDs == [setup["A"], setup["B"], setup["C"]])
        setup.model.saveSetlist(made.draft)
        #expect(
            setup.model.library.setlist(id: setup.gig)?.songIDs
                == [setup["A"], setup["B"], setup["C"], setup["D"], made.song])
    }

    @Test func leavingTheSetlistEditorKeepsTheSong() throws {
        let setup = makeModel()
        let made = try makeEncore(in: setup)
        // The draft is dropped unsaved.
        #expect(setup.model.library.setlist(id: setup.gig)?.songIDs == [setup["A"], setup["B"], setup["C"]])
        #expect(setup.model.library.songs.contains { $0.id == made.song && $0.name == "Encore" })
    }

    // MARK: - Setup

    /// The songs A to E and the setlist Gig holding A, B and C, in that order.
    private struct Setup {
        let model: MetronomeModel
        let songs: [String: UUID]
        let gig: UUID

        subscript(_ name: String) -> UUID { songs[name]! }
    }

    private func settings(_ bpm: Int) -> MetronomeSettings {
        MetronomeSettings(bpm: bpm, timeSignature: .fourFour, accents: [1])
    }

    private func makeModel() -> Setup {
        let model = MetronomeModel(
            engine: FakeClickEngine(), store: SettingsStore(defaults: UserDefaults(suiteName: UUID().uuidString)!),
            haptics: FakeHaptics(), libraryStore: LibraryStore(defaults: UserDefaults(suiteName: UUID().uuidString)!),
            trackFiles: .temporary()
        )
        var songs: [String: UUID] = [:]
        for (index, name) in ["A", "B", "C", "D", "E"].enumerated() {
            songs[name] = model.createSong(name: name, settings: settings(100 + index), addingTo: nil)!.id
        }
        let gig = model.makeSetlist("Gig", songs: [songs["A"]!, songs["B"]!, songs["C"]!])
        return Setup(model: model, songs: songs, gig: gig)
    }

    /// Edit setlist for Gig, D ticked on Add songs, then "Encore" saved from the New song row.
    private func makeEncore(in setup: Setup) throws
        -> (draft: SetlistDraft, ticks: AddSongsTicks, song: UUID, candidates: [UUID])
    {
        let draft = SetlistDraft(editing: try #require(setup.model.library.setlist(id: setup.gig)))
        var ticks = AddSongsTicks()
        ticks.toggle(setup["D"])
        let song = try #require(setup.model.createSong(name: "Encore", settings: settings(90), addingTo: nil))
        ticks.created(song.id)
        let candidates = AddSongsTicks.candidates(sortedSongs: setup.model.library.sortedSongs, excluded: draft.songIDs)
        return (draft, ticks, song.id, candidates)
    }
}
