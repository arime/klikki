import Foundation

/// The Add songs screen's ticks (9.3), kept through searches and through a New song made from
/// the screen.
struct AddSongsTicks: Equatable {
    private(set) var ticked: Set<UUID> = []

    /// Every song not in the editor's list, in the library's A–Z order (before the search).
    static func candidates(sortedSongs: [Song], excluded: [UUID]) -> [UUID] {
        let excludedIDs = Set(excluded)
        return sortedSongs.map(\.id).filter { !excludedIDs.contains($0) }
    }

    mutating func toggle(_ id: UUID) {
        if ticked.contains(id) { ticked.remove(id) } else { ticked.insert(id) }
    }

    /// A song saved from the New song row: ticked, the earlier ticks kept.
    mutating func created(_ id: UUID) {
        ticked.insert(id)
    }

    /// Drops ticks of songs no longer in the library.
    mutating func keep(only alive: Set<UUID>) {
        ticked.formIntersection(alive)
    }

    var count: Int { ticked.count }

    /// What `Add` appends: the ticked candidates in the candidates' order, those a search hides
    /// included.
    func added(from candidates: [UUID]) -> [UUID] {
        candidates.filter(ticked.contains)
    }
}
