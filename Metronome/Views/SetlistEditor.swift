import SwiftUI

/// The setlist editor (9.2), New setlist and Edit setlist: the name, the numbered songs with
/// drag handles and the Add songs row. Its changes are held in a draft and written by Save.
struct SetlistEditor: View {
    @Environment(MetronomeModel.self) private var model
    @Environment(\.librarySideMargin) private var margin

    /// Goes back to the screen below, dropping the changes.
    let back: () -> Void
    /// Shows a setlist just made in the editor's place.
    let showMade: (UUID) -> Void

    @State private var draft: SetlistDraft
    /// True while the Add songs screen is pushed over the editor.
    @State private var isAddingSongs = false
    /// The name field takes the focus once, as New setlist opens.
    @State private var hasOpened = false
    @FocusState private var isNameFocused: Bool
    /// The row being dragged by its handle, until it has settled in its new place.
    @State private var dragged: HandleDrag?
    /// The start of a handle drag that was ended before the finger let go, by a change to the
    /// list; the rest of that touch moves nothing.
    @State private var droppedDragStart: CGPoint?
    /// Scrolls the list while the held row is near its top or bottom edge.
    @State private var edgeScroller = EditorEdgeScroller()
    /// The song whose handle is held; nil again when the drag ends or is cancelled.
    @GestureState private var heldHandle: UUID?
    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverRunning
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(draft: SetlistDraft, back: @escaping () -> Void, showMade: @escaping (UUID) -> Void) {
        _draft = State(initialValue: draft)
        self.back = back
        self.showMade = showMade
    }

    /// `Library` for New setlist; none for Edit setlist, which goes back to the setlist's view and
    /// shows the chevron alone (8.1).
    static func backName(for draft: SetlistDraft) -> String? {
        draft.original == nil ? "Library" : nil
    }

    static func title(for draft: SetlistDraft) -> String {
        draft.isNew ? "New setlist" : "Edit setlist"
    }

    private var songs: [Song] {
        draft.songIDs.compactMap { model.library.song(id: $0) }
    }

    var body: some View {
        VStack(spacing: 0) {
            LibraryTopRow(leading: .back(name: Self.backName(for: draft), action: back), title: Self.title(for: draft)) {
                TopRowAction(title: "Save", accessibilityLabel: "Save", isReady: draft.canSave, action: save)
            }
            list
        }
        .background(Theme.ink)
        // A row held by its handle counts too, so that dragging it down at the list's top moves
        // it rather than the sheet.
        .libraryHasUnsavedChanges(draft.hasChanges || dragged != nil)
        .onAppear(perform: open)
        // Only a song deleted from the library drops out of the list (9.2). A row held then is
        // put back first, as the places it was moving between change.
        .onChange(of: model.library.songs.map(\.id)) { _, ids in
            let alive = Set(ids)
            if draft.songIDs.contains(where: { !alive.contains($0) }) { dropDrag() }
            draft.keep(only: alive)
        }
        .onChange(of: draft.name) { _, name in
            if name.count > Library.maxNameLength { draft.name = String(name.prefix(Library.maxNameLength)) }
        }
        .navigationDestination(isPresented: $isAddingSongs) {
            AddSongsScreen(excluded: draft.songIDs, backName: AddSongsScreen.backName(overEditor: true)) {
                draft.append($0)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    /// New setlist opens with the cursor in the name.
    private func open() {
        guard !hasOpened else { return }
        hasOpened = true
        if draft.isNew { isNameFocused = true }
    }

    private func save() {
        isNameFocused = false
        guard let id = model.saveSetlist(draft) else { return }
        if draft.isNew { showMade(id) } else { back() }
    }

    private func addSongs() {
        isNameFocused = false
        isAddingSongs = true
    }

    // MARK: - The list

    /// One list, so that everything below the top row scrolls under it.
    ///
    /// A list in edit mode would draw its own drag handles and delete buttons, not the editor's
    /// (9.2); a list not in edit mode lifts a row held anywhere. So the handle moves its row
    /// itself: the row follows the finger over the others, which make way for it, and settles
    /// into the nearest place when let go. The new order goes into the draft then, once. Held near
    /// the list's top or bottom edge, the row stays under the finger while the list scrolls.
    ///
    /// The songs' card is one row of the list, drawn once around its song rows, so that a row
    /// moved, removed or added moves inside the card and never takes the card's corners along.
    /// VoiceOver, with no handle to drag, gets the system's move instead, which needs the songs
    /// as rows of the list, each drawing its piece of the card.
    private var list: some View {
        let songs = songs
        return List {
            nameSection
                .plainEditorRow(margin: margin, top: 28)
            if !songs.isEmpty {
                SectionLabel(text: "SONGS", variant: .editor)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .plainEditorRow(margin: margin, top: 28, bottom: 10)
                if isVoiceOverRunning {
                    ForEach(Array(songs.enumerated()), id: \.element.id) { index, song in
                        songRow(song, number: index + 1)
                            .libraryCardRow(CardPosition(index: index, count: songs.count))
                    }
                    .onMove { draft.move(fromOffsets: $0, toOffset: $1) }
                } else {
                    songCard(songs)
                        .plainEditorRow(margin: margin)
                }
            }
            AddSongsRow(action: addSongs)
                .plainEditorRow(margin: margin, top: songs.isEmpty ? 28 : 10, bottom: 28)
        }
        .libraryCardList()
        .scrollDismissesKeyboard(.immediately)
        // A cancelled drag never reaches onEnded: the held handle going away while the row is
        // still held puts it back, leaving the draft as it was.
        .onChange(of: heldHandle) { _, held in
            guard held == nil else { return }
            droppedDragStart = nil
            guard let drag = dragged, !drag.isReleased else { return }
            model.playRowDragHaptic(.cancelled)
            withAnimation(reduceMotion ? nil : Self.settleAnimation) { endDrag() }
        }
        .onDisappear { edgeScroller.stop() }
    }

    private var nameSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: "SETLIST NAME", variant: .editor)
                .frame(maxWidth: .infinity, alignment: .leading)
            TextField(
                "Setlist name",
                text: $draft.name,
                prompt: Text("Setlist name").textStyle(.nameFieldPrompt).foregroundStyle(Theme.mutedDim)
            )
            .textStyle(.nameField)
            .foregroundStyle(Theme.dialWhite)
            .tint(Theme.amber)
            // Names are often not words; a correction would be applied when Save ends editing.
            .autocorrectionDisabled()
            .submitLabel(.done)
            .focused($isNameFocused)
            .padding(.horizontal, 18)
            .frame(height: 56)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            .putsKeyboardAwayOnTapOutside(isFocused: isNameFocused)
            .accessibilityLabel("Setlist name")
        }
    }

    /// The songs in a card (8): its surface and corners around the rows, and a divider below every
    /// row but the last. The row held by its handle is drawn on surface raised where the finger
    /// has taken it, over the others and grown past the card's sides, lifted with a shadow; the
    /// others, cut to the card's corners, are drawn in the places they make way to, numbered by
    /// them.
    private func songCard(_ songs: [Song]) -> some View {
        let count = songs.count
        let held = dragged.flatMap { $0.startIndex < count && songs[$0.startIndex].id == $0.id ? $0 : nil }
        let place = held.map {
            EditorDrag.place(from: $0.startIndex, travel: $0.travel, rowHeight: Self.rowHeight, count: count)
        }
        return VStack(spacing: 0) {
            ForEach(Array(songs.enumerated()), id: \.element.id) { index, song in
                let isHeld = held?.id == song.id
                let shown = held.flatMap { drag in
                    place.map { EditorDrag.shownIndex(of: index, from: drag.startIndex, to: $0) }
                } ?? index
                let offset = isHeld ? heldOffset(held, count: count) : CGFloat(shown - index) * Self.rowHeight
                songRow(song, number: shown + 1)
                    // The number changes at once rather than fading between two.
                    .transaction(value: shown) { $0.animation = nil }
                    .padding(.horizontal, libraryCardInset)
                    .background(isHeld ? Theme.surfaceRaised : Color.clear)
                    .overlay(alignment: .bottom) {
                        if !CardPosition(index: shown, count: count).isLast {
                            Theme.line
                                .frame(height: 1)
                                .padding(.horizontal, libraryCardInset)
                        }
                    }
                    // Each row is cut to the card's corners where it is drawn, rather than the
                    // card being cut as a whole, so that the held row can grow past the card and
                    // its shadow fall outside it.
                    .heldRowLift(isHeld && held?.isReleased == false) {
                        RoundedRectangle(cornerRadius: libraryCardCornerRadius, style: .continuous)
                            .frame(height: CGFloat(count) * Self.rowHeight)
                            .offset(y: -(CGFloat(index) * Self.rowHeight + offset))
                    }
                    .offset(y: offset)
                    // The rows making way slide; the held row follows the finger as it is, so its
                    // value stays put while it is held.
                    .animation(reduceMotion ? nil : Self.makeWayAnimation, value: isHeld ? -1 : shown)
                    // The held row passes over the rows making way for it.
                    .zIndex(isHeld ? 1 : 0)
            }
        }
        // Drawn as a view rather than as background(_:in:), which would also round the held
        // row's surface raised to the card's corners.
        .background {
            RoundedRectangle(cornerRadius: libraryCardCornerRadius, style: .continuous).fill(Theme.surface)
        }
        .background(EditorEdgeScrollerAnchor(scroller: edgeScroller))
    }

    /// The held row's offset from its own place: where it settles once let go, else the finger's.
    private func heldOffset(_ drag: HandleDrag?, count: Int) -> CGFloat {
        guard let drag else { return 0 }
        return drag.settleOffset
            ?? EditorDrag.offset(from: drag.startIndex, travel: drag.travel, rowHeight: Self.rowHeight, count: count)
    }

    /// The number, the song, the Remove button and the drag handle. A tap on the text does
    /// nothing. Remove is also among the text's VoiceOver actions, as the row's swipe was.
    private func songRow(_ song: Song, number: Int) -> some View {
        HStack(spacing: 12) {
            SongRowContent(song: song, number: SetlistNumber.text(number), isLoaded: false)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(song.spokenDescription)
                .accessibilityAction(named: "Remove") { remove(song.id) }
            // The button's touches end 4 pt past its circle, where the handle's begin.
            HStack(spacing: 4) {
                RemoveSongButton(song: song) { remove(song.id) }
                dragHandle(song)
            }
        }
        .frame(height: 72)
    }

    /// The ≡ at the row's trailing end, centred in its 44 pt touch area, which reaches past the
    /// row's end into the card's inset so the ≡ keeps its place and its lines stand about 15 pt
    /// after the Remove button's circle.
    private func dragHandle(_ song: Song) -> some View {
        Image(systemName: "line.3.horizontal")
            .textStyle(.dragHandle)
            .foregroundStyle(Theme.muted)
            .frame(width: 44, height: 72)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .global)
                    .updating($heldHandle) { _, held, _ in held = song.id }
                    .onChanged { drag(song.id, $0) }
                    .onEnded { letGo(song.id, $0) }
            )
            .accessibilityHidden(true)
            .padding(.trailing, -Self.handleOverhang)
    }

    /// How far the handle's touch area reaches past the row's end: half of what the 44 pt area
    /// leaves around the ≡'s 27 pt image.
    private static let handleOverhang: CGFloat = 8.5

    /// A drag by a row's handle: where it started, the row's place then, and how far the finger
    /// has gone since.
    private struct HandleDrag {
        /// Tells this drag from a later one of the same row.
        let token = UUID()
        let id: UUID
        let startLocation: CGPoint
        let startIndex: Int
        var fingerTravel: CGFloat = 0
        /// How far the list has scrolled by itself since the drag began (negative: up).
        var scrolled: CGFloat = 0
        /// How far down the list the row has been taken: by the finger, and by the list
        /// scrolling under a finger held near its edge.
        var travel: CGFloat { fingerTravel + scrolled }
        /// True once the finger has let go.
        var isReleased = false
        /// Where the row is settling, once let go.
        var settleOffset: CGFloat?
    }

    /// Moves the held row with the finger. A drag with a new start is a new drag: one still
    /// settling is written at once, and one that was never ended is dropped.
    private func drag(_ id: UUID, _ value: DragGesture.Value) {
        guard value.startLocation != droppedDragStart else { return }
        if let current = dragged, current.id != id || current.startLocation != value.startLocation {
            if current.isReleased {
                write(current)
            } else {
                model.playRowDragHaptic(.cancelled)
                endDrag()
            }
        }
        if dragged == nil {
            guard let index = draft.songIDs.firstIndex(of: id) else { return }
            dragged = HandleDrag(id: id, startLocation: value.startLocation, startIndex: index)
            edgeScroller.start(speed: edgeScrollSpeed) { dragged?.scrolled += $0 }
            model.playRowDragHaptic(.lifted)
        }
        dragged?.fingerTravel = value.translation.height
    }

    /// How fast the list scrolls under the held row, from the card's top and the list's visible
    /// part, in the window's space: only while the row is held and can still go that way.
    private func edgeScrollSpeed(cardTop: CGFloat, visibleTop: CGFloat, visibleBottom: CGFloat) -> CGFloat {
        guard let drag = dragged, !drag.isReleased else { return 0 }
        let count = draft.songIDs.count
        let offset = EditorDrag.offset(from: drag.startIndex, travel: drag.travel, rowHeight: Self.rowHeight, count: count)
        let ownTop = CGFloat(drag.startIndex) * Self.rowHeight
        return EditorDrag.scrollSpeed(
            rowTop: cardTop + ownTop + offset, rowHeight: Self.rowHeight,
            visibleTop: visibleTop, visibleBottom: visibleBottom,
            canGoUp: ownTop + offset > 0,
            canGoDown: ownTop + offset < CGFloat(count - 1) * Self.rowHeight
        )
    }

    /// Ends the drag where it is, with nothing written and the list no longer scrolling.
    private func endDrag() {
        edgeScroller.stop()
        dragged = nil
    }

    /// Settles the row into the place nearest the finger, then writes the order.
    private func letGo(_ id: UUID, _ value: DragGesture.Value) {
        drag(id, value)
        guard var drag = dragged, drag.startLocation == value.startLocation, !drag.isReleased else { return }
        model.playRowDragHaptic(.dropped)
        edgeScroller.stop()
        drag.isReleased = true
        dragged = drag
        guard !reduceMotion else { return write(drag) }
        let target = EditorDrag.settleOffset(
            from: drag.startIndex, travel: drag.travel, rowHeight: Self.rowHeight, count: draft.songIDs.count
        )
        withAnimation(Self.settleAnimation) {
            dragged?.settleOffset = target
        } completion: {
            write(drag)
        }
    }

    /// Writes the order shown for `drag` into the draft, once, and ends it. The rows are then
    /// drawn in their new places with nothing to animate.
    private func write(_ drag: HandleDrag) {
        guard dragged?.token == drag.token else { return }
        let count = draft.songIDs.count
        let place = EditorDrag.place(from: drag.startIndex, travel: drag.travel, rowHeight: Self.rowHeight, count: count)
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            if place != drag.startIndex, draft.songIDs.indices.contains(drag.startIndex),
               draft.songIDs[drag.startIndex] == drag.id {
                draft.move(fromOffsets: [drag.startIndex], toOffset: EditorDrag.destination(from: drag.startIndex, to: place))
            }
            endDrag()
        }
    }

    /// Ends a drag before the list changes under it: one let go is written, one still held is put
    /// back, and the rest of its touch moves nothing.
    private func dropDrag() {
        guard let drag = dragged else { return }
        if drag.isReleased { return write(drag) }
        model.playRowDragHaptic(.cancelled)
        droppedDragStart = drag.startLocation
        endDrag()
    }

    private func remove(_ id: UUID) {
        dropDrag()
        draft.remove(id)
    }

    private static let rowHeight: CGFloat = 72
    private static let makeWayAnimation = Animation.easeOut(duration: 0.15)
    private static let settleAnimation = Animation.easeOut(duration: 0.18)
}

/// The amber Add songs row under the editor's songs (9.2), which opens Add songs.
private struct AddSongsRow: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: "plus")
                    .textStyle(.actionRowSymbol)
                    .foregroundStyle(Theme.amber)
                Text("Add songs")
                    .textStyle(.actionRowLabel)
                    .foregroundStyle(Theme.amber)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .textStyle(.rowChevron)
                    .foregroundStyle(Theme.mutedDim)
            }
            .padding(.horizontal, 18)
            .frame(height: 60)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Add songs")
    }
}

/// The Remove button of a setlist editor row (9.2): a solid red 24 pt circle with a white −,
/// centred in a 36 pt frame and taking touches over 44 pt, which takes the song out of the
/// editor's list.
private struct RemoveSongButton: View {
    let song: Song
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "minus")
                .textStyle(.removeSymbol)
                .foregroundStyle(Theme.dialWhite)
                .frame(width: 24, height: 24)
                .background(Theme.red, in: Circle())
                .frame(width: 36, height: 36)
                .contentShape(Circle().inset(by: -4))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(LibraryAccessibility.removeLabel(for: song.name))
    }
}

/// A pushed screen's action at the right of its top row (8.1): amber when it can be used,
/// muted dim and doing nothing otherwise, taking touches over 44 × 44 pt.
struct TopRowAction: View {
    let title: String
    let accessibilityLabel: String
    let isReady: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .textStyle(.textButton)
                .foregroundStyle(isReady ? Theme.amber : Theme.mutedDim)
                .lineLimit(1)
                .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isReady)
        .accessibilityLabel(accessibilityLabel)
    }
}

/// The Add songs screen (9.3): the library's songs not in the list it adds to, A–Z, with round
/// ticks, and the New song row at the end; Add puts the ticked ones at the end of that list: the
/// editor's, or, opened from a setlist's view, the setlist's own.
struct AddSongsScreen: View {
    @Environment(MetronomeModel.self) private var model
    @Environment(\.librarySideMargin) private var margin
    @Environment(\.dismiss) private var dismiss

    /// The songs in the list added to so far.
    let excluded: [UUID]
    /// The back button's name; nil for the ‹ alone.
    let backName: String?
    let add: ([UUID]) -> Void

    /// `Setlist` over the setlist editor; none over a setlist's view, which the back button does
    /// not name (8.1).
    static func backName(overEditor: Bool) -> String? {
        overEditor ? "Setlist" : nil
    }

    /// Kept while a search hides a ticked song and while New song is pushed; never a song
    /// deleted from the library.
    @State private var ticks = AddSongsTicks()
    /// Empty each time the screen opens; kept while New song is pushed.
    @State private var query = ""
    /// True while the New song editor is pushed over the screen.
    @State private var isMakingSong = false
    /// The song New song saved, to scroll to as the screen comes back, when the search shows it.
    @State private var savedScroll: ListScroll?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// `Add` with nothing ticked, `Add (2)` otherwise.
    static func addTitle(count: Int) -> String {
        count == 0 ? "Add" : "Add (\(count))"
    }

    /// "Add 2 songs", "Add 1 song", or "Add" with nothing ticked (13).
    static func addAccessibilityLabel(count: Int) -> String {
        switch count {
        case 0: "Add"
        case 1: "Add 1 song"
        default: "Add \(count) songs"
        }
    }

    private var candidates: [UUID] {
        AddSongsTicks.candidates(sortedSongs: model.library.sortedSongs, excluded: excluded)
    }

    var body: some View {
        let count = ticks.count
        let candidates = candidates
        VStack(spacing: 0) {
            LibraryTopRow(leading: .back(name: backName, action: { dismiss() }), title: "Add songs") {
                TopRowAction(
                    title: Self.addTitle(count: count),
                    accessibilityLabel: Self.addAccessibilityLabel(count: count),
                    isReady: count > 0,
                    action: { addTicked(from: candidates) }
                )
            }
            if candidates.isEmpty {
                // No search field: the New song row alone, the message centred below it.
                NewSongRow(action: makeSong)
                    .padding(.top, 28)
                    .padding(.horizontal, margin)
                EmptyListMessage(title: "No songs to add") { EmptyView() }
            } else {
                SearchField(text: $query, name: "Search songs")
                    .padding(.top, 28)
                    .padding(.horizontal, margin)
                let shown = candidates.compactMap(model.library.song(id:)).filter { $0.matches(search: query) }
                if shown.isEmpty {
                    NewSongRow(action: makeSong)
                        .padding(.top, 22)
                        .padding(.horizontal, margin)
                    EmptyListMessage(title: "No matches") { EmptyView() }
                } else {
                    list(shown)
                        .padding(.top, 22)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Theme.ink)
        .libraryHasUnsavedChanges(count > 0)
        // A ticked song deleted on another device drops out of the ticks and the count.
        .onChange(of: model.library.songs.map(\.id)) { _, ids in
            ticks.keep(only: Set(ids))
        }
        // Back from New song's Save, the list scrolls to the song's row, ticked (9.3).
        .onAppear {
            guard let saved = model.takeSavedSong() else { return }
            let rows = self.candidates.compactMap(model.library.song(id:))
            savedScroll = ListScroll.target(saved: saved, loaded: nil, rows: rows, search: query)
        }
        // A song saved there comes back ticked, the earlier ticks and the search text kept.
        .navigationDestination(isPresented: $isMakingSong) {
            SongEditor(purpose: .new, presentation: .pushed(backName: "Add songs"), created: { ticks.created($0) })
                .toolbar(.hidden, for: .navigationBar)
        }
    }

    /// The songs found, then the New song row as the card's last row.
    private func list(_ shown: [Song]) -> some View {
        let count = shown.count + 1
        return ScrollViewReader { proxy in
            List {
                ForEach(Array(shown.enumerated()), id: \.element.id) { index, song in
                    row(song)
                        .libraryCardRow(CardPosition(index: index, count: count))
                }
                NewSongRow.Content(action: makeSong)
                    .libraryCardRow(CardPosition(index: count - 1, count: count))
            }
            .libraryCardList()
            .scrollDismissesKeyboard(.immediately)
            .onAppear { showSavedSong(proxy) }
            .onChange(of: savedScroll) { showSavedSong(proxy) }
        }
    }

    private func showSavedSong(_ proxy: ScrollViewProxy) {
        guard case .saved(let id)? = savedScroll else { return }
        savedScroll = nil
        proxy.scrollRowIntoView(id, reduceMotion: reduceMotion)
    }

    private func row(_ song: Song) -> some View {
        let isTicked = ticks.ticked.contains(song.id)
        return HStack(spacing: 12) {
            SongRowContent(song: song, isLoaded: false)
            SelectionTick(isOn: isTicked)
        }
        .frame(height: 72)
        .contentShape(Rectangle())
        .rowTap { ticks.toggle(song.id) }
        .accessibilityLabel(song.spokenDescription)
        .accessibilityAddTraits(isTicked ? .isSelected : [])
    }

    private func makeSong() {
        isMakingSong = true
    }

    /// The ticked songs, in this screen's A–Z order, the hidden ones included.
    private func addTicked(from candidates: [UUID]) {
        add(ticks.added(from: candidates))
        dismiss()
    }
}

/// The Add songs screen's last row (9.3): an amber + and `New song`, with no tick. Alone, it is
/// a card of its own; `Content` is the row inside the list's card.
private struct NewSongRow: View {
    let action: () -> Void

    var body: some View {
        Content(action: action)
            .padding(.horizontal, libraryCardInset)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: libraryCardCornerRadius, style: .continuous))
    }

    struct Content: View {
        let action: () -> Void

        var body: some View {
            Button(action: action) {
                HStack(spacing: 12) {
                    Image(systemName: "plus")
                        .textStyle(.actionRowSymbol)
                        .foregroundStyle(Theme.amber)
                    Text("New song")
                        .textStyle(.actionRowLabel)
                        .foregroundStyle(Theme.amber)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: 72)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("New song")
        }
    }
}

/// The round tick at the end of a row on the Add songs screen (9.3): 26 pt, filled amber with
/// an ink check when ticked, an empty muted dim ring when not.
struct SelectionTick: View {
    let isOn: Bool

    var body: some View {
        ZStack {
            if isOn {
                Circle().fill(Theme.amber)
                Image(systemName: "checkmark")
                    .textStyle(.pickCheckmark)
                    .foregroundStyle(Theme.ink)
            } else {
                Circle().strokeBorder(Theme.mutedDim, lineWidth: 1.5)
            }
        }
        .frame(width: 26, height: 26)
        .accessibilityHidden(true)
    }
}

private extension View {
    /// A row of the editor's list that is not a card's: no background or divider, between the
    /// side margins.
    func plainEditorRow(margin: CGFloat, top: CGFloat = 0, bottom: CGFloat = 0) -> some View {
        listRowInsets(EdgeInsets(top: top, leading: margin, bottom: bottom, trailing: margin))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .moveDisabled(true)
    }
}
