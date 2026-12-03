import SwiftUI

/// A search field (8.1): in the Library screen's tabs' place while search is open, and on the
/// Add songs screen. Typing narrows the list to the songs or setlists whose names contain the
/// text (8.2).
struct SearchField: View {
    @Binding var text: String
    /// `Search songs` or `Search setlists`, the placeholder and what VoiceOver calls the field.
    let name: String
    /// 44 pt in the Library screen's tabs' place, 46 pt on the Add songs screen.
    var height: CGFloat = 46
    /// The keyboard and VoiceOver focus, where the screen moves them to the field as it opens
    /// (8.2); nil where only a tap focuses it.
    var focus: FocusState<Bool>.Binding?
    var voiceOverFocus: AccessibilityFocusState<Bool>.Binding?
    @FocusState private var ownFocus: Bool

    private var isFocused: Bool { (focus ?? $ownFocus).wrappedValue }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .textStyle(.fieldSymbol)
                .foregroundStyle(Theme.muted)
                .accessibilityHidden(true)
            TextField(name, text: $text, prompt: Text(name).foregroundStyle(Theme.muted))
                .textStyle(.searchField)
                .foregroundStyle(Theme.dialWhite)
                .tint(Theme.amber)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
                .focused(focus ?? $ownFocus)
                .onSubmit { (focus ?? $ownFocus).wrappedValue = false }
                .accessibilityLabel(name)
                .modifier(VoiceOverFocus(focus: voiceOverFocus))
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .textStyle(.clearSymbol)
                        .foregroundStyle(Theme.muted)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                // The symbol sits at the field's end, where the padding would push it in.
                .padding(.trailing, -14)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
        .putsKeyboardAwayOnTapOutside(isFocused: isFocused)
    }
}

/// Binds VoiceOver's focus to a view where a binding is given.
private struct VoiceOverFocus: ViewModifier {
    let focus: AccessibilityFocusState<Bool>.Binding?

    func body(content: Content) -> some View {
        if let focus {
            content.accessibilityFocused(focus)
        } else {
            content
        }
    }
}

/// A pill in a setlist's view's header (8.3): Stage and Edit. A 32 pt surface capsule holding a
/// 14 pt symbol and, 6 pt after it, a 14 pt semibold name, both dial white. It takes touches over
/// 44 pt of height, reaching into the gaps above and below it but not to its sides. Dimmed while
/// disabled.
struct LibraryPill: View {
    @Environment(\.isEnabled) private var isEnabled
    let text: String
    let symbol: String
    /// What VoiceOver reads (13).
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol).textStyle(.pillSymbol)
                Text(text).textStyle(.pillLabel).lineLimit(1)
            }
            .foregroundStyle(Theme.dialWhite)
            .padding(.horizontal, 12)
            .frame(height: 32)
            .background(Theme.surface, in: Capsule())
            .padding(.vertical, 6)
            .contentShape(Rectangle())
            .padding(.vertical, -6)
            .fixedSize()
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.4)
        .accessibilityLabel(label)
    }
}

/// An order a tab's sort menu offers.
protocol MenuOrder: CaseIterable, Hashable where AllCases: RandomAccessCollection {
    var title: String { get }
}

extension SongOrder: MenuOrder {}
extension SetlistOrder: MenuOrder {}

/// The sort menu's items (8.6): `Sort by` with a tick on the current order.
struct SortMenuSection<Order: MenuOrder>: View {
    @Binding var order: Order

    var body: some View {
        // Toggles, not an inline picker: a picker in a menu draws no heading. A toggle in a
        // menu is an item with the system's tick, which VoiceOver reads as selected.
        Section("Sort by") {
            ForEach(Order.allCases, id: \.self) { candidate in
                Toggle(candidate.title, isOn: Binding(
                    get: { order == candidate },
                    set: { if $0 { order = candidate } }
                ))
            }
        }
    }
}
