import Testing
@testable import Metronome

struct TimeSignatureTests {
    @Test func listsTheEightSignaturesInOrder() {
        #expect(TimeSignature.allCases.map(\.rawValue) == ["2/4", "3/4", "4/4", "5/4", "6/8", "7/8", "9/8", "12/8"])
    }

    @Test func beatsPerBarIsTheTopNumber() {
        #expect(TimeSignature.allCases.map(\.beatsPerBar) == [2, 3, 4, 5, 6, 7, 9, 12])
    }

    @Test func hintsMatchThePicker() {
        #expect(TimeSignature.allCases.map(\.hint) == ["March", "Waltz", "Common", "Odd", "Compound", "Odd", "Compound", "Compound"])
    }
}

@MainActor
struct TimeSignatureChoicesTests {
    @Test func aRowThatOpensInPlaceSaysWhetherItIsOpen() {
        #expect(TimeSignatureChoices.spokenValue(.sevenEight, isOpen: false) == "7/8, collapsed")
        #expect(TimeSignatureChoices.spokenValue(.sevenEight, isOpen: true) == "7/8, expanded")
    }

    @Test func eachChoiceReadsTheSignatureWithItsHint() {
        #expect(TimeSignatureChoices.spokenLabel(.sevenEight) == "7/8, Odd")
        #expect(TimeSignatureChoices.spokenLabel(.twelveEight) == "12/8, Compound")
    }
}

/// The rhythm sheet (6.6): 64 pt signatures, and 68 pt tiles in one row or 44 pt in two.
@MainActor
struct RhythmSheetTests {
    @Test func theSheetsSignaturesAndTilesHaveTheirSizes() {
        #expect(RhythmSheet.optionHeight == 64)
        #expect(RhythmSheet.signatureSize == 26)
        #expect(AccentTiles.singleRowTileHeight == 68)
        #expect(AccentTiles.height(forBeats: 7, singleRowTileHeight: AccentTiles.singleRowTileHeight) == 68)
        #expect(AccentTiles.height(forBeats: 12, singleRowTileHeight: AccentTiles.singleRowTileHeight) == 98)
    }

    @Test func nineAndTwelveBeatsWrapIntoTwoEqualRows() {
        #expect(AccentTiles.rows(forBeats: 7) == [[1, 2, 3, 4, 5, 6, 7]])
        #expect(AccentTiles.rows(forBeats: 9).map(\.count) == [5, 4])
        #expect(AccentTiles.rows(forBeats: 12).map(\.count) == [6, 6])
    }
}

/// The tempo controls' row (6.3, 6.8): the pill and the chip share what −, + and the gaps leave.
@MainActor
struct TempoControlsTests {
    @Test func thePillAndTheChipAre100OnTheDesignPhone() {
        #expect(TempoControls.partWidth(rowWidth: 342, buttonSize: 56) == 100)
    }

    @Test func onA320ScreenWithCompactControlsTheyAre81() {
        #expect(TempoControls.partWidth(rowWidth: 288, buttonSize: 48) == 81)
    }
}

/// In the song editor the choices take the accent tiles' place while the time signature row is
/// open.
struct AccentsAreaTests {
    @Test func theChoicesAreAsTallAsTwoRowsOfTiles() {
        // Two rows of 44 pt choices with 10 pt between them, as two rows of tiles.
        #expect(AccentTiles.choiceHeight == 44)
        #expect(AccentTiles.choicesHeight == 98)
        #expect(AccentTiles.height(forBeats: 9, singleRowTileHeight: 64) == AccentTiles.choicesHeight)
    }

    @Test func theChoicesStandTenPointsUnderTheRow() {
        // The editor's groups are 26 pt apart: the choices start 16 pt above the accents' label.
        #expect(AccentTiles.choicesGap == 10)
        #expect(AccentTiles.choicesLift(sectionGap: 26) == 16)
    }

    @Test func theChoicesEndAboveTheTilesInEverySignature() {
        // From the row's bottom: 10 + 98 for the choices; 26 + the 12 pt label (over 14 pt
        // tall) + 10 + the tiles for the accents, so nothing below the accents moves.
        let labelHeight = 14.0
        for signature in TimeSignature.allCases {
            let tiles = AccentTiles.height(forBeats: signature.beatsPerBar, singleRowTileHeight: 64)
            #expect(AccentTiles.choicesGap + AccentTiles.choicesHeight <= 26 + labelHeight + 10 + tiles)
        }
    }
}
