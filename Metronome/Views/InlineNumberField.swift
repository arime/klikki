import SwiftUI

/// A tempo, or Sync mode's offset, typed in place, standing where the number stands and set as it
/// is, with the system pad and `Done` in the bar above it: the number pad for the tempo, the
/// decimal pad for the offset. It opens with the value in it and the cursor after it, and the first
/// character typed replaces it. `Done`, a tap outside it or any other way of losing the keyboard
/// commits what was typed (`InlineEditors`); the screen that owns the editors closes them as it
/// goes away.
struct InlineNumberField: View {
    let editors: InlineEditors
    var part: InlineEditors.Part = .tempo
    let font: Font
    var tracking: CGFloat = 0
    /// As wide as the text, where the number stands beside something (the song editor's `BPM`,
    /// the offset's `s`); otherwise it takes the width it is given and centres the text.
    var hugsText = false

    @FocusState private var isFocused: Bool
    /// The field's own text. A text field shows a value rewritten inside its binding's setter as
    /// typed, so the editors' text is put back here after each edit instead.
    @State private var text = ""

    private var isOffset: Bool { part == .offset }

    var body: some View {
        if hugsText {
            // A text field keeps the width it first took; the same text, hidden, sizes it instead.
            Text(text.isEmpty ? editors.shownBefore : text)
                .font(font)
                .tracking(tracking)
                .fixedSize()
                .hidden()
                // Room for the cursor after the last character.
                .padding(.trailing, 2)
                .overlay { field }
        } else {
            field
        }
    }

    private var field: some View {
        // Emptied, it shows dimmed the value that Done then leaves.
        TextField(
            isOffset ? "Offset" : "Tempo", text: $text,
            prompt: Text(editors.shownBefore).foregroundStyle(Theme.mutedDim)
        )
            .onChange(of: text) { _, typed in
                let shown = editors.type(typed)
                if shown != typed { text = shown }
            }
            .keyboardType(isOffset ? .decimalPad : .numberPad)
            .font(font)
            .tracking(tracking)
            .foregroundStyle(Theme.dialWhite)
            .tint(Theme.amber)
            .multilineTextAlignment(.center)
            .autocorrectionDisabled()
            .focused($isFocused)
            // A hardware keyboard's Return.
            .onSubmit { isFocused = false }
            .putsKeyboardAwayOnTapOutside(isFocused: isFocused)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button {
                        isFocused = false
                    } label: {
                        Text("Done")
                            .textStyle(.doneButton)
                            .foregroundStyle(Theme.amber)
                    }
                }
            }
            .onAppear {
                text = editors.typedText
                isFocused = true
            }
            .onChange(of: isFocused) { _, focused in
                if !focused, editors.open == part { editors.close() }
            }
            .onChange(of: editors.open) { _, open in
                if open != part { isFocused = false }
            }
            .accessibilityLabel(isOffset ? "Offset" : "Tempo")
            .modifier(SpokenSeconds(text: isOffset ? (text.isEmpty ? editors.shownBefore : text) : nil))
    }
}

/// The offset field's value read in seconds, as the Offset stepper reads it; the tempo field keeps
/// the text field's own.
private struct SpokenSeconds: ViewModifier {
    let text: String?

    func body(content: Content) -> some View {
        if let text {
            content.accessibilityValue("\(text) seconds")
        } else {
            content
        }
    }
}
