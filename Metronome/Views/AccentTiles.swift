import SwiftUI

/// The rhythm sheet's accent tiles (6.6), one per beat, on surface raised. Tapping toggles the
/// accent; while playing, the sounding beat lights up. Read as a group named "Accents".
struct AccentTiles: View {
    @Environment(MetronomeModel.self) private var model

    /// A tile's height when all beats fit in one row.
    nonisolated static let singleRowTileHeight: CGFloat = 68
    nonisolated static let rowGap: CGFloat = 10
    /// The gap between neighbouring tiles in a row.
    nonisolated static let tileGap: CGFloat = 10
    nonisolated static let twoRowTileHeight: CGFloat = 44

    /// Up to seven beats fit in one row; 9 wraps 5 + 4 and 12 wraps 6 + 6.
    nonisolated static func rows(forBeats beats: Int) -> [[Int]] {
        guard beats > 7 else { return [Array(1...max(beats, 1))] }
        let firstRow = (beats + 1) / 2
        return [Array(1...firstRow), Array((firstRow + 1)...beats)]
    }

    nonisolated static func height(forBeats beats: Int, singleRowTileHeight: CGFloat) -> CGFloat {
        beats > 7 ? twoRowTileHeight * 2 + rowGap : singleRowTileHeight
    }

    /// A time signature choice shown in the tiles' place while the song editor's row is open.
    nonisolated static let choiceHeight: CGFloat = 44
    /// The choices' two rows: 98 pt, as tall as two rows of tiles.
    nonisolated static let choicesHeight = choiceHeight * 2 + rowGap

    /// The choices' distance below the song editor's time signature row, the picker's own gap.
    nonisolated static let choicesGap: CGFloat = 10

    /// How far above the top of the accents (their label) the choices start, so that they stand
    /// `choicesGap` under the row that is `sectionGap` above the accents.
    nonisolated static func choicesLift(sectionGap: CGFloat) -> CGFloat {
        sectionGap - choicesGap
    }

    var body: some View {
        let rows = Self.rows(forBeats: model.settings.timeSignature.beatsPerBar)
        let isCompact = rows.count > 1
        VStack(spacing: Self.rowGap) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: Self.tileGap) {
                    ForEach(row, id: \.self) { beat in
                        BeatTile(
                            beat: beat,
                            isAccented: model.settings.accents.contains(beat),
                            isSounding: model.currentBeat == beat,
                            soundsAccented: model.lastBeat?.isAccented ?? false,
                            isCompact: isCompact,
                            height: isCompact ? Self.twoRowTileHeight : Self.singleRowTileHeight,
                            idleFill: Theme.surfaceRaised,
                            idleNumberColour: Theme.muted
                        ) {
                            model.toggleAccent(beat: beat)
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Accents")
    }
}

struct BeatTile: View {
    let beat: Int
    let isAccented: Bool
    let isSounding: Bool
    /// Whether the beat that is sounding right now was scheduled as accented.
    let soundsAccented: Bool
    /// True on the two-row layout, whose tiles are smaller.
    let isCompact: Bool
    let height: CGFloat
    /// The fill of a tile that is neither accented nor sounding.
    var idleFill = Theme.surface
    /// The number of a tile that is neither accented nor sounding: muted dim on the song
    /// editor's large tiles, muted in the rhythm sheet.
    var idleNumberColour = Theme.mutedDim
    /// The corners and number of a one-row tile where they differ from the metronome screen's,
    /// as in the song editor (10).
    var oneRowCornerRadius: CGFloat?
    var oneRowNumberSize: CGFloat?
    let toggle: () -> Void

    /// How the tile looks. While it sounds it follows the beat as it was scheduled, so
    /// it always agrees with the click and the haptic; an accent toggled just before
    /// the beat shows from the next time round. Idle tiles follow the setting.
    private var looksAccented: Bool {
        isSounding ? soundsAccented : isAccented
    }

    private var fill: Color {
        if isSounding { return looksAccented ? Theme.amber : Theme.dialWhite }
        return looksAccented ? Theme.amberTint : idleFill
    }

    private var foreground: Color {
        if isSounding { return Theme.ink }
        return looksAccented ? Theme.amber : idleNumberColour
    }

    /// Smaller on the two-row layout and on the shorter tiles used on small phones.
    private var numberSize: CGFloat {
        if isCompact { return 20 }
        return oneRowNumberSize ?? (height >= 60 ? 28 : 22)
    }

    private var cornerRadius: CGFloat {
        // The two-row tiles are small; a card's radius would make them look round.
        isCompact ? 14 : oneRowCornerRadius ?? Theme.cardRadius
    }

    /// The number alone says the beat; the fill, border and weight say the accent.
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        Button(action: toggle) {
            Text("\(beat)")
                .textStyle(looksAccented ? .beatNumberAccented : .beatNumber, size: numberSize)
                .foregroundStyle(foreground)
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .background(fill, in: shape)
                .overlay(
                    shape.strokeBorder(Theme.amber, lineWidth: 1.5)
                        .opacity(looksAccented && !isSounding ? 1 : 0)
                )
                .shadow(color: isSounding && looksAccented ? Theme.amber.opacity(Theme.beatGlow) : .clear, radius: 18)
                .contentShape(TileTouchArea())
                // Lights at once on its beat; fades back to idle over 150 ms afterwards.
                .animation(isSounding ? nil : .easeOut(duration: 0.15), value: isSounding)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Beat \(beat)")
        .accessibilityValue(isAccented ? "accented" : "not accented")
        .accessibilityHint("Toggles the accent")
    }
}

/// A tile's touch area. Tiles narrower than the 44 pt minimum reach into the gaps on
/// either side, by at most half a gap so that neighbouring areas never overlap.
private struct TileTouchArea: Shape {
    static let minimumWidth: CGFloat = 44

    func path(in rect: CGRect) -> Path {
        let missing = max(0, Self.minimumWidth - rect.width)
        let reach = min(AccentTiles.tileGap / 2, missing / 2)
        return Path(rect.insetBy(dx: -reach, dy: 0))
    }
}
