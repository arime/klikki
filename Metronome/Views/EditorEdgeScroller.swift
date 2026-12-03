import SwiftUI
import UIKit

/// Scrolls the list of the setlist editor or a setlist's view while a row is held near its top
/// or bottom edge (8.3, 9.2).
///
/// SwiftUI's List offers no way to set its scroll offset continuously, so this reaches the
/// scroll view the List is drawn in from a view placed in it: behind the editor's songs' card, or
/// behind a row of the setlist's view. It holds both weakly, sets only the offset, only within the
/// content's ends and only while a row is held, so that without a scroll view, should a List ever
/// be drawn otherwise, the list just does not scroll.
@MainActor
final class EditorEdgeScroller: NSObject {
    /// How the list should scroll now, in points a second (negative: up), given the top of the
    /// view the anchor is behind and the visible part of the list, in the window's space.
    typealias Speed = (_ cardTop: CGFloat, _ visibleTop: CGFloat, _ visibleBottom: CGFloat) -> CGFloat

    /// The view behind the card; the list's scroll view is the nearest one around it.
    fileprivate weak var card: UIView?
    /// The list's scroll view, found as the scrolling starts, so that it keeps scrolling when the
    /// row the anchor is behind scrolls out of the list.
    private weak var scrollView: UIScrollView?
    private var link: CADisplayLink?
    private var lastTimestamp: CFTimeInterval?
    private var speed: Speed?
    private var scrolled: ((CGFloat) -> Void)?

    /// Runs until `stop()`: every frame asks `speed` and reports to `scrolled` how far the list
    /// moved, which is 0 away from the edges and at the content's ends.
    func start(speed: @escaping Speed, scrolled: @escaping (CGFloat) -> Void) {
        stop()
        self.speed = speed
        self.scrolled = scrolled
        scrollView = card?.enclosingScrollView
        let link = CADisplayLink(target: self, selector: #selector(step))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    func stop() {
        link?.invalidate()
        link = nil
        lastTimestamp = nil
        speed = nil
        scrolled = nil
    }

    @objc private func step(_ link: CADisplayLink) {
        defer { lastTimestamp = link.timestamp }
        guard let last = lastTimestamp, let scrollView, scrollView.window != nil,
              let speed, let scrolled else { return }
        // A frame missed counts once, so a stall does not throw the list.
        let elapsed = min(link.timestamp - last, 1.0 / 30)
        let visible = scrollView.convert(scrollView.bounds, to: nil)
        let insets = scrollView.adjustedContentInset
        let cardTop = card.map { $0.convert($0.bounds, to: nil).minY } ?? visible.minY
        let velocity = speed(cardTop, visible.minY + insets.top, visible.maxY - insets.bottom)
        guard velocity != 0 else { return }
        let before = scrollView.contentOffset.y
        let target = EditorDrag.scrolledOffset(
            from: before, by: velocity * elapsed, lowest: -insets.top,
            highest: scrollView.contentSize.height - scrollView.bounds.height + insets.bottom
        )
        guard target != before else { return }
        scrollView.setContentOffset(CGPoint(x: scrollView.contentOffset.x, y: target), animated: false)
        // As the scroll view put it, which may be rounded to the screen's pixels.
        let moved = scrollView.contentOffset.y - before
        if moved != 0 { scrolled(moved) }
    }
}

private extension UIView {
    var enclosingScrollView: UIScrollView? {
        var view = superview
        while let current = view {
            if let scrollView = current as? UIScrollView { return scrollView }
            view = current.superview
        }
        return nil
    }
}

/// An empty view behind the editor's card that tells the scroller where the card is.
struct EditorEdgeScrollerAnchor: UIViewRepresentable {
    let scroller: EditorEdgeScroller

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        scroller.card = view
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        scroller.card = view
    }
}
