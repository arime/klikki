import SwiftUI

/// A setlist's view, for playing from it (8.3): the numbered songs in the setlist's order.
/// Tapping a row loads the song from this setlist and closes the library; holding a row and
/// dragging it moves it, saved at once; a swipe offers Remove, with Undo. The header's pills
/// enter stage mode and open the editor (9.2); everything else is done in the setlist's menu.
struct SetlistView: View {
    @Environment(MetronomeModel.self) private var model
    @Environment(\.librarySideMargin) private var margin

    let setlistID: UUID
    let back: () -> Void
    /// Opens Edit setlist.
    let edit: () -> Void
    /// Opens the Add songs screen over this view, adding to the setlist itself.
    let addSongs: () -> Void
    /// Shows the setlist's copy in this view's place.
    let showCopy: (UUID) -> Void
    /// Closes the library.
    let close: () -> Void

    /// The last song taken out, while it can still be put back (8.5).
    @State private var removal: MetronomeModel.SetlistRemoval?
    @State private var isDeleteShown = false
    /// The list scrolls to the loaded song once, as it first appears.
    @State private var hasScrolledToLoaded = false
    /// The row held and dragged, until it has settled in its new place.
    @State private var dragged: HeldRow?
    /// Scrolls the list while the held row is near its top or bottom edge.
    @State private var edgeScroller = EditorEdgeScroller()
    /// The list's top, in the window's space, where the held row is drawn from.
    @State private var listTop: CGFloat = 0
    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverRunning
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var setlist: Setlist? {
        model.library.setlist(id: setlistID)
    }

    private var songs: [Song] {
        model.library.songs(inSetlist: setlistID)
    }

    /// The large title's height, as laid out: one line or two.
    @State private var titleHeight: CGFloat = 0
    /// True while the list has scrolled its large title wholly under the top row.
    @State private var isTitleScrolledAway = false

    /// The name shows small in the top row while the large title has scrolled away; an empty
    /// setlist's large title stays.
    private var showsSmallTitle: Bool {
        isTitleScrolledAway && !songs.isEmpty
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            if songs.isEmpty {
                // Nothing scrolls: the large title stays, above the message.
                largeTitle
                    .padding(.top, Self.headerGap)
                    .padding(.horizontal, margin)
                EmptyListMessage(title: "No songs in this setlist") {
                    PillButton(text: "Add songs", action: addSongs)
                }
            } else {
                // Only the top row stays in place: the large title and the pills scroll with the
                // list, above its card.
                list
                    .padding(.top, LibraryScreen.topRowClearance)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Theme.ink)
        .overlay(alignment: .bottom) {
            if let removal {
                UndoBar(text: removal.text) {
                    model.undo(removal)
                    self.removal = nil
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.2), value: removal)
        // The offer to undo goes away by itself, and when the view is left.
        .task(id: removal) {
            guard removal != nil else { return }
            try? await Task.sleep(for: .seconds(6))
            if !Task.isCancelled { removal = nil }
        }
        .onDisappear { removal = nil }
        .alert("Delete “\(setlist?.name ?? "")”?", isPresented: $isDeleteShown) {
            // Deleting takes this view away, back to the Setlists tab.
            Button("Delete", role: .destructive) { model.deleteSetlist(setlistID) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Its songs stay in the library.")
        }
    }

    /// Set as the Library screen's top row and, like it, fixed above the list, which is cut 12 pt
    /// below it (8.3): the round back button, the round ⋯ and, between them, the name once the
    /// large title has scrolled away, fading in and out.
    private var header: some View {
        HStack(spacing: 12) {
            RoundBackButton(action: back)
            // Shrunk to as small as 17 pt for a long name, then cut.
            nameText
                .lineLimit(1)
                .minimumScaleFactor(17.0 / 30)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .opacity(showsSmallTitle ? 1 : 0)
                // Read only while shown, so that the name is read once.
                .accessibilityHidden(!showsSmallTitle)
                .animation(reduceMotion ? nil : Self.titleFade, value: showsSmallTitle)
            SetlistMenu(
                canEnterStageMode: model.canEnterStageMode(setlistID: setlistID),
                stageMode: enterStageMode,
                edit: openEditor,
                duplicate: {
                    if let copy = model.duplicateSetlist(setlistID) { showCopy(copy) }
                },
                delete: { isDeleteShown = true }
            )
        }
        // Laid out as tall as the round buttons, as the Library screen's top row, so the
        // buttons do not move between the two screens; the name, centred against them,
        // reaches a little above and below.
        .frame(height: 40)
        .padding(.top, LibraryScreen.topRowGap)
        .padding(.horizontal, margin)
    }

    /// The setlist's name in the Library title's type (8.1, 8.3), cut at the end.
    private var nameText: some View {
        Text(setlist?.name ?? "")
            .textStyle(.largeTitle)
            .foregroundStyle(Theme.dialWhite)
            .truncationMode(.tail)
            .accessibilityAddTraits(.isHeader)
    }

    /// The name on its own row under the top row, from the content's left edge as the Library
    /// title, over the whole width, on up to two lines (8.3). Hidden from VoiceOver while the
    /// small title is the one shown.
    private var largeTitle: some View {
        nameText
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { titleHeight = $0 }
            .accessibilityHidden(showsSmallTitle)
    }

    /// The large title as the first, scrolling part of the list: 14 pt below the top row, of
    /// which the 12 pt the top row keeps below it stay in place.
    private var titleRow: some View {
        largeTitle
            .padding(.top, Self.headerGap - LibraryScreen.topRowClearance)
            .padding(.horizontal, margin)
    }

    /// The large title's bottom edge from the top of the list's content.
    private var titleBottom: CGFloat {
        titleHeight == 0 ? 0 : Self.headerGap - LibraryScreen.topRowClearance + titleHeight
    }

    /// The pills row, 14 pt below the large title, from the card's left edge (8.3): `Stage` and
    /// `Edit`, doing what Stage mode and Edit in the setlist's menu do. Scrolls with the list
    /// after the large title, its 20 pt to the card included; an empty setlist has none.
    private var actions: some View {
        HStack(spacing: 8) {
            LibraryPill(
                text: "Stage", symbol: SetlistMenu.stageModeSymbol,
                label: LibraryAccessibility.stagePillLabel, action: enterStageMode
            )
            .disabled(!model.canEnterStageMode(setlistID: setlistID))
            LibraryPill(
                text: "Edit", symbol: SetlistMenu.editSymbol,
                label: LibraryAccessibility.editPillLabel, action: openEditor
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .padding(.top, Self.headerGap)
        .padding(.bottom, Self.listGap)
        .padding(.horizontal, margin)
    }

    /// Closes the library and opens stage mode for this setlist (9.4).
    private func enterStageMode() {
        model.enterStageMode(setlistID: setlistID)
        close()
    }

    /// Opens Edit setlist (9.2), taking the offer to undo away (8.5).
    private func openEditor() {
        removal = nil
        edit()
    }

    /// The songs as rows of one list, each drawing its piece of the card, so that each keeps its
    /// own swipe.
    ///
    /// A row held and then dragged is moved as in the editor (9.2), by the list's own hold: the
    /// card stays where it is, with its corners at its ends, and the held row is drawn over the
    /// list on surface raised where the finger has taken it, grown past the card's sides and
    /// lifted with a shadow; a light tap marks its lift and a softer one its drop. Each other place
    /// shows the row that makes way into it, sliding in from the place it was shown at before,
    /// so the rows seem to slide out of the held row's way. The order is saved when the row
    /// settles. VoiceOver gets the system's move instead, as in the editor.
    private var list: some View {
        let songs = songs
        let count = songs.count
        let titleBottom = titleBottom
        let held = dragged.flatMap { $0.startIndex < count && songs[$0.startIndex].id == $0.id ? $0 : nil }
        let place = held.map {
            EditorDrag.place(from: $0.startIndex, travel: $0.travel, rowHeight: Self.rowHeight, count: count)
        }
        return ScrollViewReader { proxy in
            List {
                // The large title and the pills, a section of their own above the songs', so that
                // neither a hold nor VoiceOver's move takes them for a song or puts a song above
                // them.
                Section {
                    titleRow
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    actions
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
                Section {
                    ForEach(Array(songs.enumerated()), id: \.element.id) { index, song in
                        songRow(song, number: index + 1) {
                            slotContent(index, songs: songs, held: held, place: place)
                        }
                        .libraryCardRow(CardPosition(index: index, count: count))
                    }
                    .onMove(perform: isVoiceOverRunning ? { move(fromOffsets: $0, toOffset: $1) } : nil)
                }
            }
            .libraryCardList(bottomMargin: removal == nil ? 0 : Self.undoBarRoom)
            .gesture(
                ListHoldDrag(
                    isEnabled: !isVoiceOverRunning && count > 1, section: Self.songsSection,
                    began: hold, moved: drag, ended: letGo
                )
            )
            .overlay(alignment: .top) { heldRow(held, place: place, count: count) }
            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { listTop = $0 }
            // The name shows small once the large title has scrolled wholly under the top row.
            .onScrollGeometryChange(for: Bool.self) { geometry in
                SetlistTitle.showsSmallTitle(
                    scrolled: geometry.contentOffset.y + geometry.contentInsets.top, titleBottom: titleBottom
                )
            } action: { _, isAway in
                isTitleScrolledAway = isAway
            }
            .onChange(of: songs.map(\.id)) { dropDrag() }
            .onDisappear { edgeScroller.stop() }
            // The library opens where the user is: with the marked row in view, moving the
            // list only as far as it must.
            .onAppear {
                guard !hasScrolledToLoaded else { return }
                hasScrolledToLoaded = true
                let marked = songs.first { model.marksLoaded($0.id, inSetlist: setlistID) }
                if case .loaded(let id)? = ListScroll.target(saved: nil, loaded: marked?.id, rows: songs, search: "") {
                    proxy.scrollTo(id)
                }
            }
        }
    }

    /// The Undo bar is 50 pt tall and 12 pt above the bottom of the safe area.
    private static let undoBarRoom: CGFloat = 50 + 12 + 12

    /// The row of `song`, its tap, VoiceOver label and swipe, showing `content`: the song itself,
    /// or while a row is held, the song shown at this place. The row has no menu (8.3). On the
    /// marked row the eject at its end, a button of its own over the row rather than in it, so
    /// that its tap does not load the song and VoiceOver reaches it after the row; while a row
    /// is held the eject is drawn with the song's text instead, moving with it.
    private func songRow(_ song: Song, number: Int, @ViewBuilder content: () -> some View) -> some View {
        let isLoaded = model.marksLoaded(song.id, inSetlist: setlistID)
        return content()
            .frame(maxWidth: .infinity)
            .frame(height: Self.rowHeight)
            // A row making way slides within its place, so that it seems to come from the next.
            .clipped()
            .contentShape(Rectangle())
            .background(EditorEdgeScrollerAnchor(scroller: edgeScroller))
            .rowTap {
                model.loadSong(song.id, from: setlistID)
                close()
            }
            .accessibilityLabel(song.spokenDescription + (isLoaded ? ", loaded" : ""))
            .overlay(alignment: .trailing) {
                if isLoaded, dragged == nil { UnloadRowButton() }
            }
            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                // Red, as Delete's; the system draws the title white.
                Button("Remove") {
                    removal = model.removeSong(song.id, fromSetlist: setlistID)
                }
                .tint(Theme.red)
            }
    }

    /// The song's number, name and details and, for the marked song, room for the eject at the
    /// end, 12 pt after the text: the eject itself while `showsEject`, for a row that is held or
    /// making way, else left empty under the button that `songRow` lays over it.
    private func rowText(_ song: Song, number: Int, showsEject: Bool) -> some View {
        let isLoaded = model.marksLoaded(song.id, inSetlist: setlistID)
        return HStack(spacing: 12) {
            SongRowContent(song: song, number: SetlistNumber.text(number), isLoaded: isLoaded)
            if isLoaded {
                UnloadRowButtonFace()
                    .opacity(showsEject ? 1 : 0)
                    .accessibilityHidden(true)
            }
        }
    }

    /// What the row at `slot` shows: its own song, or while a row is held, the song shown at that
    /// place, numbered by it. The held row's place is left empty, the held row being drawn over
    /// the list. A row making way slides in from where it was shown before.
    private func slotContent(_ slot: Int, songs: [Song], held: HeldRow?, place: Int?) -> some View {
        var index: Int? = slot
        if let held, let place {
            let shown = EditorDrag.rowShown(at: slot, from: held.startIndex, to: place)
            index = shown == held.startIndex ? nil : shown
        }
        let side = held.flatMap { drag in index.map { EditorDrag.entrySide(of: $0, at: slot, from: drag.startIndex) } } ?? 0
        return ZStack {
            if let index {
                rowText(songs[index], number: slot + 1, showsEject: held != nil)
                    .id(songs[index].id)
                    .transition(
                        .asymmetric(
                            insertion: reduceMotion ? .identity : .offset(y: CGFloat(side) * Self.rowHeight),
                            removal: .identity
                        )
                    )
            }
        }
        .animation(reduceMotion ? nil : Self.makeWayAnimation, value: place)
    }

    /// The held row, on surface raised where the finger has taken it, lifted over the list and
    /// cut at its edges, but for the gap above the card, where the shadow of a row held at the
    /// first place still falls: up to the pills wherever they have scrolled, and no higher than
    /// the list's top, under the fixed top row.
    @ViewBuilder
    private func heldRow(_ held: HeldRow?, place: Int?, count: Int) -> some View {
        if let held, let place, let song = model.library.song(id: held.id) {
            let offset = heldOffset(held, count: count)
            // How far down the card the row is drawn.
            let inCard = CGFloat(held.startIndex) * Self.rowHeight + offset
            // The card's top from the list's top, as the list has scrolled since the hold began.
            let cardTop = held.startTop - held.scrolled - CGFloat(held.startIndex) * Self.rowHeight - listTop
            rowText(song, number: place + 1, showsEject: true)
                .frame(height: Self.rowHeight)
                .padding(.horizontal, libraryCardInset)
                .background(Theme.surfaceRaised)
                .heldRowLift(!held.isReleased) {
                    RoundedRectangle(cornerRadius: libraryCardCornerRadius, style: .continuous)
                        .frame(height: CGFloat(count) * Self.rowHeight)
                        .offset(y: -inCard)
                }
                .padding(.horizontal, margin)
                .offset(y: held.startTop - held.scrolled + offset - listTop)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .mask { Rectangle().padding(.top, EditorDrag.reachTop(cardTop: cardTop, gap: Self.listGap)) }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    /// The held row's offset from its own place: where it settles once let go, else the finger's.
    private func heldOffset(_ drag: HeldRow, count: Int) -> CGFloat {
        drag.settleOffset
            ?? EditorDrag.offset(from: drag.startIndex, travel: drag.travel, rowHeight: Self.rowHeight, count: count)
    }

    // MARK: - Moving a row

    /// A row held and dragged: the row, its place and top when the hold began, and how far the
    /// finger has gone since.
    private struct HeldRow {
        /// Tells this drag from a later one of the same row.
        let token = UUID()
        let id: UUID
        let startIndex: Int
        /// The row's top and the finger's height as the hold began, in the window's space.
        let startTop: CGFloat
        let startFingerY: CGFloat
        var fingerTravel: CGFloat = 0
        /// How far the list has scrolled by itself since the hold began (negative: up).
        var scrolled: CGFloat = 0
        /// How far down the list the row has been taken: by the finger, and by the list
        /// scrolling under a finger held near its edge.
        var travel: CGFloat { fingerTravel + scrolled }
        /// True once the finger has let go.
        var isReleased = false
        /// Where the row is settling, once let go.
        var settleOffset: CGFloat?
    }

    /// Lifts the held row. One still settling from the last drag is written first.
    private func hold(_ row: ListHoldDrag.Row) {
        if let current = dragged { write(current) }
        guard songs.indices.contains(row.index) else { return }
        dragged = HeldRow(id: songs[row.index].id, startIndex: row.index, startTop: row.top, startFingerY: row.fingerY)
        edgeScroller.start(speed: edgeScrollSpeed) { dragged?.scrolled += $0 }
        model.playRowDragHaptic(.lifted)
    }

    private func drag(_ fingerY: CGFloat) {
        guard let drag = dragged, !drag.isReleased else { return }
        dragged?.fingerTravel = fingerY - drag.startFingerY
    }

    /// How fast the list scrolls under the held row, from the list's visible part, in the
    /// window's space: only while the row is held and can still go that way.
    private func edgeScrollSpeed(_: CGFloat, visibleTop: CGFloat, visibleBottom: CGFloat) -> CGFloat {
        guard let drag = dragged, !drag.isReleased else { return 0 }
        let count = songs.count
        let offset = EditorDrag.offset(from: drag.startIndex, travel: drag.travel, rowHeight: Self.rowHeight, count: count)
        let ownTop = CGFloat(drag.startIndex) * Self.rowHeight
        return EditorDrag.scrollSpeed(
            rowTop: drag.startTop - drag.scrolled + offset, rowHeight: Self.rowHeight,
            visibleTop: visibleTop, visibleBottom: visibleBottom,
            // Up, it goes on at the first place until the list is at its top, so the pills come
            // back into view; the scroller stops at the content's end.
            canGoUp: true,
            canGoDown: ownTop + offset < CGFloat(count - 1) * Self.rowHeight
        )
    }

    /// Settles the row into the place nearest the finger, then saves the order. A drag the
    /// system cancelled puts the row back.
    private func letGo(_ isLetGo: Bool) {
        guard var drag = dragged, !drag.isReleased else { return }
        edgeScroller.stop()
        guard isLetGo else {
            model.playRowDragHaptic(.cancelled)
            withAnimation(reduceMotion ? nil : Self.settleAnimation) { dragged = nil }
            return
        }
        model.playRowDragHaptic(.dropped)
        drag.isReleased = true
        dragged = drag
        guard !reduceMotion else { return write(drag) }
        let target = EditorDrag.settleOffset(
            from: drag.startIndex, travel: drag.travel, rowHeight: Self.rowHeight, count: songs.count
        )
        withAnimation(Self.settleAnimation) {
            dragged?.settleOffset = target
        } completion: {
            write(drag)
        }
    }

    /// Saves the order shown for `drag`, once, and ends it; the rows are then drawn in their new
    /// places with nothing to animate. A move takes the offer to undo away (8.5).
    private func write(_ drag: HeldRow) {
        guard dragged?.token == drag.token else { return }
        let songs = songs
        let place = EditorDrag.place(from: drag.startIndex, travel: drag.travel, rowHeight: Self.rowHeight, count: songs.count)
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            if place != drag.startIndex, songs.indices.contains(drag.startIndex), songs[drag.startIndex].id == drag.id {
                model.moveSong(drag.id, inSetlist: setlistID, to: place)
                removal = nil
            }
            edgeScroller.stop()
            dragged = nil
        }
    }

    /// Ends a drag before the list changes under it: one let go is saved, one still held is put
    /// back and the rest of its touch moves nothing.
    private func dropDrag() {
        guard let drag = dragged else { return }
        if drag.isReleased { return write(drag) }
        model.playRowDragHaptic(.cancelled)
        edgeScroller.stop()
        dragged = nil
    }

    /// The system's move, which VoiceOver offers for the rows.
    private func move(fromOffsets offsets: IndexSet, toOffset destination: Int) {
        guard offsets.count == 1, let start = offsets.first, songs.indices.contains(start) else { return }
        let place = destination > start ? destination - 1 : destination
        guard place != start else { return }
        model.moveSong(songs[start].id, inSetlist: setlistID, to: place)
        removal = nil
    }

    private static let rowHeight: CGFloat = 72
    /// The room between the top row's buttons and the large title, and between it and the pills.
    private static let headerGap: CGFloat = 14
    /// The small title's fade in and out of the top row.
    private static let titleFade = Animation.easeInOut(duration: 0.18)
    /// The room between the pills and the card.
    private static let listGap: CGFloat = 20
    /// The list's section of the songs, under the pills'.
    private static let songsSection = 1
    private static let makeWayAnimation = Animation.easeOut(duration: 0.15)
    private static let settleAnimation = Animation.easeOut(duration: 0.18)
}

/// The setlist's menu (8.3): what is done to the setlist as a whole.
struct SetlistMenu: View {
    /// False in an empty setlist and while playing: Stage mode is then dimmed.
    let canEnterStageMode: Bool
    let stageMode: () -> Void
    /// Opens Edit setlist.
    let edit: () -> Void
    let duplicate: () -> Void
    let delete: () -> Void

    /// Stage mode's symbol, here and on the view's `Stage` pill.
    static let stageModeSymbol = "music.mic"
    /// Edit's symbol, here and on the view's `Edit` pill.
    static let editSymbol = "pencil"

    var body: some View {
        Menu {
            Button(action: stageMode) {
                Label("Stage mode", systemImage: Self.stageModeSymbol)
            }
            .disabled(!canEnterStageMode)
            Divider()
            Button(action: edit) {
                Label("Edit", systemImage: Self.editSymbol)
            }
            Button(action: duplicate) {
                Label("Duplicate", systemImage: "plus.square.on.square")
            }
            Button(role: .destructive, action: delete) {
                Label("Delete", systemImage: "trash")
            }
        } label: {
            RoundButtonLabel(symbol: "ellipsis", size: 18)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("More for this setlist")
    }
}

/// Offers to take back the removal that just happened, at the bottom of a setlist's view (8.5).
struct UndoBar: View {
    let text: String
    let undo: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Text(text)
                .textStyle(.undoMessage)
                .foregroundStyle(Theme.dialWhite)
                .lineLimit(1)
            Spacer(minLength: 0)
            Button(action: undo) {
                Text("Undo")
                    .textStyle(.undoButton)
                    .foregroundStyle(Theme.amber)
                    .frame(height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .frame(height: 50)
        .background(Theme.surfaceRaised, in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous).strokeBorder(Theme.line, lineWidth: 1))
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
    }
}
