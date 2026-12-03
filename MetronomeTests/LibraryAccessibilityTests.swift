import Testing
@testable import Metronome

/// What VoiceOver reads on the Library screen (13), and the count line of a setlist's row (9.1).
struct LibraryAccessibilityTests {
    @Test func theMoreButtonNamesTheSong() {
        #expect(LibraryAccessibility.moreLabel(for: "Harbour Lights") == "More for Harbour Lights")
    }

    @Test func theEditorsRemoveButtonNamesTheSong() {
        #expect(LibraryAccessibility.removeLabel(for: "Harbour Lights") == "Remove Harbour Lights")
    }

    @Test func theSortButtonNamesTheTab() {
        #expect(LibraryAccessibility.sortLabel(for: .songs) == "Sort songs")
        #expect(LibraryAccessibility.sortLabel(for: .setlists) == "Sort setlists")
    }

    @Test func theSearchButtonNamesTheTab() {
        #expect(LibraryAccessibility.searchLabel(for: .songs) == "Search songs")
        #expect(LibraryAccessibility.searchLabel(for: .setlists) == "Search setlists")
    }

    @Test func aSetlistReadsItsNameAndCount() {
        #expect(LibraryAccessibility.setlistLabel(name: "Friday gig", count: 8, hasLoaded: false) == "Friday gig, 8 songs")
        #expect(LibraryAccessibility.setlistLabel(name: "Solo", count: 1, hasLoaded: false) == "Solo, 1 song")
        #expect(
            LibraryAccessibility.setlistLabel(name: "Friday gig", count: 8, hasLoaded: true)
                == "Friday gig, 8 songs, has the loaded song"
        )
    }

    @Test func theCountReadsSongOrSongs() {
        #expect(LibraryAccessibility.songCount(0) == "0 songs")
        #expect(LibraryAccessibility.songCount(1) == "1 song")
        #expect(LibraryAccessibility.songCount(8) == "8 songs")
    }

    @Test func aSetlistsPillsReadAsTheirMenuItemsDo() {
        #expect(LibraryAccessibility.stagePillLabel == "Stage mode")
        #expect(LibraryAccessibility.editPillLabel == "Edit setlist")
    }

    @Test func theLoadedRowsEjectReadsAsTheHeaderMenusUnload() {
        #expect(LibraryAccessibility.unloadLabel == "Unload")
    }

    @Test func aNamedBackButtonReadsItsName() {
        #expect(LibraryAccessibility.backLabel(name: "Library") == "Back to Library")
        #expect(LibraryAccessibility.backLabel(name: "Add songs") == "Back to Add songs")
    }

    @Test func aBackButtonWithoutANameReadsBack() {
        #expect(LibraryAccessibility.backLabel(name: nil) == "Back")
    }
}
