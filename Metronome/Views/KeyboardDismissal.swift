import SwiftUI
import UIKit

/// Whether a tap puts away the keyboard of a field (8): any tap outside the field's box does, and
/// a tap inside it, which places the cursor or empties a search, does not.
enum KeyboardTap {
    /// `fieldBounds` is the box of the field whose keyboard is up, in the coordinates of
    /// `location`; nil when no field that puts its keyboard away this way has it up.
    static func putsKeyboardAway(at location: CGPoint, fieldBounds: CGRect?) -> Bool {
        guard let fieldBounds else { return false }
        return !fieldBounds.contains(location)
    }
}

extension View {
    /// While `isFocused`, a tap anywhere on the window outside this view puts the keyboard away,
    /// and still does what it does: a button or a row acts on the same tap. Applied to a text
    /// field's whole box, so that a tap on its padding or its ⓧ keeps the keyboard.
    func putsKeyboardAwayOnTapOutside(isFocused: Bool) -> some View {
        background(KeyboardFieldArea(isFocused: isFocused))
    }

    /// A tap on this view leaves the keyboard up: for a value that opens a field of its own in its
    /// place, so typing moves from one field to the other without the keyboard going away and
    /// coming back.
    func keepsKeyboardOnTap() -> some View {
        background(KeyboardKeepingArea())
    }
}

/// Marks a box where a tap keeps the keyboard; takes no touches itself.
private struct KeyboardKeepingArea: UIViewRepresentable {
    func makeUIView(context: Context) -> KeyboardKeepingAreaView {
        KeyboardKeepingAreaView(frame: .zero)
    }

    func updateUIView(_ view: KeyboardKeepingAreaView, context: Context) {}
}

final class KeyboardKeepingAreaView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard let window else { return }
        KeyboardTapRecognizer.installed(on: window).keepers.add(self)
    }
}

/// Marks the field's box for the window's tap recogniser; takes no touches itself.
private struct KeyboardFieldArea: UIViewRepresentable {
    let isFocused: Bool

    func makeUIView(context: Context) -> KeyboardFieldAreaView {
        KeyboardFieldAreaView(frame: .zero)
    }

    func updateUIView(_ view: KeyboardFieldAreaView, context: Context) {
        view.hasKeyboard = isFocused
    }
}

final class KeyboardFieldAreaView: UIView {
    var hasKeyboard = false {
        didSet { if hasKeyboard != oldValue { register() } }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        register()
    }

    private func register() {
        guard let window else { return }
        let recognizer = KeyboardTapRecognizer.installed(on: window)
        if hasKeyboard {
            recognizer.field = self
        } else if recognizer.field === self {
            recognizer.field = nil
        }
    }
}

/// One tap recogniser on the window, rather than a tap gesture on each screen: it sees every tap,
/// over lists, buttons and menus alike, and swallows none. It recognises alongside every other
/// gesture and cancels no touches, so the tap also reaches what is under it; a drag, a scroll or a
/// swipe moves too far to be a tap, and leaves the keyboard to the list's own dismissal. It takes
/// a touch only while a marked field has the keyboard up, so text fields elsewhere, such as the
/// system's, are left as they are.
final class KeyboardTapRecognizer: UITapGestureRecognizer, UIGestureRecognizerDelegate {
    /// The box of the field whose keyboard is up.
    weak var field: UIView?
    /// Boxes where a tap keeps the keyboard (`keepsKeyboardOnTap`), held weakly.
    let keepers = NSHashTable<UIView>.weakObjects()

    static func installed(on window: UIWindow) -> KeyboardTapRecognizer {
        if let existing = window.gestureRecognizers?.lazy.compactMap({ $0 as? KeyboardTapRecognizer }).first {
            return existing
        }
        let recognizer = KeyboardTapRecognizer(target: nil, action: nil)
        recognizer.addTarget(recognizer, action: #selector(tapped))
        recognizer.cancelsTouchesInView = false
        recognizer.delaysTouchesBegan = false
        recognizer.delaysTouchesEnded = false
        recognizer.delegate = recognizer
        window.addGestureRecognizer(recognizer)
        return recognizer
    }

    @objc private func tapped() {
        guard state == .ended else { return }
        field?.window?.endEditing(true)
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard let field, field.window === view else { return false }
        let kept = keepers.allObjects.contains { keeper in
            keeper.window === view && keeper.bounds.contains(touch.location(in: keeper))
        }
        return !kept && KeyboardTap.putsKeyboardAway(at: touch.location(in: field), fieldBounds: field.bounds)
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        true
    }
}
