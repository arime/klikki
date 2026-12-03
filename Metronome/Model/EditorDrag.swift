import CoreGraphics

/// The arithmetic of moving a row by its handle in the setlist editor (9.2), and by a hold in a
/// setlist's view (8.3). A pure type, so the rule can be tested without a view.
///
/// The held row follows the finger, `travel` points down the list from where it started
/// (negative: up). The rows it passes make way for it, so the list shows the order it would have
/// if the row were let go now; that order is written on release.
enum EditorDrag {
    /// The place of a row that started at `start` and has been dragged `travel` points: one place
    /// for every row passed, counted from half a row, kept within the list.
    static func place(from start: Int, travel: CGFloat, rowHeight: CGFloat, count: Int) -> Int {
        guard count > 0 else { return 0 }
        let moved = Int((travel / rowHeight).rounded())
        return min(max(start + moved, 0), count - 1)
    }

    /// How far the held row is drawn from its own place: the finger's travel, kept within the
    /// card, so that the row stops at the first and the last place.
    static func offset(from start: Int, travel: CGFloat, rowHeight: CGFloat, count: Int) -> CGFloat {
        guard count > 0 else { return 0 }
        let up = -CGFloat(start) * rowHeight
        let down = CGFloat(count - 1 - start) * rowHeight
        return min(max(travel, up), down)
    }

    /// Where the row at `index` is shown while the row that started at `start` is held over
    /// `place`: the held row at `place`, the rows between moved a place towards `start`.
    static func shownIndex(of index: Int, from start: Int, to place: Int) -> Int {
        if index == start { return place }
        if start < index, index <= place { return index - 1 }
        if place <= index, index < start { return index + 1 }
        return index
    }

    /// The row shown at `slot` while the row that started at `start` is held over `place`: the
    /// held row at `place`, and every other place the row `shownIndex` puts there.
    static func rowShown(at slot: Int, from start: Int, to place: Int) -> Int {
        if slot == place { return start }
        if start <= slot, slot < place { return slot + 1 }
        if place < slot, slot <= start { return slot - 1 }
        return slot
    }

    /// The side a row making way comes into `slot` from, 1 below or -1 above: from the place it
    /// was shown at before, which is its own place or the next one towards the held row's start.
    static func entrySide(of index: Int, at slot: Int, from start: Int) -> Int {
        if index != slot { return index > slot ? 1 : -1 }
        return start < index ? -1 : 1
    }

    /// The offset a list's move takes, counted before the move, to put the row at `start` at
    /// `place`.
    static func destination(from start: Int, to place: Int) -> Int {
        place > start ? place + 1 : place
    }

    /// How near the list's visible top or bottom the held row's edge comes before the list scrolls.
    static let scrollZone: CGFloat = 60
    /// Points a second the list scrolls with the held row at or past its edge.
    static let maxScrollSpeed: CGFloat = 800

    /// How fast the list scrolls while the row is held at `rowTop`, all in the same space: in
    /// points a second, negative up, 0 away from the edges, growing to `maxScrollSpeed` as the
    /// row's edge reaches the list's. A row that cannot go further up or down stops it that way.
    static func scrollSpeed(
        rowTop: CGFloat, rowHeight: CGFloat, visibleTop: CGFloat, visibleBottom: CGFloat,
        canGoUp: Bool, canGoDown: Bool
    ) -> CGFloat {
        let up = depth(rowTop - visibleTop)
        let down = depth(visibleBottom - (rowTop + rowHeight))
        if up > 0, canGoUp { return -maxScrollSpeed * up }
        if down > 0, canGoDown { return maxScrollSpeed * down }
        return 0
    }

    /// How far into the scroll zone an edge `distance` from the list's edge is, from 0 to 1.
    private static func depth(_ distance: CGFloat) -> CGFloat {
        min(max((scrollZone - distance) / scrollZone, 0), 1)
    }

    /// The scroll offset `by` points on from `offset`, kept between the content's ends.
    static func scrolledOffset(from offset: CGFloat, by delta: CGFloat, lowest: CGFloat, highest: CGFloat) -> CGFloat {
        min(max(offset + delta, lowest), max(lowest, highest))
    }

    /// How far down the list the held row of a setlist's view may be drawn from (8.3), given the
    /// card's top from the list's top (negative once scrolled above it): up into the `gap` above
    /// the card, where its shadow falls, but not over what stands above the gap, and never above
    /// the list's top, where what scrolls is cut.
    static func reachTop(cardTop: CGFloat, gap: CGFloat) -> CGFloat {
        max(cardTop - gap, 0)
    }

    /// Where the held row comes to rest when let go: its place nearest the finger.
    static func settleOffset(from start: Int, travel: CGFloat, rowHeight: CGFloat, count: Int) -> CGFloat {
        CGFloat(place(from: start, travel: travel, rowHeight: rowHeight, count: count) - start) * rowHeight
    }
}
