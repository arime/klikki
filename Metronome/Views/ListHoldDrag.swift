import SwiftUI
import UIKit

/// A hold on a row of a List, and the drag that follows it (8.3): the system's long press, which
/// goes on following the finger once it has begun. Being the system's, it leaves the list's
/// other touches alone: a touch that moves before the hold has begun scrolls the list or swipes
/// the row, and once it has begun neither happens under it, nor the row's tap.
struct ListHoldDrag: UIGestureRecognizerRepresentable {
    /// The row held: its place among the held section's rows, its top and the finger's height,
    /// in the window's space.
    struct Row {
        let index: Int
        let top: CGFloat
        let fingerY: CGFloat
    }

    var isEnabled: Bool
    /// The list's section whose rows are held. A hold anywhere else, on a row of another section
    /// or between the rows, never begins, and leaves that touch to what is under it.
    var section = 0
    let began: (Row) -> Void
    /// The finger's height, in the window's space.
    let moved: (CGFloat) -> Void
    /// True when the finger let go; false when the system cancelled the touch.
    let ended: (Bool) -> Void

    /// The place among the held section's rows of the row at `path`; nil for another section's.
    static func index(of path: IndexPath, heldSection: Int) -> Int? {
        path.section == heldSection ? path.item : nil
    }

    /// Lets the hold begin only over a row of the held section.
    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var section = 0

        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            ListHoldDrag.row(under: recognizer, section: section) != nil
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator()
    }

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let recognizer = UILongPressGestureRecognizer()
        recognizer.delegate = context.coordinator
        return recognizer
    }

    func updateUIGestureRecognizer(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        recognizer.isEnabled = isEnabled
        context.coordinator.section = section
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        switch recognizer.state {
        case .began:
            guard let row = Self.row(under: recognizer, section: section) else {
                // No longer over a row: the rest of the touch does nothing.
                recognizer.isEnabled = false
                recognizer.isEnabled = isEnabled
                return
            }
            began(row)
        case .changed:
            moved(recognizer.location(in: nil).y)
        case .ended:
            ended(true)
        case .cancelled, .failed:
            ended(false)
        default:
            break
        }
    }

    /// The row of `section` under the finger. SwiftUI draws a List's rows as the cells of a
    /// collection view; drawn otherwise, no row is found and nothing is held.
    private static func row(under recognizer: UIGestureRecognizer, section: Int) -> Row? {
        guard let window = recognizer.view?.window else { return nil }
        let finger = recognizer.location(in: window)
        var view = window.hitTest(finger, with: nil)
        while let current = view, !(current is UICollectionViewCell) { view = current.superview }
        guard let cell = view as? UICollectionViewCell else { return nil }
        var parent = cell.superview
        while let current = parent, !(current is UICollectionView) { parent = current.superview }
        guard let list = parent as? UICollectionView, let path = list.indexPath(for: cell),
              let index = index(of: path, heldSection: section) else { return nil }
        return Row(index: index, top: cell.convert(cell.bounds, to: nil).minY, fingerY: finger.y)
    }
}
