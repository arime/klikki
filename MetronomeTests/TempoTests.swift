import Testing
@testable import Metronome

struct TempoTests {
    @Test func clampsToTheRange() {
        #expect(Tempo.clamp(10) == 30)
        #expect(Tempo.clamp(999) == 270)
        #expect(Tempo.clamp(120) == 120)
        #expect(Tempo.defaultBPM == 120)
    }

    @Test func theRangeIs30To270() {
        #expect(Tempo.range == 30...270)
        #expect(Tempo.clamp(271) == 270)
        #expect(Tempo.clamp(29) == 30)
    }

    @Test func arcFractionIsLinearOverTheRange() {
        #expect(Tempo.arcFraction(for: 30) == 0)
        #expect(Tempo.arcFraction(for: 270) == 1)
        #expect(Tempo.arcFraction(for: 150) == 0.5)
        #expect(Tempo.bpm(forArcFraction: 0.5) == 150)
    }

    @Test func arcFractionOutsideTheArcClamps() {
        #expect(Tempo.bpm(forArcFraction: -1) == 30)
        #expect(Tempo.bpm(forArcFraction: 2) == 270)
        #expect(Tempo.arcFraction(for: 288) == 1)
    }

    @Test func everyBPMSurvivesARoundTripThroughTheArc() {
        #expect((30...270).allSatisfy { Tempo.bpm(forArcFraction: Tempo.arcFraction(for: $0)) == $0 })
    }

    @Test func aTurnOfTheDialIs1Point125DegreesPerBPM() {
        // A quarter turn, 90 of the arc's 270 degrees, moves 80 BPM.
        var turn = DialDrag(startFraction: Tempo.arcFraction(for: 100), dx: 120, dy: 0, dialDiameter: 300)
        #expect(Tempo.bpm(forArcFraction: turn.move(dx: 0, dy: 120)) == 180)
    }
}

/// The dial's scale (6.2): a tick on every 5 BPM, every fourth one long, 150 at the top.
struct DialScaleTests {
    @Test func fortyNineTicksStandOnTempos() {
        let tempos = DialGeometry.tickTempos
        #expect(tempos.count == 49)
        #expect(tempos.first == 30)
        #expect(tempos.last == 270)
        #expect(tempos.dropFirst().first == 35)
        #expect(abs(DialGeometry.arcSweepDegrees / Double(tempos.count - 1) - 5.625) < 1e-9)
    }

    @Test func everyFourthTickFromTheFirstIsLong() {
        let long = DialGeometry.tickTempos.filter(DialGeometry.isLongTick)
        #expect(long == [30, 50, 70, 90, 110, 130, 150, 170, 190, 210, 230, 250, 270])
    }

    @Test func theTopTickIs150AndLong() {
        #expect(DialGeometry.pointerDegrees(for: 150) == 0)
        #expect(DialGeometry.isLongTick(tempo: 150))
    }

    @Test func thePointerStandsAtTheArcsEndsAndTop() {
        #expect(DialGeometry.pointerDegrees(for: 30) == -135)
        #expect(DialGeometry.pointerDegrees(for: 150) == 0)
        #expect(DialGeometry.pointerDegrees(for: 270) == 135)
    }

    @Test func aTickIsLitAtOrBelowTheTempo() {
        #expect(DialGeometry.isLitTick(tempo: 120, bpm: 120))
        #expect(DialGeometry.isLitTick(tempo: 120, bpm: 124))
        #expect(!DialGeometry.isLitTick(tempo: 125, bpm: 124))
        #expect(DialGeometry.isLitTick(tempo: 30, bpm: 30))
        #expect(DialGeometry.tickTempos.allSatisfy { DialGeometry.isLitTick(tempo: $0, bpm: 270) })
    }
}

struct DialGeometryTests {
    private func isClose(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 1e-9 }

    @Test func mapsTouchAngleToArcFraction() {
        #expect(isClose(DialGeometry.arcFraction(dx: 0, dy: -1), 0.5))
        #expect(isClose(DialGeometry.arcFraction(dx: -1, dy: 0), 1.0 / 6))
        #expect(isClose(DialGeometry.arcFraction(dx: 1, dy: 0), 5.0 / 6))
    }

    @Test func touchesInTheGapClampToTheNearerEnd() {
        #expect(DialGeometry.arcFraction(dx: -0.1, dy: 1) == 0)
        #expect(DialGeometry.arcFraction(dx: 0.1, dy: 1) == 1)
    }

    @Test func theDialNumberIs99OnThe312Dial() {
        #expect(DialGeometry.designDial == 312)
        #expect(DialGeometry.numberSize(dialDiameter: 312) == 99)
    }

    @Test func theDialNumberScalesWithTheDial() {
        #expect(DialGeometry.numberSize(dialDiameter: 156) == 49.5)
        #expect(abs(DialGeometry.numberSize(dialDiameter: 242) - 76.788) < 0.001)
    }

    @Test func aTurnCanStartAnywhereOnTheDial() {
        #expect(DialGeometry.startsDrag(dx: 0, dy: 0, dialDiameter: 300) == true)
        #expect(DialGeometry.startsDrag(dx: 0, dy: -60, dialDiameter: 300) == true)
        #expect(DialGeometry.startsDrag(dx: 165, dy: 0, dialDiameter: 300) == true)
        #expect(DialGeometry.startsDrag(dx: 166, dy: 0, dialDiameter: 300) == false)
    }

    @Test func theDeadZoneScalesWithTheDial() {
        #expect(isClose(DialGeometry.deadZoneRadius(dialDiameter: 300), 30))
        #expect(isClose(DialGeometry.deadZoneRadius(dialDiameter: 150), 15))
    }
}

struct DialDragTests {
    private func isClose(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 1e-9 }

    private func drag(_ startFraction: Double, _ dx: Double, _ dy: Double) -> DialDrag {
        DialDrag(startFraction: startFraction, dx: dx, dy: dy, dialDiameter: 300)
    }

    @Test func aTouchThatDoesNotMoveChangesNothing() {
        var turn = drag(0.4, 120, 0)
        #expect(isClose(turn.move(dx: 120, dy: 0), 0.4))
    }

    @Test func theDialTurnsByTheAngleTravelledWhereverTheDragBegan() {
        // From 3 o'clock a quarter turn clockwise to 6 o'clock: 90 of the arc's 270 degrees.
        var fromRight = drag(0.2, 120, 0)
        #expect(isClose(fromRight.move(dx: 0, dy: 120), 0.2 + 90.0 / 270))
        // The same quarter turn begun at 9 o'clock gives the same change.
        var fromLeft = drag(0.2, -120, 0)
        #expect(isClose(fromLeft.move(dx: 0, dy: -120), 0.2 + 90.0 / 270))
    }

    @Test func aTurnCloseToTheCentreCountsTheSameAngle() {
        // On the number, 40 pt out: the same quarter turn gives the same change.
        var turn = drag(0.2, 40, 0)
        #expect(isClose(turn.move(dx: 0, dy: 40), 0.2 + 90.0 / 270))
    }

    @Test func anticlockwiseSlowsDown() {
        var turn = drag(0.5, 0, -120)
        #expect(isClose(turn.move(dx: -120, dy: 0), 0.5 - 90.0 / 270))
    }

    @Test func crossingSixOClockIsASmallStep() {
        var turn = drag(0.5, 10, 120)
        let moved = turn.move(dx: -10, dy: 120)
        #expect(moved > 0.5)
        #expect(moved < 0.55)
    }

    @Test func itStopsAtTheEndsAndTurnsBackAtOnce() {
        var turn = drag(0.9, 0, -120)
        #expect(turn.move(dx: 120, dy: 0) == 1)
        #expect(isClose(turn.move(dx: 0, dy: -120), 1 - 90.0 / 270))
    }

    @Test func theDeadZoneChangesNothing() {
        // Through the centre from 12 o'clock to 6 o'clock would be half a turn by angle.
        var turn = drag(0.5, 0, -40)
        #expect(isClose(turn.move(dx: 0, dy: -10), 0.5))
        #expect(isClose(turn.move(dx: 0, dy: 10), 0.5))
        #expect(isClose(turn.move(dx: 0, dy: 40), 0.5))
    }

    @Test func leavingTheDeadZoneCarriesOnWithoutAJump() {
        var turn = drag(0.5, 0, -40)
        turn.move(dx: 0, dy: 0)
        // Out at 3 o'clock: the first point outside only sets the angle.
        #expect(isClose(turn.move(dx: 40, dy: 0), 0.5))
        // Then a quarter turn clockwise counts as usual.
        #expect(isClose(turn.move(dx: 0, dy: 40), 0.5 + 90.0 / 270))
    }

    @Test func aTurnThatStartsInTheDeadZoneBeginsWhenItLeaves() {
        var turn = drag(0.5, 5, 0)
        #expect(isClose(turn.move(dx: 40, dy: 0), 0.5))
        #expect(isClose(turn.move(dx: 0, dy: 40), 0.5 + 90.0 / 270))
    }
}

struct TempoTextTests {
    @Test func atMostAsManyDigitsAsTheFastestTempo() {
        #expect(TempoText.maxDigits == String(Tempo.range.upperBound).count)
        #expect(TempoText.filtered("1205") == "120")
    }

    @Test func onlyDigitsAreKept() {
        #expect(TempoText.filtered("1a2.4") == "124")
        #expect(TempoText.filtered(" 9-6\n") == "96")
        #expect(TempoText.filtered("abc") == "")
        // Digits of other scripts, as a paste could bring, are not the number pad's.
        #expect(TempoText.filtered("١٢٠") == "")
        #expect(TempoText.filtered("１２０") == "")
    }

    @Test func theFirstDigitTypedReplacesTheTempoShown() {
        // The cursor stands after the tempo, so a digit arrives at the end.
        #expect(TempoText.firstEdit("1209", shown: "120") == "9")
        #expect(TempoText.firstEdit("12095", shown: "120") == "95")
        // A paste after it keeps only its digits.
        #expect(TempoText.firstEdit("120abc", shown: "120") == "")
        #expect(TempoText.firstEdit("120a1b", shown: "120") == "1")
        // Deleting edits the tempo shown, as does a digit put elsewhere.
        #expect(TempoText.firstEdit("12", shown: "120") == "12")
        #expect(TempoText.firstEdit("1520", shown: "120") == "152")
    }

    @Test func nothingTypedLeavesTheTempoItHad() {
        #expect(TempoText.committed("", before: 133) == 133)
        #expect(TempoText.committed("x", before: 133) == 133)
    }

    @Test func aTempoInTheRangeIsSetAsTyped() {
        #expect(TempoText.committed("174", before: 120) == 174)
        #expect(TempoText.committed(String(Tempo.range.lowerBound), before: 120) == Tempo.range.lowerBound)
        #expect(TempoText.committed(String(Tempo.range.upperBound), before: 120) == Tempo.range.upperBound)
    }

    @Test func aTempoOutsideTheRangeGoesToTheNearestEnd() {
        #expect(TempoText.committed("999", before: 120) == Tempo.range.upperBound)
        #expect(TempoText.committed("271", before: 120) == 270)
        #expect(TempoText.committed("300", before: 120) == 270)
        #expect(TempoText.maxDigits == 3)
        #expect(TempoText.committed("29", before: 120) == Tempo.range.lowerBound)
        #expect(TempoText.committed("0", before: 120) == Tempo.range.lowerBound)
        #expect(TempoText.committed("007", before: 120) == Tempo.range.lowerBound)
    }
}

@MainActor
struct InlineEditorsTests {
    @Test func typingCommitsOnlyWhenTheFieldCloses() {
        let editors = InlineEditors()
        var set: [Int] = []
        editors.beginTempo(current: 120) { set.append($0) }
        #expect(editors.open == .tempo)
        #expect(editors.typedText == "120")
        editors.type("96")
        #expect(set.isEmpty)
        editors.close()
        #expect(set == [96])
        #expect(editors.open == nil)
    }

    @Test func discardingDropsATypedTempo() {
        let editors = InlineEditors()
        var set: [Int] = []
        editors.beginTempo(current: 120) { set.append($0) }
        editors.type("96")
        editors.discard()
        #expect(editors.open == nil)
        editors.close()
        #expect(set.isEmpty)
    }

    @Test func theFieldKeepsDigitsAlone() {
        let editors = InlineEditors()
        editors.beginTempo(current: 120) { _ in }
        #expect(editors.type("1x4;05") == "140")
        #expect(editors.typedText == "140")
    }

    @Test func theFirstDigitReplacesTheTempoAndTheNextOnesAddToIt() {
        let editors = InlineEditors()
        editors.beginTempo(current: 120) { _ in }
        #expect(editors.type("1209") == "9")
        #expect(editors.type("96") == "96")
        #expect(editors.typedText == "96")
    }

    @Test func deletingFirstEditsTheTempoShown() {
        let editors = InlineEditors()
        editors.beginTempo(current: 120) { _ in }
        editors.type("12")
        #expect(editors.type("125") == "125")
    }

    @Test func anEmptyFieldSetsTheTempoItHad() {
        let editors = InlineEditors()
        var set: [Int] = []
        editors.beginTempo(current: 133) { set.append($0) }
        editors.type("")
        editors.close()
        #expect(set == [133])
    }

    @Test func aTempoOutOfRangeIsBroughtIn() {
        let editors = InlineEditors()
        var set: [Int] = []
        editors.beginTempo(current: 120) { set.append($0) }
        editors.type("999")
        editors.close()
        #expect(set == [Tempo.range.upperBound])
    }

    @Test func closingTwiceCommitsOnce() {
        let editors = InlineEditors()
        var set: [Int] = []
        editors.beginTempo(current: 120) { set.append($0) }
        editors.close()
        editors.close()
        #expect(set == [120])
    }

    @Test func openingTheTimeSignatureRowCommitsTheTempo() {
        let editors = InlineEditors()
        var set: [Int] = []
        editors.beginTempo(current: 120) { set.append($0) }
        editors.type("88")
        editors.toggleTimeSignature()
        #expect(set == [88])
        #expect(editors.open == .timeSignature)
    }

    @Test func typingATempoClosesTheTimeSignatureRow() {
        let editors = InlineEditors()
        editors.toggleTimeSignature()
        editors.beginTempo(current: 120) { _ in }
        #expect(editors.open == .tempo)
    }

    @Test func theRowClosesWhenTappedAgain() {
        let editors = InlineEditors()
        editors.toggleTimeSignature()
        editors.toggleTimeSignature()
        #expect(editors.open == nil)
    }

    @Test func anotherTempoControlCommitsTheTypedTempoFirst() {
        let editors = InlineEditors()
        var tempo = 120
        editors.beginTempo(current: tempo) { tempo = $0 }
        editors.type("140")
        // What + does: commit, then step from the committed tempo.
        editors.commitTyping()
        tempo += 1
        #expect(tempo == 141)
        #expect(editors.open == nil)
    }

    @Test func anotherTempoControlLeavesTheRowOpen() {
        let editors = InlineEditors()
        editors.toggleTimeSignature()
        editors.commitTyping()
        #expect(editors.open == .timeSignature)
    }

    // MARK: - The offset

    @Test func anOffsetOpensShownInSecondsAndCommitsInHundredths() {
        let editors = InlineEditors()
        var set: [Int] = []
        editors.beginOffset(current: 50, range: 0...22200) { set.append($0) }
        #expect(editors.open == .offset)
        #expect(editors.typedText == "0.50")
        #expect(editors.shownBefore == "0.50")
        #expect(editors.type("0.500") == "0")
        #expect(editors.type("0,") == "0.")
        #expect(editors.type("0.75") == "0.75")
        #expect(set.isEmpty)
        editors.close()
        #expect(set == [75])
        #expect(editors.open == nil)
    }

    @Test func anEmptyOrBareSeparatorOffsetSetsTheOffsetItHad() {
        let editors = InlineEditors()
        var set: [Int] = []
        editors.beginOffset(current: 48, range: 0...22200) { set.append($0) }
        editors.type("")
        editors.close()
        editors.beginOffset(current: 48, range: 0...22200) { set.append($0) }
        editors.type("0.48.")
        editors.type(".")
        editors.close()
        #expect(set == [48, 48])
    }

    @Test func anOffsetPastTheFileGoesToItsEnd() {
        let editors = InlineEditors()
        var set: [Int] = []
        editors.beginOffset(current: 48, range: 0...420) { set.append($0) }
        editors.type("9")
        editors.close()
        #expect(set == [420])
    }

    @Test func typingTheOffsetCommitsATypedTempoAndTheOtherWayRound() {
        let editors = InlineEditors()
        var tempos: [Int] = []
        var offsets: [Int] = []
        editors.beginTempo(current: 120) { tempos.append($0) }
        editors.type("96")
        editors.beginOffset(current: 48, range: 0...22200) { offsets.append($0) }
        #expect(tempos == [96])
        #expect(editors.open == .offset)
        editors.type("1.5")
        editors.beginTempo(current: 96) { tempos.append($0) }
        #expect(offsets == [150])
        #expect(editors.open == .tempo)
    }

    @Test func anotherOffsetControlCommitsTheTypedOffsetFirst() {
        let editors = InlineEditors()
        var offset = 48
        editors.beginOffset(current: offset, range: 0...22200) { offset = $0 }
        editors.type("1")
        // What the offset's + does: commit, then step from the committed offset.
        editors.commitTyping()
        offset += 1
        #expect(offset == 101)
        #expect(editors.open == nil)
    }

    @Test func discardingDropsATypedOffset() {
        let editors = InlineEditors()
        var set: [Int] = []
        editors.beginOffset(current: 48, range: 0...22200) { set.append($0) }
        editors.type("2")
        editors.discard()
        editors.close()
        #expect(set.isEmpty)
    }

    @Test func closingTheRowSetsNoTempo() {
        let editors = InlineEditors()
        var set: [Int] = []
        editors.beginTempo(current: 120) { set.append($0) }
        editors.close()
        editors.toggleTimeSignature()
        editors.close()
        #expect(set == [120])
    }
}
