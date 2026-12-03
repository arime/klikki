import Foundation
import Testing
@testable import Metronome

/// The setlist editor's working copy (9.2), with no model.
struct SetlistDraftTests {
    private let a = UUID(), b = UUID(), c = UUID(), d = UUID()

    private var gig: Setlist {
        Setlist(id: UUID(), name: "Gig", songIDs: [a, b, c], lastUsed: Date(timeIntervalSince1970: 1_000))
    }

    @Test func aNewDraftNeedsAName() {
        var draft = SetlistDraft()
        #expect(draft.isNew)
        #expect(draft.canSave == false)
        draft.name = "Gig"
        #expect(draft.canSave)
        #expect(draft.renamed == "Gig")
        draft.name = "   "
        #expect(draft.canSave == false)
        #expect(draft.renamed == nil)
    }

    @Test func aNewDraftKeepsItsSongsWithoutRepeats() {
        let draft = SetlistDraft(newWith: [a, a, b])
        #expect(draft.songIDs == [a, b])
        #expect(draft.name == "")
        #expect(draft.added == [a, b])
        #expect(draft.removed.isEmpty)
        #expect(draft.isReordered == false)
    }

    @Test func anUntouchedEditCannotSave() {
        let draft = SetlistDraft(editing: gig)
        #expect(draft.isNew == false)
        #expect(draft.name == "Gig")
        #expect(draft.songIDs == [a, b, c])
        #expect(draft.renamed == nil)
        #expect(draft.added.isEmpty)
        #expect(draft.removed.isEmpty)
        #expect(draft.isReordered == false)
        #expect(draft.canSave == false)
    }

    @Test func spacesAroundTheSameNameAreNoChange() {
        var draft = SetlistDraft(editing: gig)
        draft.name = " Gig "
        #expect(draft.renamed == nil)
        #expect(draft.canSave == false)
    }

    @Test func anErasedNameCannotSave() {
        var draft = SetlistDraft(editing: gig)
        draft.name = ""
        draft.remove(a)
        #expect(draft.removed == [a])
        #expect(draft.canSave == false)
    }

    @Test func renamingCanSave() {
        var draft = SetlistDraft(editing: gig)
        draft.name = "Friday"
        #expect(draft.renamed == "Friday")
        #expect(draft.canSave)
    }

    @Test func aRenameIsCleaned() {
        var draft = SetlistDraft(editing: gig)
        draft.name = "  Friday  "
        #expect(draft.renamed == "Friday")
    }

    @Test func movingARowAndBackIsNoChange() {
        var draft = SetlistDraft(editing: gig)
        draft.move(fromOffsets: [0], toOffset: 3)
        draft.move(fromOffsets: [2], toOffset: 0)
        #expect(draft.songIDs == [a, b, c])
        #expect(draft.isReordered == false)
        #expect(draft.canSave == false)
    }

    @Test func movingARowIsAReorder() {
        var draft = SetlistDraft(editing: gig)
        draft.move(fromOffsets: [0], toOffset: 3)
        #expect(draft.songIDs == [b, c, a])
        #expect(draft.isReordered)
        #expect(draft.canSave)
        #expect(draft.added.isEmpty)
        #expect(draft.removed.isEmpty)
    }

    @Test func movingARowUpIsAReorder() {
        var draft = SetlistDraft(editing: gig)
        draft.move(fromOffsets: [2], toOffset: 1)
        #expect(draft.songIDs == [a, c, b])
        #expect(draft.isReordered)
    }

    @Test func removingAndAddingAreListed() {
        var draft = SetlistDraft(editing: gig)
        draft.remove(b)
        draft.append([d])
        #expect(draft.removed == [b])
        #expect(draft.added == [d])
        #expect(draft.songIDs == [a, c, d])
        #expect(draft.isReordered == false)
        #expect(draft.canSave)
    }

    @Test func appendSkipsSongsAlreadyIn() {
        var draft = SetlistDraft(editing: gig)
        draft.append([c, d, d])
        #expect(draft.songIDs == [a, b, c, d])
        #expect(draft.added == [d])
    }

    @Test func aRemovedSongAddedBackGoesToTheEnd() {
        var draft = SetlistDraft(editing: gig)
        draft.remove(a)
        draft.append([a])
        #expect(draft.songIDs == [b, c, a])
        #expect(draft.added.isEmpty)
        #expect(draft.removed.isEmpty)
        #expect(draft.isReordered)
        #expect(draft.canSave)
    }

    /// An added song dragged above the setlist's own songs is a move: Save must write the order,
    /// or the song would land at the end (9.2).
    @Test func anAddedSongMovedAboveTheOthersIsAReorder() {
        var draft = SetlistDraft(editing: gig)
        draft.append([d])
        #expect(draft.isReordered == false)
        draft.move(fromOffsets: [3], toOffset: 0)
        #expect(draft.songIDs == [d, a, b, c])
        #expect(draft.added == [d])
        #expect(draft.isReordered)
    }

    /// A song deleted from the library drops out of the list but was not taken out by the editor,
    /// so Save neither removes it nor turns ready for it (9.2): it keeps its membership (5.1).
    @Test func keepOnlyDropsDeletedSongsWithoutRemovingThem() {
        var draft = SetlistDraft(editing: gig)
        draft.keep(only: [a, c])
        #expect(draft.songIDs == [a, c])
        #expect(draft.removed.isEmpty)
        #expect(draft.added.isEmpty)
        #expect(draft.isReordered == false)
        #expect(draft.renamed == nil)
        #expect(draft.canSave == false)
    }

    @Test func aDroppedSongLeavesOtherRemovalsListed() {
        var draft = SetlistDraft(editing: gig)
        draft.remove(a)
        draft.keep(only: [a, c])
        #expect(draft.songIDs == [c])
        #expect(draft.removed == [a])
        #expect(draft.canSave)
    }

    // MARK: - Changes the swipe down would drop (8)

    @Test func anUntouchedDraftHasNoChanges() {
        #expect(SetlistDraft().hasChanges == false)
        #expect(SetlistDraft(newWith: [a]).hasChanges == false)
        #expect(SetlistDraft(editing: gig).hasChanges == false)
    }

    /// Anything typed in a new setlist's name counts, a name Save would not take included.
    @Test func typingANameIsAChange() {
        var draft = SetlistDraft(newWith: [a])
        draft.name = " "
        #expect(draft.hasChanges)
        draft.name = ""
        #expect(draft.hasChanges == false)
    }

    /// A new setlist's songs are changes even without the name Save needs.
    @Test func songsAddedToANewSetlistAreAChange() {
        var draft = SetlistDraft(newWith: [a])
        draft.append([b])
        #expect(draft.canSave == false)
        #expect(draft.hasChanges)
        draft.remove(b)
        #expect(draft.hasChanges == false)
    }

    @Test func anEditedSetlistHasChangesUntilPutBack() {
        var draft = SetlistDraft(editing: gig)
        draft.move(fromOffsets: [0], toOffset: 3)
        #expect(draft.hasChanges)
        draft.move(fromOffsets: [2], toOffset: 0)
        #expect(draft.hasChanges == false)
        draft.name = "Gig 2"
        #expect(draft.hasChanges)
    }

    /// A song deleted from the library elsewhere is not the editor's change.
    @Test func aDroppedSongIsNoChange() {
        var edit = SetlistDraft(editing: gig)
        edit.keep(only: [a, c])
        #expect(edit.hasChanges == false)
        var new = SetlistDraft(newWith: [a, b])
        new.keep(only: [a])
        #expect(new.hasChanges == false)
    }
}
