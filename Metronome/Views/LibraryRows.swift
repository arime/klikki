import SwiftUI

/// A song row's text (8): in a setlist its position number first (8.3), then the name, amber
/// with the number when the list marks the song as loaded, and under it the tempo and time
/// signature with the track mark.
struct SongRowContent: View {
    let song: Song
    /// `01`, `02` and so on in a setlist's view and editor; nil elsewhere.
    var number: String?
    let isLoaded: Bool

    var body: some View {
        HStack(spacing: 14) {
            if let number {
                Text(number)
                    .textStyle(.rowNumber)
                    .monospacedDigit()
                    .foregroundStyle(isLoaded ? Theme.amber : Theme.mutedDim)
                    // Three digits from 100 take a little more than the 22 pt column.
                    .fixedSize()
                    .frame(minWidth: 22, alignment: .leading)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(song.name)
                    .textStyle(.rowName)
                    .foregroundStyle(isLoaded ? Theme.amber : Theme.dialWhite)
                    .lineLimit(1)
                SongDetailLine(song: song)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// A song row's second line: tempo and time signature, and 8 pt after them a music note when
/// the song has a backing track, whether or not its file is here (8).
struct SongDetailLine: View {
    let song: Song

    var body: some View {
        HStack(spacing: 8) {
            Text(song.detail)
            if song.track != nil {
                Image(systemName: "music.note")
                    .textStyle(.detailTrackMark)
            }
        }
        .textStyle(.rowDetail)
        .foregroundStyle(Theme.muted)
        .lineLimit(1)
    }
}

extension Song {
    /// For example "120 BPM · 4/4".
    var detail: String {
        "\(settings.bpm) BPM · \(settings.timeSignature.rawValue)"
    }

    /// For example "Harbour Lights, 120 beats per minute, 4/4", and ", backing track" when it has one.
    var spokenDescription: String {
        "\(name), \(settings.bpm) beats per minute, \(settings.timeSignature.rawValue)"
            + (track == nil ? "" : ", backing track")
    }
}

extension View {
    /// A library row's own action, on a tap alone. A Button in a list row also fires when a
    /// drag or a swipe that no list gesture takes ends on it, so a held row that cannot be
    /// moved, or a swipe on a row with no swipe buttons on that side, would load, tick or
    /// open what the row shows. To VoiceOver the row stays one button that does the same.
    func rowTap(_ action: @escaping () -> Void) -> some View {
        onTapGesture(perform: action)
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(.default) { action() }
    }

    /// A binding that is true while an optional has a value, and clears it when set to false.
    func isPresented<Value>(_ value: Binding<Value?>) -> Binding<Bool> {
        Binding(get: { value.wrappedValue != nil }, set: { if !$0 { value.wrappedValue = nil } })
    }
}
