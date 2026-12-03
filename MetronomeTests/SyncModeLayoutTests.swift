import CoreGraphics
import Testing
@testable import Metronome

/// Heights are the sheet's content (inside the bottom safe area). Without the tap pads Sync mode's
/// parts take 362 pt plus the playback card; the pads are as tall as they are wide, up to 160 pt.
struct SyncModeLayoutTests {
    private func syncMode(
        width: CGFloat = 375, height: CGFloat, hasBottomInset: Bool = false, keyboardHeight: CGFloat = 0
    ) -> SyncModeLayout {
        SyncModeLayout(width: width, height: height, hasBottomInset: hasBottomInset, keyboardHeight: keyboardHeight)
    }

    // MARK: - Sync mode (6.13)
    // The large sheet's content, measured in the simulator, is 778 pt on an iPhone 17 Pro (above the
    // home indicator's 34 pt inset); on an iPhone SE the tallest the sheet gets leaves 624 pt. An
    // iPhone SE with Display Zoom (320 × 568 pt) is not measured; it is taken as 538 pt.

    @Test func thePartsWithoutThePadsTake362PlusTheCard() {
        // Title row 78, 24, pads, 28, steppers 76, 28, count-in 44, 24, mix 32, 28, card.
        #expect(SyncModeLayout.partsHeight(card: .full) == 550)
        #expect(SyncModeLayout.partsHeight(card: .compact) == 498)
        #expect(SyncModeLayout.belowSteppers(card: .full) == 344)
        #expect(SyncModeLayout.cardHeight(.full) == 188)
    }

    @Test func anIPhone17ProFitsTheSheetToTheContent() {
        let large = syncMode(width: 402, height: 778, hasBottomInset: true)
        #expect(large.fittedHeight == 710)
        // At the fitted height: 160 pt pads, the full card and nothing spare.
        let fitted = syncMode(width: 402, height: 710, hasBottomInset: true)
        #expect(fitted.card == .full)
        #expect(fitted.padHeight == 160)
        #expect(fitted.scrollOverflow == 0)
        #expect(fitted.showsHandIcon)
        // Taller, the pads do not grow.
        #expect(large.padHeight == 160)
        #expect(large.card == .full)
    }

    @Test func anIPhoneSEFallsBackToTheTallestSheetAndTheCompactCard() {
        // Square pads of 158.5 pt and the full card would need 724.5 pt; the tallest the sheet
        // gets there leaves 624 pt of content, measured in the simulator.
        let layout = syncMode(width: 375, height: 624)
        #expect(layout.fittedHeight == 724.5)
        #expect(layout.card == .compact)
        #expect(layout.padHeight == 110)
        #expect(layout.scrollOverflow == 0)
        #expect(layout.showsHandIcon == false)
    }

    @Test func anIPhoneSEWithDisplayZoomScrolls() {
        let layout = syncMode(width: 320, height: 538)
        #expect(layout.card == .compact)
        #expect(layout.padHeight == 72)
        #expect(layout.scrollOverflow == 48)
        #expect(layout.showsHandIcon == false)
        #expect(layout.sideMargin == 16)
    }

    @Test func padsAreAsTallAsTheyAreWideUpTo160() {
        // 375 pt wide: two pads of 158.5 pt and 10 pt between them in the 327 pt between the margins.
        #expect(syncMode(width: 375, height: 900).padHeight == 158.5)
        #expect(syncMode(width: 402, height: 900, hasBottomInset: true).padHeight == 160)
        #expect(syncMode(width: 440, height: 900, hasBottomInset: true).padHeight == 160)
    }

    @Test func theFullCardNeedsPadsOfAtLeast120() {
        let full = syncMode(width: 402, height: 670, hasBottomInset: true)
        #expect(full.card == .full)
        #expect(full.padHeight == 120)
        let compact = syncMode(width: 402, height: 669, hasBottomInset: true)
        #expect(compact.card == .compact)
        #expect(compact.padHeight == 160)
    }

    @Test func narrowPhonesGetTheNarrowMargins() {
        #expect(syncMode(width: 320, height: 538).sideMargin == 16)
        #expect(syncMode(width: 375, height: 624).sideMargin == Theme.sideMargin)
    }

    /// None of these leaves height spare above the card.
    @Test func syncModeFitsOrScrollsByTheRest() {
        let cases: [(width: CGFloat, height: CGFloat, inset: Bool)] = [
            (402, 710, true), (375, 624, false), (320, 538, false), (402, 670, true), (375, 600, false),
        ]
        for c in cases {
            let layout = syncMode(width: c.width, height: c.height, hasBottomInset: c.inset)
            let total = SyncModeLayout.partsHeight(card: layout.card) + layout.padHeight + layout.bottomPadding
            #expect(total == c.height + layout.scrollOverflow)
        }
    }

    // MARK: - Typing a tempo (6.11)

    @Test func whileATempoIsTypedThePadsGiveUpTheKeyboardsRoom() {
        // An iPhone 17 Pro at the fitted height: the keyboard covers 366 pt of the content, and
        // below the steppers are 344 pt.
        let typing = syncMode(width: 402, height: 710, hasBottomInset: true, keyboardHeight: 366)
        #expect(typing.padHeight == 130)
        #expect(typing.card == .full)
        #expect(typing.scrollOverflow == 0)
        #expect(typing.keyboardOverflow == 0)
    }

    @Test func theSpareHeightAboveTheCardGoesFirst() {
        // The large sheet on an iPhone 17 Pro has 68 pt spare above the card: the pads stay.
        let typing = syncMode(width: 402, height: 778, hasBottomInset: true, keyboardHeight: 366)
        #expect(typing.padHeight == 160)
    }

    @Test func onAnIPhoneSETheKeyboardLeavesThePadsAlone() {
        // The keyboard covers 300 pt; the steppers stand 308 pt above the screen's bottom edge.
        let typing = syncMode(width: 375, height: 624, keyboardHeight: 300)
        #expect(typing.padHeight == 110)
        #expect(typing.keyboardOverflow == 0)
    }

    @Test func theCardDoesNotChangeWhileATempoIsTyped() {
        let typing = syncMode(width: 402, height: 670, hasBottomInset: true, keyboardHeight: 366)
        #expect(typing.card == .full)
        #expect(typing.padHeight == 90)
    }

    @Test func whatThePadsCannotGiveIsKeptApartFromTheScrolling() {
        let short = syncMode(width: 375, height: 600, keyboardHeight: 366)
        #expect(short.padHeight == SyncModeLayout.typingMinimumPad)
        #expect(short.scrollOverflow == 0)
        #expect(short.keyboardOverflow == 24)
        // Display Zoom scrolls already; the steppers scroll up by what the pads cannot give.
        let zoomed = syncMode(width: 320, height: 538, keyboardHeight: 366)
        #expect(zoomed.padHeight == SyncModeLayout.typingMinimumPad)
        #expect(zoomed.scrollOverflow == 48)
        #expect(zoomed.keyboardOverflow == 38)
    }
}

/// Which pad flashes on which beat while the click plays in Sync mode (6.13).
struct SyncPadFlashTests {
    @Test func tapTempoFlashesOnEveryBeat() {
        for beat in 1...7 {
            #expect(SyncPad.tapTempo.flashes(onBeat: beat, canTapDownbeat: true))
            #expect(SyncPad.tapTempo.flashes(onBeat: beat, canTapDownbeat: false))
        }
    }

    @Test func tapOnBeat1FlashesOnBeat1Only() {
        #expect(SyncPad.tapOnBeat1.flashes(onBeat: 1, canTapDownbeat: true))
        for beat in 2...12 {
            #expect(SyncPad.tapOnBeat1.flashes(onBeat: beat, canTapDownbeat: true) == false)
        }
    }

    @Test func aDimmedTapOnBeat1DoesNotFlash() {
        // During the count-in, or with the file not playing, the pad is dimmed.
        #expect(SyncPad.tapOnBeat1.flashes(onBeat: 1, canTapDownbeat: false) == false)
    }
}
