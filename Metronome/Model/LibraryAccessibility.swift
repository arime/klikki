import Foundation

/// What VoiceOver reads on the Library screen (13), and the count line in a setlist's row (9.1).
enum LibraryAccessibility {
    /// The ⋯ button on a Songs tab row, for example "More for Harbour Lights".
    static func moreLabel(for songName: String) -> String {
        "More for \(songName)"
    }

    /// The Remove button on a setlist editor row, for example "Remove Harbour Lights".
    static func removeLabel(for songName: String) -> String {
        "Remove \(songName)"
    }

    /// The sort button:"Sort songs" or "Sort setlists".
    static func sortLabel(for tab: LibraryTab) -> String {
        switch tab {
        case .songs: "Sort songs"
        case .setlists: "Sort setlists"
        }
    }

    /// The search button, and the search field's name and placeholder: "Search songs" or
    /// "Search setlists".
    static func searchLabel(for tab: LibraryTab) -> String {
        switch tab {
        case .songs: "Search songs"
        case .setlists: "Search setlists"
        }
    }

    /// A setlist's row, for example "Friday gig, 8 songs", and ", has the loaded song" for the
    /// amber one.
    static func setlistLabel(name: String, count: Int, hasLoaded: Bool) -> String {
        "\(name), \(songCount(count))" + (hasLoaded ? ", has the loaded song" : "")
    }

    /// A pushed screen's back button: "Back to <name>", the name it shows, or "Back" when it
    /// shows the chevron alone (8.1, 13).
    static func backLabel(name: String?) -> String {
        name.map { "Back to \($0)" } ?? "Back"
    }

    /// A setlist's view's `Stage` pill, read as the Stage mode item of its menu (8.3).
    static let stagePillLabel = "Stage mode"

    /// A setlist's view's `Edit` pill, read as the screen it opens (8.3, 9.2).
    static let editPillLabel = "Edit setlist"

    /// The round eject on the loaded song's row, on the Songs tab and in a setlist's view, read
    /// as the header menu's item (8.2, 8.3).
    static let unloadLabel = "Unload"

    /// `8 songs` or `1 song`: a setlist's row (9.1).
    static func songCount(_ count: Int) -> String {
        count == 1 ? "1 song" : "\(count) songs"
    }
}
