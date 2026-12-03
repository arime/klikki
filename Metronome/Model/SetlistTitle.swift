import CoreGraphics

/// Where a setlist's view shows its name (8.3): large on a row of its own at the top of what
/// scrolls, and small in the top row once that row has scrolled out of sight.
enum SetlistTitle {
    /// True once the large title has gone wholly under the top row: when the list has scrolled
    /// `scrolled` points from its top, as far as `titleBottom`, the large title's bottom edge
    /// measured from the top of the list's content, which is where the list is cut below the
    /// top row. Nothing shows small before the title has been measured.
    static func showsSmallTitle(scrolled: CGFloat, titleBottom: CGFloat) -> Bool {
        titleBottom > 0 && scrolled >= titleBottom
    }
}
