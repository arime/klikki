import Foundation

/// Which row a library list scrolls to as it appears (8, 8.2, 8.3, 9.3): the song just saved in
/// a song editor pushed from the list, whose row is then marked briefly, or else the marked
/// song, which the caller passes only the first time the list appears.
enum ListScroll: Equatable {
    case saved(UUID)
    case loaded(UUID)

    /// `rows` are the list's songs before the search. A saved song the list does not show, as
    /// the search does not find it, scrolls nowhere: the list stays as it was.
    static func target(saved: UUID?, loaded: UUID?, rows: [Song], search: String) -> ListScroll? {
        func isShown(_ id: UUID) -> Bool {
            rows.contains { $0.id == id && $0.matches(search: search) }
        }
        if let saved { return isShown(saved) ? .saved(saved) : nil }
        if let loaded, isShown(loaded) { return .loaded(loaded) }
        return nil
    }
}
