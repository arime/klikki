import CoreGraphics

/// Sync mode's sizes (6.13). The sheet is as tall as its content (`fittedHeight`), up to the
/// large sheet's height. The tap pads are each half the width less the 10 pt between them, and as
/// tall as they are wide, up to 160 pt; they never grow to fill height. The playback card is the
/// full-size card where that leaves the pads at least 120 pt, and the compact card
/// elsewhere; where even the compact card leaves the pads less, they shrink, down to 72 pt, and
/// below that the area between the header and the card scrolls.
struct SyncModeLayout {
    enum Card: Equatable {
        /// 188 pt, with the file-name row.
        case full
        /// 136 pt, without the file-name row.
        case compact
    }

    let sideMargin: CGFloat
    let bottomPadding: CGFloat
    /// The content's height with the pads at their full size and the full card, inside the bottom
    /// safe area: the sheet's height less that area, where it fits.
    let fittedHeight: CGFloat
    let card: Card
    let padHeight: CGFloat
    /// How far the area between the header and the playback card scrolls; 0 when it fits.
    let scrollOverflow: CGFloat
    /// The keyboard's room the pads could not give while a tempo is typed. Where the area
    /// scrolls it is added below the parts, so the steppers scroll up above the keyboard;
    /// whether the area scrolls never depends on it, so the field is not laid out anew.
    let keyboardOverflow: CGFloat
    /// The hand icon is left out on a short pad.
    let showsHandIcon: Bool

    /// The sheet's title row: room for the grabber above it, then `Sync` and the file name.
    static let headerHeight: CGFloat = 78
    static let headerTopGap: CGFloat = 28
    /// Between the title row and the tap pads.
    static let padTopGap: CGFloat = 24
    /// Between the two pads, and between the two steppers.
    static let padSpacing: CGFloat = 10
    /// Between the tap pads and the steppers.
    static let padGap: CGFloat = 28
    /// The label, 8 and the 52 pt pill.
    static let stepperHeight: CGFloat = 76
    static let stepperPillHeight: CGFloat = 52
    static let stepperLabelGap: CGFloat = 8
    static let countInTopGap: CGFloat = 28
    static let countInHeight: CGFloat = 44
    static let mixTopGap: CGFloat = 24
    static let mixHeight: CGFloat = 32
    /// The least space kept between the mix row and the playback card.
    static let cardTopGap: CGFloat = 28
    static let fullCardHeight: CGFloat = 188
    static let compactCardHeight: CGFloat = 136
    static let minimumPad: CGFloat = 72
    /// A pad's greatest height, and its height where it is at least as wide.
    static let maximumPad: CGFloat = 160
    static let handIconMinimumPad: CGFloat = 120
    /// The full card is used only where it leaves the pads their hand icon.
    static let fullCardMinimumPad: CGFloat = handIconMinimumPad

    static func cardHeight(_ card: Card) -> CGFloat {
        switch card {
        case .full: fullCardHeight
        case .compact: compactCardHeight
        }
    }

    /// From the steppers' lower edge to the playback card's: 344 pt with the full card, 292 with
    /// the compact one.
    static func belowSteppers(card: Card) -> CGFloat {
        countInTopGap + countInHeight + mixTopGap + mixHeight + cardTopGap + cardHeight(card)
    }

    /// Everything but the tap pads and the bottom padding: 362 pt plus the card.
    static func partsHeight(card: Card) -> CGFloat {
        headerHeight + padTopGap + padGap + stepperHeight + belowSteppers(card: card)
    }

    /// The least space between the Tempo stepper and the keyboard's bar while a tempo is typed.
    static let keyboardGap: CGFloat = 8

    /// While a tempo is typed the pads can be as short as this, as nobody taps them then.
    static let typingMinimumPad: CGFloat = 44

    /// `height` is the sheet's content inside the bottom safe area. `keyboardHeight` is how much
    /// of it the keyboard covers while a tempo is typed, 0 otherwise: the pads give up what the
    /// Tempo stepper needs to stand above it, down to `typingMinimumPad`, after any height spare
    /// above the card. The card and the scrolling are decided as without the keyboard.
    init(width: CGFloat, height: CGFloat, hasBottomInset: Bool, keyboardHeight: CGFloat = 0) {
        let sideMargin = width < MetronomeLayout.narrowWidth ? MetronomeLayout.narrowSideMargin : Theme.sideMargin
        self.sideMargin = sideMargin
        // Phones with a home indicator already have the design's bottom margin.
        let bottomPadding: CGFloat = hasBottomInset ? 0 : 16
        self.bottomPadding = bottomPadding

        let padWidth = (width - 2 * sideMargin - Self.padSpacing) / 2
        let fullPad = min(padWidth, Self.maximumPad)
        fittedHeight = Self.partsHeight(card: .full) + fullPad + bottomPadding

        let room = height - bottomPadding
        let fullFree = room - Self.partsHeight(card: .full)
        let card: Card = fullFree >= min(fullPad, Self.fullCardMinimumPad) ? .full : .compact
        self.card = card
        let free = room - Self.partsHeight(card: card)
        let spare = max(0, free - fullPad)
        scrollOverflow = max(0, Self.minimumPad - free)
        let padHeight = min(max(Self.minimumPad, free), fullPad)

        let keyboardRoom = keyboardHeight > 0
            ? max(0, keyboardHeight + Self.keyboardGap - Self.belowSteppers(card: card) - spare - bottomPadding)
            : 0
        let typingPad = min(padHeight, max(Self.typingMinimumPad, padHeight - keyboardRoom))
        keyboardOverflow = keyboardRoom - (padHeight - typingPad)
        self.padHeight = typingPad
        showsHandIcon = typingPad >= Self.handIconMinimumPad
    }
}
