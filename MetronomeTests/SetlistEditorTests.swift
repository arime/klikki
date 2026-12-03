import Foundation
import Testing
@testable import Metronome

/// What the setlist editor and the Add songs screen show (8.1, 9.2, 9.3, 13).
@MainActor
struct SetlistEditorTests {
    private var gig: Setlist {
        Setlist(id: UUID(), name: "Friday gig", songIDs: [UUID()], lastUsed: Date(timeIntervalSince1970: 1_000))
    }

    @Test func addReadsTheCount() {
        #expect(AddSongsScreen.addTitle(count: 0) == "Add")
        #expect(AddSongsScreen.addTitle(count: 1) == "Add (1)")
        #expect(AddSongsScreen.addTitle(count: 2) == "Add (2)")
    }

    @Test func addIsSpokenWithTheCount() {
        #expect(AddSongsScreen.addAccessibilityLabel(count: 0) == "Add")
        #expect(AddSongsScreen.addAccessibilityLabel(count: 1) == "Add 1 song")
        #expect(AddSongsScreen.addAccessibilityLabel(count: 2) == "Add 2 songs")
    }

    /// New setlist goes back to the Library; Edit setlist to a setlist's view, whose name the
    /// back button does not carry (8.1).
    @Test func theBackButtonNamesOnlyTheLibrary() {
        #expect(SetlistEditor.backName(for: SetlistDraft()) == "Library")
        #expect(SetlistEditor.backName(for: SetlistDraft(newWith: [UUID()])) == "Library")
        #expect(SetlistEditor.backName(for: SetlistDraft(editing: gig)) == nil)
    }

    /// Add songs goes back to the setlist editor as `Setlist`; opened from a setlist's view it
    /// goes back to that view, whose name the back button does not carry (8.1).
    @Test func addSongsNamesOnlyTheEditorItGoesBackTo() {
        #expect(AddSongsScreen.backName(overEditor: true) == "Setlist")
        #expect(AddSongsScreen.backName(overEditor: false) == nil)
    }

    @Test func theTitleFollowsTheDraft() {
        #expect(SetlistEditor.title(for: SetlistDraft(newWith: [UUID()])) == "New setlist")
        #expect(SetlistEditor.title(for: SetlistDraft(editing: gig)) == "Edit setlist")
    }
}
