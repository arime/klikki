import CoreGraphics
import Testing
@testable import Metronome

/// Heights are inside the safe area. The header with the 4 pt below it, the tempo controls, the
/// 16 pt below them and the dock take 352 pt, or 338 pt when compact; the dial block takes 0.952
/// of the dial's diameter and the 28 pt dot row (6.8).
struct MetronomeLayoutTests {
    private func layout(width: CGFloat = 390, height: CGFloat, inset: Bool = true) -> MetronomeLayout {
        MetronomeLayout(width: width, height: height, hasBottomInset: inset)
    }

    /// Everything on the screen, top to bottom, fits in the height.
    private func fits(_ layout: MetronomeLayout, in height: CGFloat) -> Bool {
        layout.fixedHeight + 2 * layout.dialGap + layout.dialBlockHeight + layout.bottomPadding <= height + 0.001
    }

    @Test func theFixedPartsTake352Or338() {
        #expect(layout(height: 763).fixedHeight == 352)
        #expect(layout(width: 320, height: 548, inset: false).fixedHeight == 338)
    }

    @Test func theDialBlockIsTheDialToTheDotRowAndTheRow() {
        #expect(abs(MetronomeLayout.dialBlockHeight(dialDiameter: 312) - 325.024) < 0.001)
        #expect(abs(layout(height: 763).dotRowTop - 297.024) < 0.001)
    }

    @Test func anIPhone17ProGetsTheFullDialAndGapsOf50AndAHalf() {
        let layout = layout(width: 402, height: 778)
        #expect(layout.dialDiameter == 312)
        #expect(!layout.isCompact)
        #expect(layout.controlsHeight == 56)
        #expect(layout.controlsBottomGap == 16)
        #expect(abs(layout.dialGap - 50.5) < 0.05)
    }

    @Test func theDesignPhoneGetsTheFullDialAndGapsOf43() {
        let layout = layout(width: 390, height: 763)
        #expect(layout.dialDiameter == 312)
        #expect(!layout.isCompact)
        #expect(abs(layout.dialGap - 43) < 0.05)
    }

    @Test func anIPhoneSEGetsA242Dial() {
        let layout = layout(width: 375, height: 647, inset: false)
        #expect(layout.bottomPadding == 16)
        #expect(!layout.isCompact)
        #expect(layout.dialDiameter == 242)
        #expect(abs(layout.dialGap - 10.3) < 0.05)
        #expect(layout.dialGap >= 10)
    }

    @Test func displayZoomIsCompactWithA153Dial() {
        let layout = layout(width: 320, height: 548, inset: false)
        #expect(layout.sideMargin == 16)
        #expect(layout.isCompact)
        #expect(layout.controlsHeight == 48)
        #expect(layout.controlsBottomGap == 10)
        #expect(layout.dialDiameter == 153)
        #expect(abs(layout.dialGap - 10.2) < 0.05)
    }

    @Test func theDialIsNeverLargerThan312() {
        #expect(layout(width: 440, height: 900).dialDiameter == 312)
        #expect(layout(width: 440, height: 900).dialGap > 50.5)
    }

    @Test func theGapsShrinkTo10BeforeTheDial() {
        // 352 + 325.024 + 20 = 697.024 fits the full dial with 10 pt gaps.
        let atTen = layout(height: 697.1)
        #expect(atTen.dialDiameter == 312)
        #expect(abs(atTen.dialGap - 10) < 0.1)

        let shorter = layout(height: 688)
        #expect(shorter.dialDiameter == 302)
        #expect(shorter.dialGap >= 10)
    }

    @Test func theDialShrinksTo200BeforeTheControlsTurnCompact() {
        // 352 + 20 + 190.4 + 28 = 590.4 is the shortest roomy height.
        let smallestRoomy = layout(height: 590.4)
        #expect(smallestRoomy.dialDiameter == 200)
        #expect(!smallestRoomy.isCompact)

        let compact = layout(height: 590)
        #expect(compact.isCompact)
        #expect(compact.dialDiameter < 215)
    }

    @Test func theDialIsNeverWiderThanTheMargins() {
        let narrow = layout(width: 300, height: 900)
        #expect(narrow.dialDiameter == 268)
    }

    @Test func everythingFitsOnEveryPhone() {
        for width: CGFloat in [320, 375, 390, 402, 440] {
            for height in stride(from: CGFloat(450), through: 960, by: 5) {
                for inset in [true, false] {
                    let layout = layout(width: width, height: height, inset: inset)
                    let label = "\(width) × \(height), inset \(inset)"
                    #expect(fits(layout, in: height), "\(label)")
                    #expect(layout.dialDiameter <= MetronomeLayout.maximumDial, "\(label)")
                    #expect(layout.dialDiameter == layout.dialDiameter.rounded(.down), "\(label)")
                    if layout.dialDiameter > MetronomeLayout.minimumDial {
                        #expect(layout.dialGap >= MetronomeLayout.leastDialGap - 0.001, "\(label)")
                    }
                }
            }
        }
    }

    @Test func theDialNeverCollapses() {
        #expect(layout(width: 375, height: 300, inset: false).dialDiameter == 40)
    }

    @Test func sideMarginsNarrowBelow360() {
        #expect(layout(width: 320, height: 763).sideMargin == 16)
        #expect(layout(width: 359, height: 763).sideMargin == 16)
        #expect(layout(width: 360, height: 763).sideMargin == 24)
        #expect(layout(width: 402, height: 763).sideMargin == 24)
    }

    /// The library's lists use the metronome screen's margins (8).
    @Test func theLibraryGetsTheSameSideMargins() {
        #expect(MetronomeLayout.sideMargin(forWidth: 359) == 16)
        #expect(MetronomeLayout.sideMargin(forWidth: 360) == 24)
    }
}
