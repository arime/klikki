import SwiftUI

extension EnvironmentValues {
    /// The library's side margin (8): 24 pt, or 16 pt on screens narrower than 360 pt.
    @Entry var librarySideMargin: CGFloat = Theme.sideMargin
}

/// Where a row sits in its card: the first row has the card's top corners, the last its bottom
/// corners and no divider below it.
struct CardPosition: Equatable {
    let isFirst: Bool
    let isLast: Bool

    init(index: Int, count: Int) {
        isFirst = index == 0
        isLast = index == count - 1
    }
}

/// A list in a surface card (8), every row placed by its position, under a header that
/// scrolls with it on the ink, outside the card.
struct LibraryCard<Data: RandomAccessCollection, Header: View, Row: View>: View where Data.Element: Identifiable {
    let data: Data
    /// Room below the last row, so that it scrolls clear of what stands over the list's bottom.
    var bottomMargin: CGFloat = 0
    /// True for rows that pad themselves to the card's 18 pt insets, so that a row lifted by a
    /// hold spans the card's width with its room.
    var rowsPadThemselves = false
    /// The row of a song just saved in a song editor pushed from the list, on surface raised
    /// until it fades (8.2).
    var highlighted: Data.Element.ID? = nil
    /// Each change scrolls the list to its top at once: on the Library screen, as the search's
    /// text changes, so that the first row found shows under the field (8.2).
    var topScroll = 0
    /// Laid out as it is, full width, with no card, divider or row background of its own.
    @ViewBuilder let header: () -> Header
    @ViewBuilder let row: (Data.Element) -> Row

    private static var headerID: String { "header" }

    var body: some View {
        let items = Array(data)
        ScrollViewReader { proxy in
            List {
                header()
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .id(Self.headerID)
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    row(item)
                        .libraryCardRow(
                            CardPosition(index: index, count: items.count),
                            padsItself: rowsPadThemselves,
                            isRaised: item.id == highlighted
                        )
                }
            }
            .libraryCardList(bottomMargin: bottomMargin)
            .onChange(of: topScroll) {
                proxy.scrollTo(Self.headerID, anchor: .top)
            }
        }
    }
}

extension ScrollViewProxy {
    /// Brings a row into view, moving the list only as far as it must; without animating under
    /// Reduce Motion.
    func scrollRowIntoView(_ id: UUID, reduceMotion: Bool) {
        if reduceMotion {
            scrollTo(id)
        } else {
            withAnimation(.easeInOut(duration: 0.35)) { scrollTo(id) }
        }
    }
}

/// See fadingSavedRow(_:).
private struct FadingSavedRow: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var row: UUID?

    func body(content: Content) -> some View {
        content.task(id: row) {
            guard row != nil else { return }
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.6)) { row = nil }
        }
    }
}

/// The card's corners: a card's radius.
let libraryCardCornerRadius = Theme.cardRadius
/// The space inside the card at its sides, where the dividers stop too.
let libraryCardInset: CGFloat = 18

/// See libraryCardRow(_:).
private struct LibraryCardRow: ViewModifier {
    @Environment(\.librarySideMargin) private var margin
    let position: CardPosition
    let padsItself: Bool
    let isRaised: Bool

    func body(content: Content) -> some View {
        let inset = padsItself ? 0 : libraryCardInset
        return content
            .listRowInsets(EdgeInsets(top: 0, leading: margin + inset, bottom: 0, trailing: margin + inset))
            .listRowBackground(
                UnevenRoundedRectangle(
                    topLeadingRadius: position.isFirst ? libraryCardCornerRadius : 0,
                    bottomLeadingRadius: position.isLast ? libraryCardCornerRadius : 0,
                    bottomTrailingRadius: position.isLast ? libraryCardCornerRadius : 0,
                    topTrailingRadius: position.isFirst ? libraryCardCornerRadius : 0,
                    style: .continuous
                )
                .fill(isRaised ? Theme.surfaceRaised : Theme.surface)
                .padding(.horizontal, margin)
            )
            .listRowSeparator(.hidden, edges: .top)
            .listRowSeparator(position.isLast ? .hidden : .visible, edges: .bottom)
            .listRowSeparatorTint(Theme.line)
            // The dividers run between the card's insets: left to the system they would start
            // at the row's text and end at the list's layout margin.
            .alignmentGuide(.listRowSeparatorLeading) { _ in libraryCardInset - inset }
            .alignmentGuide(.listRowSeparatorTrailing) { $0.width - (libraryCardInset - inset) }
    }
}

/// See libraryCardList(bottomMargin:).
private struct LibraryCardList: ViewModifier {
    let bottomMargin: CGFloat

    func body(content: Content) -> some View {
        content
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .environment(\.defaultMinListRowHeight, 0)
            // An inset rather than a content margin, so that scrolling a row into view, as the
            // library does for the marked row as it opens (8), brings it clear of the + too.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Color.clear.frame(height: bottomMargin).allowsHitTesting(false)
            }
    }
}

extension View {
    /// A row in a library card: the card's insets, its surface behind the row with the card's
    /// corners on the first and last rows, and a divider below every row but the last. A row
    /// that pads itself gets the card's width and pads its own parts by `libraryCardInset`. A
    /// raised row, one being moved by its handle, is on surface raised.
    func libraryCardRow(_ position: CardPosition, padsItself: Bool = false, isRaised: Bool = false) -> some View {
        modifier(LibraryCardRow(position: position, padsItself: padsItself, isRaised: isRaised))
    }

    /// A plain list on the library's ink, whose rows are a card's.
    func libraryCardList(bottomMargin: CGFloat = 0) -> some View {
        modifier(LibraryCardList(bottomMargin: bottomMargin))
    }

    /// Lets a saved song's marked row go after about a second, fading it unless Reduce Motion
    /// is on (8.2).
    func fadingSavedRow(_ row: Binding<UUID?>) -> some View {
        modifier(FadingSavedRow(row: row))
    }
}

/// The ⋯ at the end of a Songs tab row (8.2): a 36 pt circle that opens the row menu and takes
/// touches over 44 pt. A button of its own, apart from the row's text, to VoiceOver too.
struct SongMoreButton<Items: View>: View {
    let song: Song
    @ViewBuilder let items: Items

    var body: some View {
        Menu {
            items
        } label: {
            Image(systemName: "ellipsis")
                .textStyle(.cardMenuSymbol)
                .foregroundStyle(Theme.dialWhite)
                .frame(width: 36, height: 36)
                .background(Theme.surfaceRaised, in: Circle())
                .contentShape(Circle().inset(by: -4))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(LibraryAccessibility.moreLabel(for: song.name))
    }
}

/// The eject on the loaded song's row (8.2, 8.3): a 36 pt circle as the ⋯'s that unloads the
/// song, as Unload in the header menu does (7.6), and takes touches over 44 pt. The library
/// stays open. A button of its own, apart from the row's text, to VoiceOver too.
struct UnloadRowButton: View {
    @Environment(MetronomeModel.self) private var model

    var body: some View {
        Button {
            model.unloadSong()
        } label: {
            UnloadRowButtonFace()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(LibraryAccessibility.unloadLabel)
    }
}

/// What the eject on the loaded song's row looks like, drawn alone for a held row.
struct UnloadRowButtonFace: View {
    var body: some View {
        Image(systemName: "eject")
            .textStyle(.rowButtonSymbol)
            .foregroundStyle(Theme.dialWhite)
            .frame(width: 36, height: 36)
            .background(Theme.surfaceRaised, in: Circle())
            .contentShape(Circle().inset(by: -4))
    }
}
