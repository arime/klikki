import SwiftUI

extension View {
    /// Cuts a row of a card to `cut`, the card's shape where the row is drawn, and gives the row
    /// lifted by a drag that moves it (8.3, 9.2) its look: it grows as a whole, square-cornered
    /// and past the card's edges, as the Songs tab's lifted row does, with a soft shadow all
    /// round, eased in as it lifts and out as it settles. Settled, it is cut to the card again, so
    /// that it lands in the card's corners. With Reduce Motion the shadow is there at once and
    /// nothing grows.
    func heldRowLift(_ isLifted: Bool, @ViewBuilder cut: () -> some View) -> some View {
        modifier(HeldRowLift(isLifted: isLifted, cut: cut()))
    }
}

/// See heldRowLift(_:cut:).
private struct HeldRowLift<Cut: View>: ViewModifier {
    let isLifted: Bool
    let cut: Cut
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// A row drawn only while held, as in a setlist's view, lifts once it is on screen.
    @State private var isShown = false

    func body(content: Content) -> some View {
        let lifted = isLifted && (isShown || reduceMotion)
        let scale = lifted && !reduceMotion ? Self.scale : 1
        content
            .scaleEffect(scale)
            .mask(alignment: .top) {
                // The card's shape, and while lifted the whole grown row over it, square: its
                // corners fade in as it lifts and out as it settles.
                Rectangle()
                    .scaleEffect(scale)
                    .opacity(lifted ? 1 : 0)
                    .overlay(alignment: .top) { cut }
            }
            .shadow(color: .black.opacity(lifted ? Self.shadowOpacity : 0), radius: Self.shadowRadius, y: Self.shadowY)
            .animation(reduceMotion ? nil : Self.animation, value: lifted)
            .onAppear { isShown = true }
    }

    /// About as much as the system grows the Songs tab's row lifted by a hold (8.2).
    private static var scale: CGFloat { 1.045 }
    private static var shadowOpacity: Double { 0.5 }
    private static var shadowRadius: CGFloat { 12 }
    private static var shadowY: CGFloat { 6 }
    /// The rows' settling time (8.3, 9.2).
    private static var animation: Animation { .easeOut(duration: 0.18) }
}
