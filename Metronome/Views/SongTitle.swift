import SwiftUI

/// The loaded song's name in the header. Tapping it always opens the library; saving
/// and reverting unsaved changes belong to the header menu.
struct SongTitle: View {
    @Environment(MetronomeModel.self) private var model
    let openLibrary: () -> Void

    var body: some View {
        Button(action: openLibrary) { label }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(model.headerAccessibilityLabel)
            .accessibilityHint("Opens the library")
            .accessibilityAddTraits(.isButton)
    }

    /// A song's name is 20 pt; with nothing loaded `Library` stands alone at 26 pt (6.1).
    private var label: some View {
        let isNothingLoaded = model.loadedSong == nil
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Text(model.headerTitle)
                    .textStyle(isNothingLoaded ? .songTitleNothingLoaded : .songTitle)
                    .foregroundStyle(Theme.dialWhite)
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .textStyle(.titleChevron)
                    .foregroundStyle(Theme.muted)
            }
            if let subtitle = model.headerSubtitle {
                Text(subtitle)
                    .textStyle(.subtitle)
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}
