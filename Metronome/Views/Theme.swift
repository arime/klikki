import SwiftUI

/// Colours and shared metrics from the v1.0 design.
enum Theme {
    static let ink = Color(hex: 0x0B0B0C)
    static let surface = Color(hex: 0x17171A)
    static let surfaceRaised = Color(hex: 0x222226)
    static let line = Color(hex: 0x2A2A2E)
    static let dialWhite = Color(hex: 0xF3EEE6)
    static let muted = Color(hex: 0x8A8780)
    static let mutedDim = Color(hex: 0x6B6963)
    static let amber = Color(hex: 0xFFB224)
    static let amberTint = Color(hex: 0x1E1A12)
    /// Remove and delete actions only.
    static let red = Color(hex: 0xE5484D)
    /// Confirmations only: the sync status dot when up to date.
    static let green = Color(hex: 0x4CC38A)

    /// Unlit ticks on the dial: 3:1 against ink, so the rest of the range can be seen.
    static let tick = Color(hex: 0x606066)

    /// The selected segment of a switch-like control, and buttons that sit on surface raised.
    static let surfaceSelected = Color(hex: 0x3A3A3F)

    static let sideMargin: CGFloat = 24

    // MARK: Corner radii, one per kind of shape

    /// Chips, segments and bars: the tabs' pill, the count-in options, the Undo bar.
    static let chipRadius: CGFloat = 14
    /// Rows and fields: the editors' rows and name fields, the settings' grouped rows.
    static let rowRadius: CGFloat = 18
    /// Tiles and cards: the lists, the accent tiles, the time signature choices, stage tiles,
    /// the tap pads.
    static let cardRadius: CGFloat = 20
    /// The dock, the sheets, and Sync mode's playback cards, which stand where the dock does.
    static let sheetRadius: CGFloat = 28

    // MARK: Glows

    /// The amber glow of a selected or ready control: Start, the + button, the chosen signature.
    static let steadyGlow = 0.3
    /// The amber glow of what flashes on the beat: a sounding accent, a pulsing tile or pad.
    static let beatGlow = 0.55
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

/// A type style from the v1.0 design: a system font and, where the style always has it,
/// tracking. Named by what the text is, so two roles that look alike today can part later.
/// SF Symbols sized with a font use these too.
struct TextStyle {
    let size: CGFloat
    /// `nil` is the system font's default, regular.
    let weight: Font.Weight?
    var tracking: CGFloat = 0
    var monospacedDigits = false

    var font: Font { font(size: size) }

    /// The style at another size, for text whose size scales or follows its container.
    func font(size: CGFloat) -> Font {
        let font = Font.system(size: size, weight: weight)
        return monospacedDigits ? font.monospacedDigit() : font
    }
}

extension TextStyle {
    // MARK: Titles

    /// `Library` and a setlist's name at the top of the library (8, 8.3).
    static let largeTitle = TextStyle(size: 30, weight: .heavy, tracking: -0.6)
    /// `Rhythm`, `Settings` and `Sync`.
    static let sheetTitle = TextStyle(size: 26, weight: .heavy, tracking: -0.52)
    /// The loaded song's name in the metronome screen's header.
    static let songTitle = TextStyle(size: 20, weight: .heavy, tracking: -0.2)
    /// The header's `Library` when nothing is loaded.
    static let songTitleNothingLoaded = TextStyle(size: 26, weight: .heavy, tracking: -0.26)
    /// The setlist's name at the top of stage mode.
    static let stageTitle = TextStyle(size: 20, weight: .heavy)
    /// A sync pad's title.
    static let padTitle = TextStyle(size: 20, weight: .heavy)
    /// A song's name on a stage tile; the tracking is -0.02 em.
    static let tileTitle = TextStyle(size: 20, weight: .heavy, tracking: -0.4)
    /// The small title in the library's navigation row.
    static let navigationTitle = TextStyle(size: 17, weight: .bold)
    /// The line under a title: the header's setlist, the track's file name, `Stage mode`.
    static let subtitle = TextStyle(size: 13, weight: .medium)

    // MARK: Buttons

    /// `Done` at a sheet's or a mode's top right, and above the number keyboard.
    static let doneButton = TextStyle(size: 17, weight: .semibold)
    /// `Cancel` and `Save` in the editors, `Cancel` beside the search field.
    static let textButton = TextStyle(size: 16, weight: .semibold)
    /// `Start` and `Stop`.
    static let startButton = TextStyle(size: 18, weight: .bold, tracking: -0.18)
    /// Small capsule buttons: `Reset` and the track card's button.
    static let smallButton = TextStyle(size: 13, weight: .semibold)
    /// `Undo` in the undo bar.
    static let undoButton = TextStyle(size: 15, weight: .bold)
    /// A pill's label in the library.
    static let pillLabel = TextStyle(size: 14, weight: .semibold)
    /// A segment's label: the dock's mode switch and sync mode's count-in.
    static let segmentLabel = TextStyle(size: 14, weight: .semibold)
    /// The library's tabs.
    static let tab = TextStyle(size: 15, weight: .medium)
    static let tabSelected = TextStyle(size: 15, weight: .semibold)
    /// `Tap` in the tap tempo pill; its size scales.
    static let tapLabel = TextStyle(size: 15, weight: .semibold)
    /// The large button of an empty library.
    static let emptyStateButton = TextStyle(size: 16, weight: .bold)
    /// `Add songs` and `New song` rows in amber.
    static let actionRowLabel = TextStyle(size: 17, weight: .semibold)

    // MARK: Rows and cards

    /// A song's or a setlist's name in a list.
    static let rowName = TextStyle(size: 17, weight: .semibold)
    /// The line under a row's name: tempo and signature, a song count.
    static let rowDetail = TextStyle(size: 14, weight: .medium)
    /// A song's number in a setlist.
    static let rowNumber = TextStyle(size: 14, weight: .semibold)
    /// The track card's line on the metronome screen.
    static let trackCardText = TextStyle(size: 14, weight: .medium)
    /// A row's label in the settings and the song editor.
    static let settingRow = TextStyle(size: 16, weight: .medium)
    static let settingRowSelected = TextStyle(size: 16, weight: .semibold)
    /// The name beside the back chevron.
    static let backLabel = TextStyle(size: 16, weight: .medium)
    /// An empty library's title.
    static let emptyStateTitle = TextStyle(size: 17, weight: .semibold)
    /// The sync status in the settings.
    static let statusText = TextStyle(size: 15, weight: .medium)
    /// The undo bar's message.
    static let undoMessage = TextStyle(size: 15, weight: .medium)
    /// Small muted notes: the settings' footnotes and the status's detail.
    static let caption = TextStyle(size: 13, weight: .medium)
    /// `Click` and `Track` at the ends of the mix slider.
    static let sliderLabel = TextStyle(size: 13, weight: .medium)

    // MARK: Fields

    /// A song's or a setlist's name being edited.
    static let nameField = TextStyle(size: 18, weight: .semibold)
    static let nameFieldPrompt = TextStyle(size: 18, weight: .medium)
    /// The library's search field.
    static let searchField = TextStyle(size: 15, weight: nil)

    // MARK: Numbers

    /// The time signature in the chip and the song editor's row.
    static let timeSignature = TextStyle(size: 24, weight: .heavy, tracking: -0.48)
    /// The song editor's tempo.
    static let editorTempo = TextStyle(size: 60, weight: .heavy, tracking: -2.4)
    /// `BPM` beside the song editor's tempo.
    static let bpmLabel = TextStyle(size: 15, weight: .semibold)
    /// A sync stepper's value.
    static let syncValue = TextStyle(size: 22, weight: .heavy, monospacedDigits: true)
    /// The unit after a sync stepper's value.
    static let syncUnit = TextStyle(size: 12, weight: .semibold)
    /// The time signature beside sync mode's `TEMPO`.
    static let syncSignature = TextStyle(size: 13, weight: .semibold, monospacedDigits: true)
    /// The play readout's time and bar.
    static let readoutTime = TextStyle(size: 34, weight: .medium, tracking: -0.68, monospacedDigits: true)
    static let readoutBar = TextStyle(size: 15, weight: .medium, monospacedDigits: true)
    /// A stage tile's number and its time.
    static let tileNumber = TextStyle(size: 15, weight: .heavy)
    static let tileTime = TextStyle(size: 13, weight: .semibold, monospacedDigits: true)
    /// The track's played and total time.
    static let trackTime = TextStyle(size: 13, weight: nil, monospacedDigits: true)
    /// A beat's number on an accent tile; its size follows the tile.
    static let beatNumber = TextStyle(size: 28, weight: .semibold)
    static let beatNumberAccented = TextStyle(size: 28, weight: .heavy)
    /// A time signature choice; 26 pt in the rhythm sheet.
    static let signatureChoice = TextStyle(size: 30, weight: .bold)
    static let signatureChoiceSelected = TextStyle(size: 30, weight: .heavy)

    // MARK: Symbols

    /// › at the end of a row.
    static let rowChevron = TextStyle(size: 16, weight: .semibold)
    /// › in the time signature chip.
    static let chipChevron = TextStyle(size: 13, weight: .bold)
    /// ˅ after the header's title.
    static let titleChevron = TextStyle(size: 11, weight: .bold)
    /// ‹ of the back button.
    static let backChevron = TextStyle(size: 22, weight: .semibold)
    /// A round or bare icon button: search, close, the track's start and end; its size
    /// follows the button where the button sets it.
    static let iconButton = TextStyle(size: 20, weight: .semibold)
    /// + of an `Add songs` or `New song` row.
    static let actionRowSymbol = TextStyle(size: 20, weight: .semibold)
    /// + of the library's add button.
    static let addButtonSymbol = TextStyle(size: 24, weight: .semibold)
    /// ⋯ of the header's menu.
    static let menuSymbol = TextStyle(size: 15, weight: .bold)
    /// ⋯ of a library card's menu.
    static let cardMenuSymbol = TextStyle(size: 18, weight: .bold)
    /// ✓ of the selected click sound.
    static let checkmark = TextStyle(size: 15, weight: .bold)
    /// ✓ in a picked song's circle.
    static let pickCheckmark = TextStyle(size: 14, weight: .bold)
    /// − of a setlist row's Remove button.
    static let removeSymbol = TextStyle(size: 13, weight: .bold)
    /// A pill's symbol in the library, and the eject on the loaded song's row.
    static let pillSymbol = TextStyle(size: 14, weight: .semibold)
    static let rowButtonSymbol = TextStyle(size: 14, weight: .semibold)
    /// + of the empty library's button.
    static let emptyStateSymbol = TextStyle(size: 14, weight: .heavy)
    /// ▶ and ■ of `Start` and `Stop`.
    static let startSymbol = TextStyle(size: 20, weight: .bold)
    /// ▶ and ■ of the track's play button.
    static let trackPlaySymbol = TextStyle(size: 26, weight: .bold)
    static let trackStopSymbol = TextStyle(size: 22, weight: .bold)
    /// ▶ of the compact track card's play button.
    static let compactPlaySymbol = TextStyle(size: 22, weight: .bold)
    /// « and » of the track's skip buttons.
    static let skipSymbol = TextStyle(size: 15, weight: .semibold)
    /// The hand in the tap tempo pill and on a sync pad.
    static let tapSymbol = TextStyle(size: 16, weight: .semibold)
    static let padSymbol = TextStyle(size: 26, weight: .semibold)
    /// Regular symbols beside text: the search field's glass, the song editor's track row.
    static let fieldSymbol = TextStyle(size: 18, weight: nil)
    /// ⓧ that clears the search field.
    static let clearSymbol = TextStyle(size: 17, weight: nil)
    /// ♪ marking a track on a stage tile and the track card.
    static let trackMark = TextStyle(size: 16, weight: nil)
    /// ♪ in a row's detail line.
    static let detailTrackMark = TextStyle(size: 14, weight: nil)
    /// ≡ of a setlist row being reordered.
    static let dragHandle = TextStyle(size: 22, weight: nil)
}

extension Text {
    /// Sets the style's font and, if it has one, its tracking.
    func textStyle(_ style: TextStyle, size: CGFloat? = nil) -> Text {
        let text = font(style.font(size: size ?? style.size))
        return style.tracking == 0 ? text : text.tracking(style.tracking)
    }
}

extension View {
    /// Sets the style's font and, if it has one, its tracking.
    @ViewBuilder
    func textStyle(_ style: TextStyle, size: CGFloat? = nil) -> some View {
        let font = style.font(size: size ?? style.size)
        if style.tracking == 0 {
            self.font(font)
        } else {
            self.font(font).tracking(style.tracking)
        }
    }
}

/// The small spaced-out capitals that label a section, in muted unless told otherwise.
struct SectionLabel: View {
    /// The sizes the labels come in.
    enum Variant {
        /// The sheets' labels: 13 pt.
        case standard
        /// The song and setlist editors' labels (9.2): 12 pt, set less wide.
        case editor
        /// Sync mode's `TEMPO`, `OFFSET`, `COUNT-IN` and `MIX`: 11 pt.
        case sync

        var style: TextStyle {
            switch self {
            case .standard: TextStyle(size: 13, weight: .semibold, tracking: 2.34)
            case .editor: TextStyle(size: 12, weight: .semibold, tracking: 0.96)
            case .sync: TextStyle(size: 11, weight: .semibold, tracking: 2)
            }
        }
    }

    let text: String
    var variant: Variant = .standard
    var color: Color = Theme.muted

    var body: some View {
        Text(text)
            .textStyle(variant.style)
            .foregroundStyle(color)
    }
}
