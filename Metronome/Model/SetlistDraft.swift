import Foundation

/// The setlist editor's working copy (9.2): what New setlist or Edit setlist shows until Save.
/// It says what the editor changed against the setlist as it was when the editor opened, so Save
/// writes only that (5.1).
struct SetlistDraft: Equatable {
    /// The setlist as it was when the editor opened; nil for New setlist.
    let original: Setlist?
    var name: String
    private(set) var songIDs: [UUID]
    /// The original's songs that dropped out because they were deleted from the library. The
    /// editor did not take them out, so they are not removed: a deleted song keeps its membership,
    /// and one that comes back is in the setlist again (5.1).
    private var dropped: Set<UUID> = []
    /// The songs the editor opened with, less those deleted from the library since.
    private var openedSongIDs: [UUID]

    /// New setlist, with no name, holding the songs without repeats.
    init(newWith songIDs: [UUID] = []) {
        original = nil
        name = ""
        self.songIDs = []
        openedSongIDs = []
        append(songIDs)
        openedSongIDs = self.songIDs
    }

    /// Edit setlist, holding the setlist's name and songs.
    init(editing setlist: Setlist) {
        original = setlist
        name = setlist.name
        songIDs = setlist.songIDs
        openedSongIDs = setlist.songIDs
    }

    var isNew: Bool {
        original == nil
    }

    /// Moves the rows at `offsets` to before the row at `destination`, counted before the move,
    /// as a list's drag reports it.
    mutating func move(fromOffsets offsets: IndexSet, toOffset destination: Int) {
        let moving = offsets.filter(songIDs.indices.contains).map { songIDs[$0] }
        let before = offsets.filter { $0 < destination }.count
        for offset in offsets.sorted(by: >) where songIDs.indices.contains(offset) {
            songIDs.remove(at: offset)
        }
        let index = min(max(destination - before, 0), songIDs.count)
        songIDs.insert(contentsOf: moving, at: index)
    }

    mutating func remove(_ id: UUID) {
        songIDs.removeAll { $0 == id }
    }

    /// Appends those not in the list yet, in the given order.
    mutating func append(_ ids: [UUID]) {
        for id in ids where !songIDs.contains(id) {
            songIDs.append(id)
        }
    }

    /// Drops songs no longer in the library, without counting them as removed.
    mutating func keep(only alive: Set<UUID>) {
        for id in songIDs where !alive.contains(id) && original?.songIDs.contains(id) == true {
            dropped.insert(id)
        }
        songIDs.removeAll { !alive.contains($0) }
        openedSongIDs.removeAll { !alive.contains($0) }
    }

    /// The cleaned name when it differs from the original's (always for a new one); nil otherwise.
    var renamed: String? {
        guard let cleaned = Library.cleanName(name), cleaned != original?.name else { return nil }
        return cleaned
    }

    /// In the list's order, not in the original.
    var added: [UUID] {
        let originalIDs = Set(original?.songIDs ?? [])
        return songIDs.filter { !originalIDs.contains($0) }
    }

    /// In the original's order, not in the list, leaving out those dropped by `keep(only:)`.
    var removed: [UUID] {
        let listed = Set(songIDs)
        return (original?.songIDs ?? []).filter { !listed.contains($0) && !dropped.contains($0) }
    }

    /// A row was moved: the list is not the original's songs still in it, in the original's order,
    /// followed by the added songs, which is what Save gives without writing the order. So a song
    /// of the original moved, or a song added and moved above the end, is a reorder; a row moved
    /// and moved back is not. Always false for a new setlist, whose order is written whole.
    var isReordered: Bool {
        guard let original else { return false }
        let listed = Set(songIDs)
        return songIDs != original.songIDs.filter(listed.contains) + added
    }

    /// The name or the list differs from what the editor opened with, so that closing the
    /// library would drop something done in it (8). Unlike `canSave` it needs no name.
    var hasChanges: Bool {
        name != (original?.name ?? "") || songIDs != openedSongIDs
    }

    /// A name, and for an edit at least one change.
    var canSave: Bool {
        guard Library.cleanName(name) != nil else { return false }
        return isNew || renamed != nil || !added.isEmpty || !removed.isEmpty || isReordered
    }
}
