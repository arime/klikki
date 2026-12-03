import Observation

/// A screen's editors that open in place: the tempo or, in Sync mode, the offset typed into its
/// number, and the time signature row's choices. At most one is open at a time. Closing a typed
/// value, however it happens, commits what was typed; a control that sets the value another way
/// closes it first, so the typed value and the control's never fight.
@MainActor
@Observable
final class InlineEditors {
    enum Part: Hashable {
        case tempo
        case offset
        case timeSignature
    }

    private(set) var open: Part?

    /// True while the tempo or the offset is being typed, with the keyboard up.
    var isTyping: Bool { open == .tempo || open == .offset }

    /// What is in the open field, the tempo's or the offset's, as its rules keep it (`TempoText`,
    /// `OffsetText`); the first edit replaces the value it opened with.
    private(set) var typedText = ""

    /// The value the open field opened with, as it was shown: an emptied field shows it dimmed,
    /// and leaves it.
    private(set) var shownBefore = ""

    /// The value the field opened with, until its first edit.
    private var untouchedText: String?
    /// The open field's rules: what it keeps of a text, and what its first edit makes of it.
    private var filter: (String) -> String = { $0 }
    private var firstEdit: (String, String) -> String = { text, _ in text }
    /// Sets the value the typed text stands for.
    private var commit: ((String) -> Void)?

    /// Takes what the field holds after an edit and returns what it is to show.
    @discardableResult
    func type(_ text: String) -> String {
        guard text != typedText else { return typedText }
        let shown = untouchedText
        untouchedText = nil
        typedText = shown.map { firstEdit(text, $0) } ?? filter(text)
        return typedText
    }

    /// Opens the tempo field with the current tempo in it, closing whatever else is open.
    func beginTempo(current: Int, set: @escaping (Int) -> Void) {
        begin(
            .tempo, shown: String(current), filter: TempoText.filtered, firstEdit: TempoText.firstEdit,
            commit: { set(TempoText.committed($0, before: current)) }
        )
    }

    /// Opens the offset field with the current offset (hundredths) in seconds, closing whatever
    /// else is open. `range` is the offsets allowed, in hundredths.
    func beginOffset(current: Int, range: ClosedRange<Int>, set: @escaping (Int) -> Void) {
        let digits = OffsetText.maxIntegerDigits(for: range)
        begin(
            .offset, shown: OffsetText.shown(current),
            filter: { OffsetText.filtered($0, maxIntegerDigits: digits) },
            firstEdit: { OffsetText.firstEdit($0, shown: $1, maxIntegerDigits: digits) },
            commit: { set(OffsetText.committed($0, before: current, range: range)) }
        )
    }

    private func begin(
        _ part: Part, shown: String, filter: @escaping (String) -> String,
        firstEdit: @escaping (String, String) -> String, commit: @escaping (String) -> Void
    ) {
        close()
        shownBefore = shown
        typedText = shown
        untouchedText = shown
        self.filter = filter
        self.firstEdit = firstEdit
        self.commit = commit
        open = part
    }

    /// Opens the time signature row, or closes it when it is open.
    func toggleTimeSignature() {
        if open == .timeSignature {
            open = nil
        } else {
            close()
            open = .timeSignature
        }
    }

    /// Commits a tempo or offset being typed, for a control that is about to set it another way
    /// (− / +, the pads, the dial's turn). Leaves the time signature row as it is.
    func commitTyping() {
        if isTyping { close() }
    }

    /// Closes whatever is open without setting a value being typed, as cancelling Sync mode does.
    func discard() {
        commit = nil
        open = nil
    }

    /// Commits a value being typed and closes whatever is open.
    func close() {
        let commit = isTyping ? self.commit : nil
        self.commit = nil
        open = nil
        commit?(typedText)
    }
}
