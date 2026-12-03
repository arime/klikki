import SwiftUI

/// The library (8): a sheet over the metronome screen, holding a navigation stack whose root is
/// the Library screen, with the other screens pushed over it. It is made afresh each time it
/// opens, so the tab, the search and the stack start afresh too.
struct LibraryView: View {
    @Environment(MetronomeModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    /// The screens pushed over the Library screen.
    @State private var path: [LibraryRoute]
    @State private var tab: LibraryTab
    /// True while a screen in the stack holds changes that closing would drop.
    @State private var hasUnsavedChanges = false

    /// Opens on `opening.tab` with `opening.path` already pushed, with no slide: the sheet brings
    /// the top screen up as it rises.
    init(opening: Opening) {
        _path = State(initialValue: opening.path)
        _tab = State(initialValue: opening.tab)
    }

    /// Each opening is its own, so the sheet is made afresh with it.
    struct Opening: Identifiable {
        let id = UUID()
        var tab: LibraryTab
        var path: [LibraryRoute]
    }

    /// Where the library opens (8, "Where it opens"): on the Songs tab; in the view of the
    /// setlist the loaded song came from; or, asked to start a setlist with a song, in the New
    /// setlist editor holding it. Taken as the library opens, which also forgets a song saved
    /// before it last closed, so that it is not scrolled to.
    static func opening(in model: MetronomeModel, newSetlistWith songID: UUID?) -> Opening {
        _ = model.takeSavedSong()
        #if DEBUG
        if let scene = ScreenshotScene.current?.libraryOpening(in: model) {
            return Opening(tab: scene.tab, path: scene.path)
        }
        #endif
        let path = LibraryRoute.opening(loadedFromSetlist: model.loadedFromSetlistID, newSetlistWith: songID)
        if case .setlist? = path.first { model.showLoadedSetlist() }
        return Opening(tab: LibraryTab.opening(under: path), path: path)
    }

    var body: some View {
        GeometryReader { proxy in
            NavigationStack(path: $path) {
                LibraryScreen(tab: $tab, path: $path, close: close)
                    .toolbar(.hidden, for: .navigationBar)
                    .navigationDestination(for: LibraryRoute.self) { route in
                        destination(route)
                            .toolbar(.hidden, for: .navigationBar)
                    }
            }
            .environment(\.librarySideMargin, MetronomeLayout.sideMargin(forWidth: proxy.size.width))
        }
        .onPreferenceChange(LibraryUnsavedChanges.self) { hasUnsavedChanges = $0 }
        // A swipe down would drop the changes, so it is held back; back and Save still work.
        .interactiveDismissDisabled(hasUnsavedChanges)
        // A setlist deleted, here or on another device, takes its view, its editor, Add songs
        // and what is over them away (8.3, 9.2).
        .onChange(of: model.library.setlists.map(\.id)) { _, ids in
            let kept = LibraryRoute.keeping(path, setlists: Set(ids))
            if kept != path { path = kept }
        }
        .background(Theme.ink.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Theme.ink)
        .preferredColorScheme(.dark)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    /// Closes the library, from whatever screen of it is shown: a song loaded or Stage mode.
    private func close() {
        dismiss()
    }

    @ViewBuilder
    private func destination(_ route: LibraryRoute) -> some View {
        switch route {
        case let .setlist(id):
            SetlistView(
                setlistID: id,
                back: goBack,
                edit: { path.append(.editSetlist(id)) },
                addSongs: { path.append(.addSongs(toSetlist: id)) },
                // The copy takes the setlist's place, so back goes to the Setlists tab.
                showCopy: { replaceTop(with: .setlist($0)) },
                close: close
            )
            // A copy takes the setlist's place in the stack, with its own rows and name.
            .id(id)
        case let .newSetlist(songIDs):
            setlistEditor(SetlistDraft(newWith: songIDs))
        case let .editSetlist(id):
            // A setlist deleted meanwhile takes its editor away (onChange above).
            if let setlist = model.library.setlist(id: id) {
                setlistEditor(SetlistDraft(editing: setlist))
            }
        case let .addSongs(id):
            // Add puts the ticked songs in the setlist at once, with no Save; a setlist deleted
            // meanwhile takes the screen away (onChange above).
            if let setlist = model.library.setlist(id: id) {
                AddSongsScreen(excluded: setlist.songIDs, backName: AddSongsScreen.backName(overEditor: false)) {
                    model.addSongs($0, toSetlist: id)
                }
            }
        case .newSong:
            SongEditor(purpose: .new, presentation: .pushed(backName: "Library"))
        case let .editSong(id):
            SongEditor(purpose: .edit(id), presentation: .pushed(backName: "Library"))
        case let .duplicateSong(id):
            SongEditor(purpose: .duplicate(id, fromMetronome: false), presentation: .pushed(backName: "Library"))
        }
    }

    /// The draft is taken once, as the editor first appears: the editor keeps its own.
    private func setlistEditor(_ draft: SetlistDraft) -> some View {
        SetlistEditor(draft: draft, back: goBack) { id in
            // The new setlist's view takes the editor's place, so back goes to the Setlists tab.
            tab = .setlists
            replaceTop(with: .setlist(id))
        }
    }

    private func goBack() {
        if !path.isEmpty { path.removeLast() }
    }

    /// Puts a screen in the place of the top one, with no slide.
    private func replaceTop(with route: LibraryRoute) {
        var routes = path
        guard !routes.isEmpty else { return }
        routes[routes.count - 1] = route
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { path = routes }
    }
}

/// A centred title for a list that has nothing in it, with the large button that fills it, if
/// any.
struct EmptyListMessage<Extra: View>: View {
    let title: String
    @ViewBuilder let extra: Extra

    var body: some View {
        VStack(spacing: 16) {
            Text(title)
                .textStyle(.emptyStateTitle)
                .foregroundStyle(Theme.dialWhite)
            extra
        }
        .padding(.horizontal, 44)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.bottom, 80)
    }
}

/// The large amber button in the middle of an empty list: 48 pt tall, with a + before its name.
struct PillButton: View {
    let text: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "plus").textStyle(.emptyStateSymbol)
                Text(text).textStyle(.emptyStateButton)
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 22)
            .frame(height: 48)
            .background(Theme.amber, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
