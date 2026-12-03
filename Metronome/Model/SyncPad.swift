/// Sync mode's two tap pads, and the beats each flashes on while the click plays (6.13): Tap tempo
/// on every beat, Tap on beat 1 on each bar's first beat. A dimmed pad does not flash, so Tap on
/// beat 1 stays still while a tap on it cannot count.
enum SyncPad {
    case tapTempo
    case tapOnBeat1

    func flashes(onBeat beat: Int, canTapDownbeat: Bool) -> Bool {
        switch self {
        case .tapTempo: true
        case .tapOnBeat1: beat == 1 && canTapDownbeat
        }
    }
}
