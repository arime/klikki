import Foundation
@testable import Metronome

@MainActor
extension MetronomeModel {
    /// A setlist made as the New setlist editor's Save makes one (9.2), named and holding the
    /// songs in order; it is selected.
    @discardableResult
    func makeSetlist(_ name: String = "Gig", songs: [UUID] = []) -> UUID {
        var draft = SetlistDraft(newWith: songs)
        draft.name = name
        return saveSetlist(draft)!
    }

    /// Renames a setlist as the Edit setlist editor's Save does (9.2).
    func renameInEditor(_ id: UUID, to name: String) {
        var draft = SetlistDraft(editing: library.setlist(id: id)!)
        draft.name = name
        saveSetlist(draft)
    }
}
