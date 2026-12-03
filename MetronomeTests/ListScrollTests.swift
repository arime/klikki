import Foundation
import Testing
@testable import Metronome

/// Which row a library list scrolls to as it appears: the song just saved in a song editor
/// pushed from it, or, the first time, the marked song (8, 8.2, 8.3, 9.3).
struct ListScrollTests {
    private let harbour = Song(id: UUID(), name: "Harbour Lights", settings: MetronomeSettings())
    private let northern = Song(id: UUID(), name: "Northern Line", settings: MetronomeSettings())
    private let zebra = Song(id: UUID(), name: "Zebra Crossing", settings: MetronomeSettings())

    private var rows: [Song] { [harbour, northern, zebra] }

    @Test func theSavedSongIsScrolledTo() {
        let target = ListScroll.target(saved: zebra.id, loaded: nil, rows: rows, search: "")
        #expect(target == .saved(zebra.id))
    }

    @Test func theSavedSongWinsOverTheLoadedSong() {
        let target = ListScroll.target(saved: zebra.id, loaded: harbour.id, rows: rows, search: "")
        #expect(target == .saved(zebra.id))
    }

    @Test func theLoadedSongIsScrolledToWhenNothingWasSaved() {
        let target = ListScroll.target(saved: nil, loaded: northern.id, rows: rows, search: "")
        #expect(target == .loaded(northern.id))
    }

    @Test func nothingWithNeitherASavedNorALoadedSong() {
        #expect(ListScroll.target(saved: nil, loaded: nil, rows: rows, search: "") == nil)
    }

    @Test func aSavedSongTheSearchDoesNotFindIsNotScrolledTo() {
        let target = ListScroll.target(saved: zebra.id, loaded: nil, rows: rows, search: "north")
        #expect(target == nil)
    }

    @Test func aSavedSongTheSearchHidesDoesNotFallBackToTheLoadedSong() {
        let target = ListScroll.target(saved: zebra.id, loaded: northern.id, rows: rows, search: "north")
        #expect(target == nil)
    }

    @Test func aSavedSongTheSearchFindsIsScrolledTo() {
        let target = ListScroll.target(saved: northern.id, loaded: nil, rows: rows, search: " NORTH ")
        #expect(target == .saved(northern.id))
    }

    @Test func aSearchOfSpacesHidesNothing() {
        let target = ListScroll.target(saved: zebra.id, loaded: nil, rows: rows, search: "   ")
        #expect(target == .saved(zebra.id))
    }

    @Test func aSavedSongNotInTheListIsNotScrolledTo() {
        let elsewhere = UUID()
        #expect(ListScroll.target(saved: elsewhere, loaded: nil, rows: rows, search: "") == nil)
    }

    @Test func aLoadedSongTheSearchHidesIsNotScrolledTo() {
        #expect(ListScroll.target(saved: nil, loaded: zebra.id, rows: rows, search: "harb") == nil)
    }
}

/// The song a pushed song editor saved is kept in the model for the list under it, and taken once.
@MainActor
struct SavedSongModelTests {
    private func makeModel() -> MetronomeModel {
        MetronomeModel(
            engine: FakeClickEngine(), store: SettingsStore(defaults: UserDefaults(suiteName: UUID().uuidString)!),
            haptics: FakeHaptics(), libraryStore: LibraryStore(defaults: UserDefaults(suiteName: UUID().uuidString)!),
            trackFiles: .temporary()
        )
    }

    @Test func nothingIsSavedAtFirst() {
        #expect(makeModel().takeSavedSong() == nil)
    }

    @Test func theSavedSongIsTakenOnce() {
        let model = makeModel()
        let id = UUID()
        model.noteSavedSong(id)
        #expect(model.takeSavedSong() == id)
        #expect(model.takeSavedSong() == nil)
    }

    @Test func theLastSavedSongCounts() {
        let model = makeModel()
        let first = UUID(), second = UUID()
        model.noteSavedSong(first)
        model.noteSavedSong(second)
        #expect(model.takeSavedSong() == second)
    }
}
