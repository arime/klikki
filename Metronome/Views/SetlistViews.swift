import SwiftUI

/// The Setlists tab's list (9.1): every setlist the search finds, in the chosen order, in a
/// card under the tabs, which scroll with it. Tapping one opens it.
struct SetlistsTab<Tabs: View, NoMatches: View>: View {
    @Environment(MetronomeModel.self) private var model
    let search: LibrarySearch
    /// Room below the last row for the +.
    let bottomMargin: CGFloat
    /// The Library screen's tabs, or their empty place while search is open, at the top of the
    /// list.
    let tabs: Tabs
    /// What stands under them when the search finds no setlist.
    let noMatches: NoMatches
    /// Each change scrolls the list to its top (`LibraryCard.topScroll`).
    let topScroll: Int
    let open: (UUID) -> Void

    /// The setlist a swipe asked to delete, while the confirmation is shown.
    @State private var deleting: Setlist?

    var body: some View {
        let shown = model.orderedSetlists.filter(search.finds)
        LibraryCard(data: shown, bottomMargin: bottomMargin, topScroll: topScroll, header: { tabs }) { setlist in
            row(setlist)
        }
        .scrollDismissesKeyboard(.immediately)
        .overlay {
            if shown.isEmpty { noMatches }
        }
        // As with Delete setlist in a setlist's menu, deleting is confirmed first.
        .alert("Delete “\(deleting?.name ?? "")”?", isPresented: isPresented($deleting), presenting: deleting) { setlist in
            Button("Delete", role: .destructive) { model.deleteSetlist(setlist.id) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Its songs stay in the library.")
        }
    }

    /// The name, the song count under it and a ›. The setlist the loaded song came from is
    /// amber, so the user sees where they are.
    private func row(_ setlist: Setlist) -> some View {
        let holdsLoaded = model.loadedSongID != nil && model.loadedFromSetlistID == setlist.id
        let count = setlist.songIDs.count
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(setlist.name)
                    .textStyle(.rowName)
                    .foregroundStyle(holdsLoaded ? Theme.amber : Theme.dialWhite)
                    .lineLimit(1)
                Text(LibraryAccessibility.songCount(count))
                    .textStyle(.rowDetail)
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .textStyle(.rowChevron)
                .foregroundStyle(Theme.mutedDim)
        }
        .frame(height: 72)
        .contentShape(Rectangle())
        .rowTap { open(setlist.id) }
        .accessibilityLabel(LibraryAccessibility.setlistLabel(name: setlist.name, count: count, hasLoaded: holdsLoaded))
        // A shortcut to Delete in the setlist's own menu.
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button("Delete") { deleting = setlist }
                .tint(Theme.red)
        }
    }
}
