import Foundation
import Testing
@testable import Metronome

/// Where the library opens (8, "Where it opens").
struct LibraryRouteTests {
    private let gig = UUID(), song = UUID()

    @Test func theLibraryOpensOnTheSongsTab() {
        #expect(LibraryRoute.opening(loadedFromSetlist: nil, newSetlistWith: nil) == [])
    }

    @Test func aSongFromASetlistOpensItsView() {
        #expect(LibraryRoute.opening(loadedFromSetlist: gig, newSetlistWith: nil) == [.setlist(gig)])
    }

    @Test func newSetlistFromTheHeaderOpensTheEditor() {
        #expect(
            LibraryRoute.opening(loadedFromSetlist: gig, newSetlistWith: song)
                == [.newSetlist(startingWith: [song])]
        )
    }

    /// A setlist deleted, here or on another device, takes its view and what is over it away,
    /// Add songs included (8, 8.3).
    @Test func aDeletedSetlistTakesItsScreensAway() {
        let other = UUID()
        let path: [LibraryRoute] = [.setlist(gig), .addSongs(toSetlist: gig), .newSong]
        #expect(LibraryRoute.keeping(path, setlists: [gig, other]) == path)
        #expect(LibraryRoute.keeping(path, setlists: [other]) == [])
        #expect(LibraryRoute.keeping([.newSong, .editSetlist(gig)], setlists: []) == [.newSong])
        #expect(LibraryRoute.keeping([.newSong, .addSongs(toSetlist: gig)], setlists: []) == [.newSong])
    }

    /// The Library screen is the root of the sheet's stack: it opens on the Songs tab with
    /// nothing pushed, and under a setlist's view or the New setlist editor on the Setlists tab,
    /// so that back goes there (8).
    @Test func theTabUnderTheOpeningScreensIsSetlistsWhenAnyArePushed() {
        #expect(LibraryTab.opening(under: []) == .songs)
        #expect(LibraryTab.opening(under: [.setlist(gig)]) == .setlists)
        #expect(LibraryTab.opening(under: [.newSetlist(startingWith: [song])]) == .setlists)
    }

    /// Any screen with unsaved changes holds the swipe down back, whichever screen reports last.
    @Test func unsavedChangesAnywhereInTheStackHoldTheSwipeBack() {
        var value = false
        LibraryUnsavedChanges.reduce(value: &value) { true }
        LibraryUnsavedChanges.reduce(value: &value) { false }
        #expect(value)
        var none = LibraryUnsavedChanges.defaultValue
        LibraryUnsavedChanges.reduce(value: &none) { false }
        #expect(none == false)
    }
}
