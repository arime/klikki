/// Which items the header menu shows, top to bottom, in groups separated by dividers (spec 7.6).
struct HeaderMenuItems: Equatable {
    enum Item: Equatable {
        case saveChanges, revert, saveAsNewSong, duplicateSong, addToSetlist, stageMode, unload, removeBackingTrack,
             settings
    }

    let groups: [[Item]]

    /// Nothing loaded: Save as new song and Settings, with Remove backing track between them, in
    /// Unload's place, while there is a loose track. A song as saved: Duplicate song, as Save as
    /// new song would copy it without its track; with unsaved changes: Save changes, Save as new
    /// song and Revert. Stage mode needs the song loaded from a setlist. There is no Edit song: a
    /// song is edited in the library.
    init(hasSong: Bool, isEdited: Bool, hasSetlist: Bool = false, hasLooseTrack: Bool = false) {
        guard hasSong else {
            let remove: [[Item]] = hasLooseTrack ? [[.removeBackingTrack]] : []
            groups = [[.saveAsNewSong]] + remove + [[.settings]]
            return
        }
        let first: [[Item]] = isEdited
            ? [[.saveChanges, .saveAsNewSong, .revert], [.addToSetlist]]
            : [[.duplicateSong, .addToSetlist]]
        let stage: [[Item]] = hasSetlist ? [[.stageMode]] : []
        groups = first + stage + [[.unload], [.settings]]
    }

    /// "More", or "More, unsaved changes" while the badge shows.
    static func accessibilityLabel(hasBadge: Bool) -> String {
        hasBadge ? "More, unsaved changes" : "More"
    }
}
