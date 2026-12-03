import SwiftUI
import UIKit

/// The library's two tabs (8).
enum LibraryTab {
    case songs, setlists

    /// The tab the library opens on under `routes`, the screens it opens with (8, "Where it
    /// opens"): Songs with none, so a song can be picked at once; otherwise Setlists, so that back
    /// from a setlist's view or the New setlist editor goes there.
    static func opening(under routes: [LibraryRoute]) -> LibraryTab {
        routes.isEmpty ? .songs : .setlists
    }
}

/// True while a screen of the library holds changes that closing it would drop: an editor's
/// unsaved changes or the Add songs screen's ticks. The library's sheet then cannot be swiped
/// down (8). Any screen in the stack counts, also one under the screen shown.
struct LibraryUnsavedChanges: PreferenceKey {
    static let defaultValue = false

    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

extension View {
    /// Reports whether this screen of the library holds changes that closing it would drop.
    func libraryHasUnsavedChanges(_ hasChanges: Bool) -> some View {
        preference(key: LibraryUnsavedChanges.self, value: hasChanges)
    }
}

/// A screen pushed over the Library screen (8).
enum LibraryRoute: Hashable {
    /// A setlist's view (8.3).
    case setlist(UUID)
    /// The New setlist editor holding these songs (9.2).
    case newSetlist(startingWith: [UUID])
    /// The Edit setlist editor (9.2).
    case editSetlist(UUID)
    /// The Add songs screen over a setlist's view, adding to the setlist itself (9.3).
    case addSongs(toSetlist: UUID)
    /// The New song editor, from the Songs tab (10.1).
    case newSong
    /// The Edit song editor, from a song's row menu on the Songs tab (10.2).
    case editSong(UUID)
    /// The Duplicate song editor, from a song's row menu on the Songs tab (10.4).
    case duplicateSong(UUID)

    /// The stack the library opens with (8, "Where it opens"): the Songs tab; the view of the
    /// setlist the loaded song was loaded from; or, from New setlist in the header menu, the
    /// New setlist editor holding the loaded song.
    static func opening(loadedFromSetlist setlistID: UUID?, newSetlistWith songID: UUID?) -> [LibraryRoute] {
        if let songID { return [.newSetlist(startingWith: [songID])] }
        if let setlistID { return [.setlist(setlistID)] }
        return []
    }

    /// The stack once setlists are deleted: the first screen of a setlist no longer among `alive`
    /// goes, and every screen over it (8.3, 9.2).
    static func keeping(_ path: [LibraryRoute], setlists alive: Set<UUID>) -> [LibraryRoute] {
        guard let gone = path.firstIndex(where: { route in
            switch route {
            case let .setlist(id), let .editSetlist(id), let .addSongs(id): !alive.contains(id)
            case .newSetlist, .newSong, .editSong, .duplicateSong: false
            }
        }) else { return path }
        return Array(path[..<gone])
    }
}

/// The top row of a pushed screen (8.1): the back button, or a × that closes, in a 104 pt slot
/// at the left; the title centred; and the screen's action in a 104 pt slot at the right.
struct LibraryTopRow<Trailing: View>: View {
    enum Leading {
        /// The ‹ with the name of the screen it goes back to, or the ‹ alone when nil.
        case back(name: String?, action: () -> Void)
        case close(action: () -> Void)
    }

    let leading: Leading
    let title: String
    @ViewBuilder let trailing: Trailing

    private static var slotWidth: CGFloat { 104 }

    var body: some View {
        HStack(spacing: 0) {
            leadingButton
                .frame(width: Self.slotWidth, alignment: .leading)
            Text(title)
                .textStyle(.navigationTitle)
                .foregroundStyle(Theme.dialWhite)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
            trailing
                .padding(.trailing, 8)
                .frame(width: Self.slotWidth, alignment: .trailing)
        }
        .frame(height: 44)
        .padding(.top, 12)
        .padding(.horizontal, 16)
    }

    @ViewBuilder
    private var leadingButton: some View {
        switch leading {
        case let .back(name, action):
            Button(action: action) {
                HStack(spacing: 2) {
                    Image(systemName: "chevron.left")
                        .textStyle(.backChevron)
                    if let name {
                        Text(name)
                            .textStyle(.backLabel)
                            .lineLimit(1)
                    }
                }
                .foregroundStyle(Theme.dialWhite)
                .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(LibraryAccessibility.backLabel(name: name))
        case let .close(action):
            Button(action: action) {
                Image(systemName: "xmark")
                    .textStyle(.iconButton)
                    .foregroundStyle(Theme.dialWhite)
                    .frame(width: 44, height: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close")
        }
    }
}

/// Every library screen draws its own top row, so the system navigation bar is hidden, and
/// with it the system turns off the swipe from the left edge that goes back. Being the
/// gesture's delegate turns it on again (8: the edge swipe goes back as the back button does);
/// it begins only where there is a screen to go back to, and not while a push or a pop is still
/// under way, which would leave the stack half changed. On the Library screen, the root of the
/// library's sheet, it does not begin.
extension UINavigationController: @retroactive UIGestureRecognizerDelegate {
    override open func viewDidLoad() {
        super.viewDidLoad()
        interactivePopGestureRecognizer?.delegate = self
    }

    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        viewControllers.count > 1 && transitionCoordinator == nil
    }
}
