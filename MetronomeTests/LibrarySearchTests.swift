import Foundation
import Testing
@testable import Metronome

/// The Library screen's search (8.1, 8.2, 9.1): closed until its button opens it on the tab
/// shown, open with its text until Cancel, and covering only that tab.
struct LibrarySearchTests {
    private let t0 = Date(timeIntervalSince1970: 2_000_000_000)

    @Test func theLibraryOpensWithSearchClosedAndEmpty() {
        let search = LibrarySearch()
        #expect(!search.isOpen)
        #expect(search.tab == nil)
        #expect(search.placeholder == nil)
        #expect(search.text.isEmpty)
    }

    @Test(arguments: [LibraryTab.songs, .setlists])
    func theButtonOpensSearchOnTheTabShown(tab: LibraryTab) {
        var search = LibrarySearch()
        search.toggle(on: tab)
        #expect(search.isOpen)
        #expect(search.tab == tab)
        #expect(search.text.isEmpty)
    }

    @Test func thePlaceholderNamesTheTabSearched() {
        var songs = LibrarySearch()
        songs.open(on: .songs)
        #expect(songs.placeholder == "Search songs")
        var setlists = LibrarySearch()
        setlists.open(on: .setlists)
        #expect(setlists.placeholder == "Search setlists")
    }

    @Test func cancelClosesSearchAndEmptiesTheText() {
        var search = LibrarySearch()
        search.open(on: .setlists)
        search.text = "gig"
        search.cancel()
        #expect(!search.isOpen)
        #expect(search.placeholder == nil)
        #expect(search.text.isEmpty)
    }

    /// The search button tapped again while search is open does as Cancel.
    @Test func theButtonTappedAgainCancels() {
        var search = LibrarySearch()
        search.toggle(on: .songs)
        search.text = "har"
        search.toggle(on: .songs)
        #expect(!search.isOpen)
        #expect(search.text.isEmpty)
    }

    /// Only a screen pushed over the Library screen can show another tab, as a new setlist saved
    /// from a Songs tab row's menu does; the search, which covers only its own tab, ends then.
    @Test func anotherTabShownEndsTheSearch() {
        var search = LibrarySearch()
        search.open(on: .songs)
        search.text = "har"
        search.follow(.setlists)
        #expect(!search.isOpen)
        #expect(search.text.isEmpty)
    }

    @Test func theTabSearchedKeepsTheSearch() {
        var search = LibrarySearch()
        search.open(on: .songs)
        search.text = "har"
        search.follow(.songs)
        #expect(search.tab == .songs)
        #expect(search.text == "har")
    }

    @Test func aClosedSearchFollowsNoTab() {
        var search = LibrarySearch()
        search.follow(.setlists)
        #expect(search == LibrarySearch())
    }

    @Test func theSongsSearchFindsSongsByName() {
        var library = Library()
        let friday = library.addSong(name: "Friday Night", settings: MetronomeSettings(), now: t0)!
        let harbour = library.addSong(name: "Harbour Lights", settings: MetronomeSettings(), now: t0)!
        var search = LibrarySearch()
        search.open(on: .songs)
        search.text = "har"
        #expect([friday, harbour].filter(search.finds) == [harbour])
    }

    @Test func theSetlistsSearchFindsSetlistsByName() {
        let gig = Setlist(id: UUID(), name: "Friday gig", songIDs: [], lastUsed: t0)
        let wedding = Setlist(id: UUID(), name: "Wedding", songIDs: [], lastUsed: t0)
        var search = LibrarySearch()
        search.open(on: .setlists)
        search.text = "fri"
        #expect([gig, wedding].filter(search.finds) == [gig])
    }

    @Test func emptyTextFindsEverything() {
        var library = Library()
        let song = library.addSong(name: "Harbour Lights", settings: MetronomeSettings(), now: t0)!
        let gig = Setlist(id: UUID(), name: "Friday gig", songIDs: [], lastUsed: t0)
        var search = LibrarySearch()
        search.open(on: .songs)
        #expect(search.finds(song))
        search.cancel()
        search.open(on: .setlists)
        #expect(search.finds(gig))
    }

    @Test func aClosedSearchOffersItsButtonOnATabWithRows() {
        let search = LibrarySearch()
        #expect(search.offersButton(onEmptyTab: false))
    }

    @Test func anEmptyTabOffersNoSearchButton() {
        let search = LibrarySearch()
        #expect(!search.offersButton(onEmptyTab: true))
    }

    /// While search is open its button stands, selected, to close it, also on a tab emptied
    /// meanwhile.
    @Test func anOpenSearchKeepsItsButton() {
        var search = LibrarySearch()
        search.open(on: .songs)
        #expect(search.offersButton(onEmptyTab: false))
        #expect(search.offersButton(onEmptyTab: true))
    }

    @Test func theEscapeCancelsAnOpenSearchFirst() {
        var search = LibrarySearch()
        search.open(on: .songs)
        search.text = "har"
        let took = search.takeEscape()
        #expect(took)
        #expect(!search.isOpen)
        #expect(search.text.isEmpty)
    }

    /// Opening search leaves the list where it is: the field stands fixed under the top row.
    @Test(arguments: [LibraryTab.songs, .setlists])
    func openingSearchLeavesTheListWhereItIs(tab: LibraryTab) {
        let closed = LibrarySearch()
        var search = closed
        search.toggle(on: tab)
        #expect(!search.scrollsListToTop(after: closed))
    }

    /// Each change of the text shows the list from its top, the first found row under the field.
    @Test func typingScrollsTheListToItsTop() {
        var search = LibrarySearch()
        search.open(on: .songs)
        let before = search
        search.text = "h"
        #expect(search.scrollsListToTop(after: before))
        let typed = search
        search.text = "ha"
        #expect(search.scrollsListToTop(after: typed))
    }

    /// The ⓧ, or deleting the last character, is a change of the text too.
    @Test func emptyingTheTextScrollsTheListToItsTop() {
        var search = LibrarySearch()
        search.open(on: .setlists)
        search.text = "gig"
        let before = search
        search.text = ""
        #expect(search.scrollsListToTop(after: before))
    }

    /// Cancel, the button's second tap and the + empty the text but leave the list where it is.
    @Test(arguments: ["", "har"])
    func cancelLeavesTheListWhereItIs(text: String) {
        var search = LibrarySearch()
        search.open(on: .songs)
        search.text = text
        let before = search
        search.cancel()
        #expect(!search.scrollsListToTop(after: before))
    }

    @Test func anotherTabShownLeavesTheListWhereItIs() {
        var search = LibrarySearch()
        search.open(on: .songs)
        search.text = "har"
        let before = search
        search.follow(.setlists)
        #expect(!search.scrollsListToTop(after: before))
    }

    @Test func theSameTextLeavesTheListWhereItIs() {
        var search = LibrarySearch()
        search.open(on: .songs)
        search.text = "har"
        #expect(!search.scrollsListToTop(after: search))
    }

    @Test func theEscapeLeavesAClosedSearchToTheLibrary() {
        var search = LibrarySearch()
        let took = search.takeEscape()
        #expect(!took)
        #expect(!search.isOpen)
    }
}
