import Testing
@testable import Metronome

/// The header menu's three states (7.6). Edit song is absent because `Item` has no such case.
@Suite struct HeaderMenuItemsTests {
    @Test func nothingLoadedOffersOnlySaveAsNewSongAndSettings() {
        #expect(HeaderMenuItems(hasSong: false, isEdited: false).groups == [[.saveAsNewSong], [.settings]])
    }

    @Test func aSongAsSavedOffersDuplicateFirst() {
        #expect(HeaderMenuItems(hasSong: true, isEdited: false).groups
            == [[.duplicateSong, .addToSetlist], [.unload], [.settings]])
    }

    @Test func anEditedSongOffersSaveAsNewSongBetweenSaveAndRevert() {
        #expect(HeaderMenuItems(hasSong: true, isEdited: true).groups
            == [[.saveChanges, .saveAsNewSong, .revert], [.addToSetlist], [.unload], [.settings]])
    }

    @Test func editedWithoutASongIsTreatedAsNothingLoaded() {
        #expect(HeaderMenuItems(hasSong: false, isEdited: true).groups == [[.saveAsNewSong], [.settings]])
    }

    @Test func aSetlistSongPutsStageModeBeforeUnload() {
        #expect(HeaderMenuItems(hasSong: true, isEdited: false, hasSetlist: true).groups
            == [[.duplicateSong, .addToSetlist], [.stageMode], [.unload], [.settings]])
        #expect(HeaderMenuItems(hasSong: true, isEdited: true, hasSetlist: true).groups
            == [[.saveChanges, .saveAsNewSong, .revert], [.addToSetlist], [.stageMode], [.unload], [.settings]])
    }

    @Test func nothingLoadedNeverOffersStageMode() {
        #expect(HeaderMenuItems(hasSong: false, isEdited: false, hasSetlist: true).groups
            == [[.saveAsNewSong], [.settings]])
    }

    @Test func theButtonSaysWhenThereAreUnsavedChanges() {
        #expect(HeaderMenuItems.accessibilityLabel(hasBadge: false) == "More")
        #expect(HeaderMenuItems.accessibilityLabel(hasBadge: true) == "More, unsaved changes")
    }
}
