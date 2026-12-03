import SwiftUI

/// The Library screen (8.1, 8.2, 9.1), the root of the library's sheet: the title and the search
/// and sort buttons, fixed; under it, the Songs and Setlists tabs, scrolling with the shown tab's
/// list in a card, and while search is open the search field and Cancel, fixed in the tabs' place
/// over the list; and the round +.
struct LibraryScreen: View {
    @Environment(MetronomeModel.self) private var model
    @Environment(\.librarySideMargin) private var margin
    @Binding var tab: LibraryTab
    @Binding var path: [LibraryRoute]
    let close: () -> Void

    /// Closed and empty each time the library opens; open on the tab shown, with its text,
    /// until Cancel, also while a screen is pushed over this one or the tab is emptied.
    @State private var search = LibrarySearch()
    @FocusState private var searchFocused: Bool
    @AccessibilityFocusState private var searchVoiceOverFocused: Bool
    /// Set as search opens and taken by the field once it is shown, so that the focus moves to
    /// it then and not again.
    @State private var focusesField = false
    /// Counts the times the shown list is scrolled to its top as the search's text changes.
    @State private var topScroll = 0
    /// The song whose Delete is being confirmed.
    @State private var deleting: Song?
    /// The Songs tab's order as it was when the list appeared or an order was chosen, so
    /// that a song played meanwhile keeps its place (8.6). Nil until then.
    @State private var keptOrder: [UUID]?
    /// The Songs tab scrolls to the loaded song once, when it first appears, not each time a
    /// search brings it back.
    @State private var hasScrolledToLoaded = false
    /// The song a pushed song editor saved, to scroll to as the list comes back, when the
    /// search shows it (8.2).
    @State private var savedScroll: ListScroll?
    /// The saved song's row, marked until it fades.
    @State private var savedRow: UUID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The + stands 60 pt tall, 14 pt above the bottom of the safe area or 16 pt above the
    /// screen's edge; the last row scrolls clear of the tallest of the two.
    private static let addButtonRoom: CGFloat = 60 + 14 + 16

    /// The top row's distance from the top of the sheet, clear of its grabber; a setlist's
    /// view's header stands at the same height (8.1, 8.3).
    static let topRowGap: CGFloat = 24

    /// Of the 24 pt between the top row and the tabs, the part that stays below the top row,
    /// so that rows scrolled up are cut clear of its buttons; the rest scrolls with the tabs.
    /// A setlist's view keeps the same below its top row (8.3).
    static let topRowClearance: CGFloat = 12

    private var isEmpty: Bool {
        switch tab {
        case .songs: model.library.songs.isEmpty
        case .setlists: model.library.setlists.isEmpty
        }
    }

    var body: some View {
        GeometryReader { proxy in
            VStack(spacing: 0) {
                topRow
                    .padding(.top, Self.topRowGap)
                    .padding(.bottom, Self.topRowClearance)
                    .padding(.horizontal, margin)
                // Only the top row stays in place: the tabs scroll with the list, above its card.
                // Each tab's list is its own, so a switch shows the other tab from its top. The
                // search field stands fixed over it all, in the tabs' place at the list's top.
                ZStack(alignment: .top) {
                    if isEmpty {
                        VStack(spacing: 0) {
                            tabs
                            emptyState
                        }
                    } else {
                        switch tab {
                        case .songs: songs
                        case .setlists: setlists
                        }
                    }
                    if let placeholder = search.placeholder {
                        searchStrip(placeholder)
                            .transition(.opacity)
                            // Read in the tabs' place, before the list (13).
                            .accessibilitySortPriority(1)
                    }
                }
                .accessibilityElement(children: .contain)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .overlay(alignment: .bottomTrailing) {
                if !isEmpty {
                    LibraryAddButton(name: tab == .songs ? "New song" : "New setlist", action: add)
                        .padding(.trailing, 24)
                        .padding(.bottom, proxy.safeAreaInsets.bottom > 0 ? 14 : 16)
                }
            }
        }
        .background(Theme.ink)
        // The VoiceOver escape cancels an open search, and otherwise closes the library, as the
        // sheet's own escape does.
        .accessibilityAction(.escape) {
            searchFocused = false
            let cancelled = withAnimation(searchFade) { search.takeEscape() }
            if !cancelled { close() }
        }
        // The search covers only the tab it was opened on; a pushed screen that brings another
        // tab back ends it (8.2).
        .onChange(of: tab) {
            searchFocused = false
            search.follow(tab)
        }
        // Typing shows the list from its top, the first row found under the field (8.2).
        .onChange(of: search) { previous, current in
            if current.scrollsListToTop(after: previous) { topScroll += 1 }
        }
        // Back from a song editor's Save (8.2). Taken here, as the Songs tab's list is not
        // shown on the Setlists tab or while the tab is empty.
        .onAppear {
            guard let saved = model.takeSavedSong(), tab == .songs else { return }
            savedScroll = ListScroll.target(saved: saved, loaded: nil, rows: orderedSongs, search: search.text)
        }
        .fadingSavedRow($savedRow)
        .alert("Delete “\(deleting?.name ?? "")”?", isPresented: isPresented($deleting), presenting: deleting) { song in
            Button("Delete", role: .destructive) { model.deleteSong(song.id) }
            Button("Cancel", role: .cancel) {}
        } message: { song in
            if let message = deleteMessage(for: song) {
                Text(message)
            }
        }
    }

    /// The title row (8.1): `Library`, the search button and the sort button, also while search
    /// is open.
    private var topRow: some View {
        HStack(spacing: 0) {
            Text("Library")
                .textStyle(.largeTitle)
                .foregroundStyle(Theme.dialWhite)
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            // A tab without a list has no search button, as it has no list to search.
            if search.offersButton(onEmptyTab: isEmpty) {
                SearchButton(tab: tab, isSelected: search.isOpen, action: toggleSearch)
                    .padding(.trailing, 8)
            }
            SortButton(tab: tab, isEnabled: !isEmpty)
        }
        .frame(height: 40)
    }

    /// The tabs, 24 pt below the top row: at the top of the list, which starts as far below them
    /// (`tabsOverList`), or over the message that stands in the list's place (8.1). While search
    /// is open their place stays, empty, under the search field, so that nothing moves.
    private var tabs: some View {
        ZStack {
            if !search.isOpen {
                LibraryTabPicker(selected: $tab)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: Self.tabsHeight)
        .padding(.top, Self.tabsGap - Self.topRowClearance)
        .padding(.horizontal, margin)
    }

    /// The search field and Cancel, fixed under the top row where the tabs stand with the list
    /// at its top, on ink that hides the rows scrolling under it, down to 12 pt below them (8.1).
    private func searchStrip(_ placeholder: String) -> some View {
        searchRow(placeholder)
            .frame(height: Self.tabsHeight)
            .padding(.top, Self.tabsGap - Self.topRowClearance)
            .padding(.bottom, Self.topRowClearance)
            .padding(.horizontal, margin)
            .background(Theme.ink)
            .contentShape(Rectangle())
    }

    private func searchRow(_ placeholder: String) -> some View {
        HStack(spacing: 14) {
            SearchField(
                text: $search.text,
                name: placeholder,
                height: Self.tabsHeight,
                focus: $searchFocused,
                voiceOverFocus: $searchVoiceOverFocused
            )
            Button(action: cancelSearch) {
                Text("Cancel")
                    .textStyle(.textButton)
                    .foregroundStyle(Theme.amber)
                    .lineLimit(1)
                    .fixedSize()
                    .frame(height: Self.tabsHeight)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        // The field takes the keyboard and VoiceOver's focus as search opens, once it is shown.
        .onAppear {
            guard focusesField else { return }
            focusesField = false
            searchFocused = true
            searchVoiceOverFocused = true
        }
    }

    /// The tabs as the first, scrolling part of a list.
    private var tabsOverList: some View {
        tabs.padding(.bottom, Self.tabsGap)
    }

    /// The tabs' height, which the search field and Cancel keep in their place.
    private static let tabsHeight: CGFloat = 44

    /// The room above the tabs, to the top row, and below them, to the card.
    private static let tabsGap: CGFloat = 24

    /// No matches, under the tabs' place at the top of the list, which stays (8.2).
    private var noMatches: some View {
        EmptyListMessage(title: "No matches") { EmptyView() }
            .padding(.top, Self.tabsGap - Self.topRowClearance + Self.tabsHeight)
            .allowsHitTesting(false)
    }

    /// The tabs and the search field cross-fade; with Reduce Motion they swap at once.
    private var searchFade: Animation? {
        reduceMotion ? nil : .easeInOut(duration: 0.2)
    }

    /// The search button: opens search on the tab shown, or, while it is open, cancels it.
    private func toggleSearch() {
        searchFocused = false
        focusesField = !search.isOpen
        withAnimation(searchFade) { search.toggle(on: tab) }
    }

    /// Empties the text, puts the keyboard away and brings the tabs back (8.2).
    private func cancelSearch() {
        searchFocused = false
        focusesField = false
        withAnimation(searchFade) { search.cancel() }
    }

    /// New song on the Songs tab, New setlist on the Setlists tab; either ends the search, so
    /// that coming back shows the tabs (8.2, 9.1).
    private func add() {
        if search.isOpen { cancelSearch() }
        switch tab {
        case .songs:
            path.append(.newSong)
        case .setlists:
            path.append(.newSetlist(startingWith: []))
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        switch tab {
        case .songs:
            EmptyListMessage(title: "No songs yet") {
                PillButton(text: "New song", action: add)
            }
        case .setlists:
            EmptyListMessage(title: "No setlists yet") {
                PillButton(text: "New setlist", action: add)
            }
        }
    }

    // MARK: - Songs

    private var orderedSongs: [Song] {
        let live = model.orderedSongs
        return keptOrder.map { Library.songs(live, keptIn: $0) } ?? live
    }

    private var songs: some View {
        let shown = orderedSongs.filter(search.finds)
        return ScrollViewReader { proxy in
            LibraryCard(
                data: shown, bottomMargin: Self.addButtonRoom, rowsPadThemselves: true, highlighted: savedRow,
                topScroll: topScroll, header: { tabsOverList }
            ) { song in
                songRow(song)
            }
            .scrollDismissesKeyboard(.immediately)
            .overlay {
                if shown.isEmpty { noMatches }
            }
            // The library opens where the user is: with the marked row in view. Without an
            // anchor the list moves only as far as it must. Back from a song editor's Save, the
            // saved song's row is brought into view and marked instead.
            .onAppear {
                if savedScroll != nil {
                    showSavedSong(proxy)
                    return
                }
                guard !hasScrolledToLoaded else { return }
                hasScrolledToLoaded = true
                let marked = shown.first { model.marksLoaded($0.id, inSetlist: nil) }
                if case .loaded(let id)? = ListScroll.target(saved: nil, loaded: marked?.id, rows: shown, search: "") {
                    proxy.scrollTo(id)
                }
            }
            .onChange(of: savedScroll) { showSavedSong(proxy) }
        }
        // The order is taken as the list appears and when another is chosen.
        .onAppear(perform: keepOrder)
        .onChange(of: model.songOrder) { keepOrder() }
    }

    private func keepOrder() {
        keptOrder = model.orderedSongs.map(\.id)
    }

    private func showSavedSong(_ proxy: ScrollViewProxy) {
        guard case .saved(let id)? = savedScroll else { return }
        savedScroll = nil
        hasScrolledToLoaded = true
        savedRow = id
        proxy.scrollRowIntoView(id, reduceMotion: reduceMotion)
    }

    /// The text takes a tap, which loads the song; the ⋯ opens the row menu, a button of its
    /// own (8.2, 13). On the marked row the eject before the ⋯, a button of its own too,
    /// unloads the song. A hold anywhere on the row opens the same menu with the whole row,
    /// text and buttons, lifted: on part of the row alone, iOS 26 would hide the rest of it
    /// meanwhile.
    private func songRow(_ song: Song) -> some View {
        // Marked only when loaded on its own (8.2).
        let isLoaded = model.marksLoaded(song.id, inSetlist: nil)
        return HStack(spacing: 12) {
            SongRowContent(song: song, isLoaded: isLoaded)
                .padding(.leading, libraryCardInset)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .rowTap {
                    model.loadSong(song.id, from: nil)
                    close()
                }
                .accessibilityLabel(song.spokenDescription + (isLoaded ? ", loaded" : ""))
            HStack(spacing: 8) {
                if isLoaded { UnloadRowButton() }
                SongMoreButton(song: song) { rowMenu(for: song) }
            }
            .padding(.trailing, libraryCardInset)
        }
        .frame(height: 72)
        .contentShape(.contextMenuPreview, Rectangle())
        .contextMenu { rowMenu(for: song) }
        // A shortcut to the row menu's Delete (8.2).
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button("Delete") { deleting = song }
                .tint(Theme.red)
        }
    }

    /// The row menu (8.4).
    @ViewBuilder
    private func rowMenu(for song: Song) -> some View {
        // Edit holds the name too, so there is no separate Rename.
        Button {
            editSong(song)
        } label: {
            Label("Edit", systemImage: "pencil")
        }
        Menu {
            let candidates = model.library.setlistsByRecency
            ForEach(candidates) { candidate in
                let isIncluded = candidate.songIDs.contains(song.id)
                // Unticking takes the song out at once, with no Undo: ticking puts it back,
                // at the end (8.5).
                Button {
                    model.setSong(song.id, inSetlist: candidate.id, included: !isIncluded)
                } label: {
                    if isIncluded {
                        Label(candidate.name, systemImage: "checkmark")
                    } else {
                        Text(candidate.name)
                    }
                }
            }
            if !candidates.isEmpty { Divider() }
            Button {
                path.append(.newSetlist(startingWith: [song.id]))
            } label: {
                Label("New setlist", systemImage: "plus")
            }
        } label: {
            Label("Add to setlist", systemImage: "text.badge.plus")
        }
        Button {
            path.append(.duplicateSong(song.id))
        } label: {
            Label("Duplicate", systemImage: "plus.square.on.square")
        }
        Divider()
        Button(role: .destructive) {
            deleting = song
        } label: {
            Label("Delete", systemImage: "trash")
        }
    }

    private func editSong(_ song: Song) {
        path.append(.editSong(song.id))
    }

    private func deleteMessage(for song: Song) -> String? {
        let count = model.library.setlistCount(containing: song.id)
        switch count {
        case 0: return nil
        case 1: return "It will also be removed from 1 setlist."
        default: return "It will also be removed from \(count) setlists."
        }
    }

    // MARK: - Setlists

    private var setlists: some View {
        SetlistsTab(
            search: search, bottomMargin: Self.addButtonRoom, tabs: tabsOverList, noMatches: noMatches,
            topScroll: topScroll
        ) { id in
            // Opening a setlist here counts as using it (9.1).
            model.selectFilter(id)
            path.append(.setlist(id))
        }
    }
}

/// The Songs and Setlists tabs (8.1): a 44 pt pill whose selected half is a surface selected
/// segment. Switching does not slide.
struct LibraryTabPicker: View {
    @Binding var selected: LibraryTab

    var body: some View {
        HStack(spacing: 4) {
            segment("Songs", .songs)
            segment("Setlists", .setlists)
        }
        .padding(4)
        .frame(height: 44)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
    }

    private func segment(_ title: String, _ tab: LibraryTab) -> some View {
        let isSelected = tab == selected
        return Button {
            selected = tab
        } label: {
            Text(title)
                .textStyle(isSelected ? .tabSelected : .tab)
                .foregroundStyle(isSelected ? Theme.dialWhite : Theme.muted)
                .lineLimit(1)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    isSelected ? Theme.surfaceSelected : Color.clear,
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )
                // The segment is 36 pt tall inside the pill; the touch area is the pill's 44 pt.
                .contentShape(Rectangle().inset(by: -4))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// A 40 pt round button on surface in the Library screen's top row and a setlist's view's
/// header (8.1, 8.3), taking touches over 44 pt.
struct RoundButtonLabel: View {
    let symbol: String
    let size: CGFloat

    var body: some View {
        Image(systemName: symbol)
            .textStyle(.iconButton, size: size)
            .foregroundStyle(Theme.dialWhite)
            .frame(width: 40, height: 40)
            .background(Theme.surface, in: Circle())
            .contentShape(Circle().inset(by: -2))
    }
}

/// Opens the search, which takes the tabs' place, and while it is open, selected, cancels it
/// (8.1, 8.2).
struct SearchButton: View {
    let tab: LibraryTab
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "magnifyingglass")
                .textStyle(.iconButton)
                .foregroundStyle(Theme.dialWhite)
                .frame(width: 40, height: 40)
                .background(isSelected ? Theme.surfaceSelected : Theme.surface, in: Circle())
                .contentShape(Circle().inset(by: -2))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(LibraryAccessibility.searchLabel(for: tab))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Opens the shown tab's sort menu (8.6); dimmed and doing nothing on an empty tab.
struct SortButton: View {
    @Environment(MetronomeModel.self) private var model
    let tab: LibraryTab
    let isEnabled: Bool

    var body: some View {
        @Bindable var model = model
        Menu {
            switch tab {
            case .songs: SortMenuSection(order: $model.songOrder)
            case .setlists: SortMenuSection(order: $model.setlistOrder)
            }
        } label: {
            RoundButtonLabel(symbol: "arrow.up.arrow.down", size: 20)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.4)
        .accessibilityLabel(LibraryAccessibility.sortLabel(for: tab))
    }
}

/// The round ‹ at the left of a setlist's view's header, which goes back to the Setlists tab
/// (8.3).
struct RoundBackButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            RoundButtonLabel(symbol: "chevron.left", size: 18)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(LibraryAccessibility.backLabel(name: nil))
    }
}

/// The round amber + over the list (8.2): New song or New setlist.
struct LibraryAddButton: View {
    /// `New song` or `New setlist`.
    let name: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "plus")
                .textStyle(.addButtonSymbol)
                .foregroundStyle(Theme.ink)
                .frame(width: 60, height: 60)
                .background(Theme.amber, in: Circle())
                .shadow(color: Theme.amber.opacity(Theme.steadyGlow), radius: 14)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
    }
}
