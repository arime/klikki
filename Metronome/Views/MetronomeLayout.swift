import CoreGraphics

/// Fits the metronome screen into the height inside the safe area (specification 6.8). The
/// header and the dock never change; the dial block, the dial with its beat dots, stands between
/// the header and the tempo controls with equal gaps above and below it, which take the spare
/// height. On a shorter screen the gaps shrink to 10 pt, then the dial to 200 pt, then the
/// controls turn compact, and then the dial shrinks as far as it must. The layout is the same in
/// every mode and every time signature.
struct MetronomeLayout: Equatable {
    let sideMargin: CGFloat
    /// The margin kept below the dock on phones without a home indicator.
    let bottomPadding: CGFloat
    /// A whole number of points.
    let dialDiameter: CGFloat
    /// The tempo controls' row, and its round buttons: 56 pt, or 48 pt when compact.
    let controlsHeight: CGFloat
    /// Between the tempo controls and the dock: 16 pt, or 10 pt when compact.
    let controlsBottomGap: CGFloat
    /// Above the dial, from the header, and below the beat dots, to the tempo controls.
    let dialGap: CGFloat
    let isCompact: Bool

    /// The header: 8 pt above its 40 pt row, and the row.
    static let headerHeight: CGFloat = 48
    /// The gap between the header and the dial block's upper gap.
    static let headerBottomGap: CGFloat = 4
    /// 228 pt on every phone and in both modes (6.7).
    static let dockHeight: CGFloat = 228
    static let maximumDial: CGFloat = 312
    /// The dial shrinks this far before the controls turn compact.
    static let roomyMinimumDial: CGFloat = 200
    /// A safety floor only; the smallest supported iPhone gets 161 pt.
    static let minimumDial: CGFloat = 40
    /// The least gap above the dial and below the dots, roomy and compact.
    static let leastDialGap: CGFloat = 10
    static let roomyControlsHeight: CGFloat = 56
    static let compactControlsHeight: CGFloat = 48
    static let roomyControlsBottomGap: CGFloat = 16
    static let compactControlsBottomGap: CGFloat = 10
    /// Screens narrower than this get the narrow side margins.
    static let narrowWidth: CGFloat = 360
    static let narrowSideMargin: CGFloat = 16

    /// The top of the beat dots' row, in dial diameters below the dial's top (6.5).
    static let dotRowTopRatio: CGFloat = 0.952
    /// The beat dots' row, which does not scale with the dial: as tall as the tallest sounding dot,
    /// in every signature, so the dial never moves when the signature changes.
    static let dotRowHeight: CGFloat = 28

    /// Absorbs floating-point error, so that a dial that fits exactly is not lost by rounding.
    private static let tolerance: CGFloat = 0.001

    /// The dial with its beat dots: down to the top of the dot row, and the row.
    static func dialBlockHeight(dialDiameter: CGFloat) -> CGFloat {
        dotRowTopRatio * dialDiameter + dotRowHeight
    }

    var dialBlockHeight: CGFloat { Self.dialBlockHeight(dialDiameter: dialDiameter) }

    /// The top of the beat dots' row below the dial's top.
    var dotRowTop: CGFloat { Self.dotRowTopRatio * dialDiameter }

    /// The header, the tempo controls with the gap below them, and the dock.
    var fixedHeight: CGFloat {
        Self.headerHeight + Self.headerBottomGap + controlsHeight + controlsBottomGap + Self.dockHeight
    }

    /// The side margin of a screen this wide: narrower below 360 pt. The library uses it too (8).
    static func sideMargin(forWidth width: CGFloat) -> CGFloat {
        width < narrowWidth ? narrowSideMargin : Theme.sideMargin
    }

    /// `height` is inside the safe area.
    init(width: CGFloat, height: CGFloat, hasBottomInset: Bool) {
        sideMargin = Self.sideMargin(forWidth: width)
        // Phones with a home indicator already have a margin below the dock.
        bottomPadding = hasBottomInset ? 0 : 16
        let available = height - bottomPadding
        // Never wider than the space between the margins.
        let widest = min(Self.maximumDial, width - 2 * sideMargin)

        /// The dial that fills what the fixed parts leave with the least gaps, before rounding.
        func spareDial(controls: CGFloat, belowControls: CGFloat) -> CGFloat {
            let fixed = Self.headerHeight + Self.headerBottomGap + controls + belowControls + Self.dockHeight
            return (available - fixed - 2 * Self.leastDialGap - Self.dotRowHeight) / Self.dotRowTopRatio
        }

        let roomyDial = spareDial(controls: Self.roomyControlsHeight, belowControls: Self.roomyControlsBottomGap)
        let dial: CGFloat
        if roomyDial + Self.tolerance >= Self.roomyMinimumDial {
            isCompact = false
            controlsHeight = Self.roomyControlsHeight
            controlsBottomGap = Self.roomyControlsBottomGap
            dial = min(widest, roomyDial)
        } else {
            isCompact = true
            controlsHeight = Self.compactControlsHeight
            controlsBottomGap = Self.compactControlsBottomGap
            let compactDial = spareDial(controls: controlsHeight, belowControls: controlsBottomGap)
            dial = min(widest, max(Self.minimumDial, compactDial))
        }
        dialDiameter = (dial + Self.tolerance).rounded(.down)
        let fixed = Self.headerHeight + Self.headerBottomGap + controlsHeight + controlsBottomGap + Self.dockHeight
        dialGap = (available - fixed - Self.dialBlockHeight(dialDiameter: dialDiameter)) / 2
    }
}
