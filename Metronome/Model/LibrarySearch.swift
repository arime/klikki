/// The Library screen's search (8.1, 8.2, 9.1): closed and empty each time the library opens,
/// opened by its button on the tab shown, and open, with its text, until Cancel. It covers only
/// that tab: its field hides the tabs, so the tab cannot change while it is open.
struct LibrarySearch: Equatable {
    /// The tab the search was opened on; nil while it is closed.
    private(set) var tab: LibraryTab?
    /// What is typed in the field. It stays while a screen is pushed over the Library screen.
    var text = ""

    /// Whether the field stands under the top row in place of the tabs.
    var isOpen: Bool { tab != nil }

    /// The field's placeholder and VoiceOver name, `Search songs` or `Search setlists`, after
    /// the tab searched; nil while search is closed.
    var placeholder: String? {
        tab.map(LibraryAccessibility.searchLabel)
    }

    mutating func open(on tab: LibraryTab) {
        self.tab = tab
    }

    /// Cancel: the text is emptied and the tabs come back, on the tab searched. The + and the
    /// large button of an empty tab end the search the same way before opening their editor.
    mutating func cancel() {
        tab = nil
        text = ""
    }

    /// The search button: opens search on the tab shown, and while it is open does as Cancel.
    mutating func toggle(on tab: LibraryTab) {
        if isOpen {
            cancel()
        } else {
            open(on: tab)
        }
    }

    /// A tab shown other than the one searched, which only a screen pushed over the Library
    /// screen can bring about (a new setlist saved from the Songs tab), ends the search.
    mutating func follow(_ shown: LibraryTab) {
        if let tab, tab != shown { cancel() }
    }

    /// The VoiceOver escape cancels an open search first; true when it did, so that only an
    /// escape with search closed closes the library.
    mutating func takeEscape() -> Bool {
        guard isOpen else { return false }
        cancel()
        return true
    }

    /// Whether the list scrolls to its top on going from `previous` to this search: when the text
    /// of a search that stays open changes, emptied too, so that the first row found shows under
    /// the field. Opening search and ending it leave the list where it is (8.2).
    func scrollsListToTop(after previous: LibrarySearch) -> Bool {
        isOpen && previous.isOpen && text != previous.text
    }

    /// The search button stands in the title row on a tab with something to search, and while
    /// search is open, on a tab emptied meanwhile too, so that it can be closed there.
    func offersButton(onEmptyTab: Bool) -> Bool {
        isOpen || !onEmptyTab
    }

    /// Whether the Songs tab lists the song.
    func finds(_ song: Song) -> Bool {
        song.matches(search: text)
    }

    /// Whether the Setlists tab lists the setlist.
    func finds(_ setlist: Setlist) -> Bool {
        setlist.matches(search: text)
    }
}
