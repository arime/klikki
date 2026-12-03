import SwiftUI

/// The rhythm sheet (6.6): the time signature and the accents, opened from the time signature
/// chip. Sized to its content. Every change applies at once; `Done`, a swipe down or the escape
/// gesture closes it, and there is nothing to cancel.
struct RhythmSheet: View {
    @Environment(MetronomeModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @ScaledMetric(relativeTo: .title2) private var titleSize = TextStyle.sheetTitle.size
    /// The sheet's height. Starts at the height for four beats, then follows the content.
    @State private var sheetHeight: CGFloat = 400

    static let sideMargin: CGFloat = 24
    static let sectionGap: CGFloat = 24
    static let labelGap: CGFloat = 10
    static let optionHeight: CGFloat = 64
    static let signatureSize: CGFloat = 26

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            titleRow
            SectionLabel(text: "TIME SIGNATURE")
                .accessibilityAddTraits(.isHeader)
                .padding(.top, Self.sectionGap)
            TimeSignatureChoices(
                selected: model.settings.timeSignature,
                optionHeight: Self.optionHeight,
                numberSize: Self.signatureSize
            ) { model.selectTimeSignature($0) }
            .padding(.top, Self.labelGap)
            SectionLabel(text: "ACCENTS")
                .accessibilityAddTraits(.isHeader)
                .padding(.top, Self.sectionGap)
            AccentTiles()
                .padding(.top, Self.labelGap)
        }
        .padding(.horizontal, Self.sideMargin)
        .padding(.bottom, Self.sectionGap)
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.height.rounded(.up)
        } action: { height in
            sheetHeight = height
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .presentationDetents([.height(sheetHeight)])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(Theme.sheetRadius)
        .presentationBackground(Theme.surface)
    }

    /// `Rhythm` at the left and `Done` at the right, below room for the grabber.
    private var titleRow: some View {
        HStack {
            Text("Rhythm")
                .textStyle(.sheetTitle, size: titleSize)
                .foregroundStyle(Theme.dialWhite)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button("Done") { dismiss() }
                .textStyle(.doneButton)
                .foregroundStyle(Theme.amber)
                .buttonStyle(.plain)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        // Room for the grabber above.
        .padding(.top, 22)
    }
}
