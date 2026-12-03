import SwiftUI

/// The accents, their label and tiles, or while the time signature row is open the eight choices
/// in their place, cross-fading, as in the song editor. The accents keep their place, hidden, so
/// nothing below moves; the choices stand `AccentTiles.choicesGap` under the row, which is
/// `sectionGap` above the accents, and end above the tiles' bottom (`AccentTiles.choicesLift`).
/// The accents leave the accessibility tree while the choices are shown, so the choices follow
/// the row.
struct AccentsOrChoices<Accents: View>: View {
    let isOpen: Bool
    let selected: TimeSignature
    /// The space between the row and the accents.
    let sectionGap: CGFloat
    /// The choices' idle fill, the tiles'.
    let idleFill: Color
    let choose: (TimeSignature) -> Void
    @ViewBuilder let accents: Accents

    var body: some View {
        accents
            .opacity(isOpen ? 0 : 1)
            .allowsHitTesting(!isOpen)
            .accessibilityHidden(isOpen)
            .overlay(alignment: .top) {
                if isOpen {
                    TimeSignatureChoices(
                        selected: selected, optionHeight: AccentTiles.choiceHeight, idleFill: idleFill, choose: choose
                    )
                    .offset(y: -AccentTiles.choicesLift(sectionGap: sectionGap))
                    .transition(.opacity)
                }
            }
    }
}

/// The eight signatures in a 4 × 2 grid, in order, the current one filled amber with a glow: in
/// the rhythm sheet, and in the song editor's accent tiles' place.
struct TimeSignatureChoices: View {
    let selected: TimeSignature
    /// 64 pt in the rhythm sheet; `AccentTiles.choiceHeight` in the song editor.
    var optionHeight: CGFloat = 64
    /// The signature's size: 26 pt in the rhythm sheet.
    var numberSize: CGFloat = TextStyle.signatureChoice.size
    /// Surface raised on a sheet's surface; surface on ink.
    var idleFill: Color = Theme.surfaceRaised
    let choose: (TimeSignature) -> Void

    static let gap: CGFloat = 10

    /// Opening and closing in place: a short ease, and nothing under Reduce Motion.
    static func animation(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .easeOut(duration: 0.2)
    }

    /// The song editor's row's value for VoiceOver, with whether its choices are shown.
    static func spokenValue(_ signature: TimeSignature, isOpen: Bool) -> String {
        "\(signature.rawValue), \(isOpen ? "expanded" : "collapsed")"
    }

    /// What VoiceOver reads for a choice: the signature with its one-word hint.
    static func spokenLabel(_ signature: TimeSignature) -> String {
        "\(signature.rawValue), \(signature.hint)"
    }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: gap), count: 4)

    var body: some View {
        LazyVGrid(columns: columns, spacing: Self.gap) {
            ForEach(TimeSignature.allCases, id: \.self) { signature in
                option(signature)
            }
        }
    }

    private func option(_ signature: TimeSignature) -> some View {
        let isSelected = signature == selected
        return Button {
            choose(signature)
        } label: {
            Text(signature.rawValue)
                .textStyle(isSelected ? .signatureChoiceSelected : .signatureChoice, size: numberSize)
                .foregroundStyle(isSelected ? Theme.ink : Theme.dialWhite)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .frame(height: optionHeight)
                .background(
                    isSelected ? Theme.amber : idleFill,
                    in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                )
                .shadow(color: isSelected ? Theme.amber.opacity(Theme.steadyGlow) : .clear, radius: 14)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Self.spokenLabel(signature))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
