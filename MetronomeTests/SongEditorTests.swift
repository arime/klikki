import Foundation
import Testing
@testable import Metronome

/// The song editor's title (10).
@MainActor
struct SongEditorTests {
    @Test func theTitleFollowsThePurpose() {
        let id = UUID()
        #expect(SongEditor.title(for: .new) == "New song")
        #expect(SongEditor.title(for: .saveAsNew) == "New song")
        #expect(SongEditor.title(for: .edit(id)) == "Edit song")
        #expect(SongEditor.title(for: .duplicate(id, fromMetronome: false)) == "Duplicate song")
        #expect(SongEditor.title(for: .duplicate(id, fromMetronome: true)) == "Duplicate song")
    }
}
