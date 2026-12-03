import SwiftUI
import UniformTypeIdentifiers

/// Sync mode's full-size playback card (6.13): a surface-raised card, 188 pt tall, with Track
/// content laid out for Sync mode.
struct FullPlaybackCard: View {
    var body: some View {
        TrackContent()
            .padding(.top, 12)
            .padding(.horizontal, 16)
            .padding(.bottom, 18)
            .frame(maxWidth: .infinity)
            .frame(height: SyncModeLayout.fullCardHeight, alignment: .top)
            .background(Theme.surfaceRaised, in: RoundedRectangle(cornerRadius: Theme.sheetRadius, style: .continuous))
            .accessibilityElement(children: .contain)
    }
}

/// Track content (6.12, 6.13). On the dock: the file-name row at the top of the 70 pt content
/// row and the 22 pt progress bar at its bottom, both 6 pt in from the inner width's edges, above
/// the 68 pt transport row. On Sync mode's full-size card: the file's name, the 40 pt progress bar
/// and the transport row, 10 pt apart; there, on surface raised, the row has no pill, To the
/// beginning and To the end stand in Previous and Next song's places, and the parts drawn on
/// surface raised on the dock are surface selected.
struct TrackContent: View {
    @Environment(MetronomeModel.self) private var model
    /// On the dock; false on Sync mode's full-size card.
    var isOnDock = false

    private static let transportHeight: CGFloat = 68

    private var inSyncMode: Bool { !isOnDock }

    var body: some View {
        if isOnDock {
            VStack(spacing: DockLayout.rowGap) {
                VStack(spacing: 0) {
                    fileNameRow
                    Spacer(minLength: 0)
                    TrackProgressBar(style: .dock)
                }
                .padding(.horizontal, DockLayout.contentInset)
                .frame(height: DockLayout.contentRowHeight)
                transportRow
                    .padding(.horizontal, DockLayout.transportInset)
            }
        } else {
            VStack(spacing: 10) {
                fileNameRow
                TrackProgressBar(style: .card)
                syncTransportRow
            }
        }
    }

    /// The music note, 8 pt after it the file's name or `No track selected`, which takes the
    /// space left, and 8 pt after that one pill: `Sync`, or `Choose file` while the file is
    /// missing, for a song without a track and with nothing loaded and no loose track. The amber
    /// name and the pill say the file is missing, so the card does not. In Sync mode the file
    /// always plays, and there is no pill.
    private var fileNameRow: some View {
        let card = model.trackCard
        return HStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "music.note")
                    .textStyle(.trackMark)
                    .foregroundStyle(Theme.muted)
                Text(card.text)
                    .textStyle(.trackCardText)
                    .foregroundStyle(Self.colour(of: card.textStyle))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(card.accessibilityLabel)
            switch inSyncMode ? nil : card.pill {
            case .sync?:
                CardPill(title: "Sync", sidePadding: 14) { model.enterSyncMode() }
            case .chooseFile(let target)?:
                ChooseFilePill(target: target)
            case nil:
                EmptyView()
            }
        }
        .frame(height: DockLayout.fileNameRowHeight)
    }

    private static func colour(of style: TrackCard.TextStyle) -> Color {
        switch style {
        case .fileName: Theme.dialWhite
        case .missingFileName: Theme.amber
        case .noTrack: Theme.muted
        }
    }

    /// Five places spread evenly, the outer two at the edges. Outside a setlist the outer two
    /// stay empty, so Rewind, play / stop and Fast-forward keep their places, centred.
    private var transportRow: some View {
        let inSetlist = model.position != nil
        return HStack(spacing: 0) {
            if inSetlist {
                SongStepButton(symbol: "backward.end", label: "Previous song", isEnabled: model.canGoPrevious) {
                    model.goToPrevious()
                }
            } else {
                emptyPlace
            }
            Spacer(minLength: 0)
            TrackSkipButton(isForward: false)
            Spacer(minLength: 0)
            PlayStopCircle()
            Spacer(minLength: 0)
            TrackSkipButton(isForward: true)
            Spacer(minLength: 0)
            if inSetlist {
                SongStepButton(symbol: "forward.end", label: "Next song", isEnabled: model.canGoNext) {
                    model.goToNext()
                }
            } else {
                emptyPlace
            }
        }
        .frame(height: Self.transportHeight)
    }

    private var emptyPlace: some View {
        Color.clear.frame(width: SongStepButton.size, height: SongStepButton.size)
    }

    /// Sync mode's row: To the beginning, Rewind, play / stop, Fast-forward and To the end, spread
    /// evenly; the song is never left from Sync mode.
    private var syncTransportRow: some View {
        HStack(spacing: 0) {
            TrackEndButton(isEnd: false)
            Spacer(minLength: 0)
            TrackSkipButton(isForward: false, fill: Theme.surfaceSelected)
            Spacer(minLength: 0)
            PlayStopCircle()
            Spacer(minLength: 0)
            TrackSkipButton(isForward: true, fill: Theme.surfaceSelected)
            Spacer(minLength: 0)
            TrackEndButton(isEnd: true)
        }
        .frame(height: Self.transportHeight)
    }
}

/// A pill at the end of the dock's file-name row: fully rounded on surface raised, as tall as
/// the row, with a touch area 44 pt tall, reaching 7 pt above and below it, short of the mode
/// switch and of the progress bar's knob.
private struct CardPill: View {
    let title: String
    let sidePadding: CGFloat
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .textStyle(.smallButton)
                .foregroundStyle(Theme.dialWhite)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, sidePadding)
                .frame(height: 30)
                .background(Theme.surfaceRaised, in: Capsule())
                .contentShape(Rectangle().inset(by: -7))
        }
        .buttonStyle(.plain)
    }
}

/// `Choose file` while the track's file is missing, for a song without a track, and with nothing
/// loaded: the Files picker for audio, and the picked file stored at once, for the missing track,
/// attached to the song or as the loose track (6.12). While the pick is read the pill does nothing
/// and is drawn at 40 % opacity, as the card's other dimmed buttons are.
private struct ChooseFilePill: View {
    @Environment(MetronomeModel.self) private var model
    /// What the card's pill offers to choose a file for now.
    let target: ChooseFileTarget
    @State private var isPickerShown = false
    /// What the pill was tapped for, taken before the picker opens.
    @State private var chosenFor: ChooseFileTarget?
    /// The file being copied and read, for `chosenFor`.
    @State private var pickToRead: URL?
    @State private var isUnplayableShown = false
    @State private var isTrackNotStoredShown = false

    /// The read, tied to what it is for: another song loaded meanwhile, the song getting a track
    /// another way, or a song loaded over nothing, changes it.
    private struct Read: Equatable {
        let url: URL
        let target: ChooseFileTarget
    }

    private var read: Read? {
        guard let url = pickToRead, let chosenFor, model.trackCard.pill == .chooseFile(chosenFor) else { return nil }
        return Read(url: url, target: chosenFor)
    }

    var body: some View {
        CardPill(title: "Choose file", sidePadding: 12, action: openPicker)
            .opacity(pickToRead != nil ? 0.4 : 1)
            .disabled(pickToRead != nil)
            .fileImporter(isPresented: $isPickerShown, allowedContentTypes: [.audio]) { result in
                switch result {
                case .success(let url):
                    pickToRead = url
                case .failure(let error):
                    // Closing the picker is not a failure to read a file.
                    if (error as? CocoaError)?.code != .userCancelled { isUnplayableShown = true }
                }
            }
            // The pill going away, or another track loaded, cancels the read; a copy that
            // arrives then is deleted.
            .task(id: read) {
                guard let read else {
                    pickToRead = nil
                    return
                }
                guard let result = await PickedFileReader.readInBackground(read.url) else { return }
                switch result {
                case .success(let picked):
                    if !model.chooseFile(picked, for: read.target) { isTrackNotStoredShown = true }
                    // The model keeps its own copy when it stores the file; nothing is kept for
                    // a retry when it cannot, as the pick is made again from the pill.
                    PickedFileReader.discard(picked)
                case .failure:
                    isUnplayableShown = true
                }
                pickToRead = nil
            }
            .alert("This file can't be played", isPresented: $isUnplayableShown) {
                Button("OK", role: .cancel) {}
            }
            .alert("The track couldn't be saved", isPresented: $isTrackNotStoredShown) {
                Button("OK", role: .cancel) {}
            }
    }

    private func openPicker() {
        chosenFor = target
        isPickerShown = true
    }
}

/// The player card's Start / Stop: a 68 pt circle with a symbol and no word, styled like the
/// Start / Stop pill, with its haptic and rules.
private struct PlayStopCircle: View {
    @Environment(MetronomeModel.self) private var model

    var body: some View {
        let isPlaying = model.isPlaying
        Button {
            model.togglePlayback()
        } label: {
            Image(systemName: isPlaying ? "stop.fill" : "play.fill")
                .textStyle(isPlaying ? .trackStopSymbol : .trackPlaySymbol)
                .foregroundStyle(isPlaying ? Theme.amber : Theme.ink)
                // The triangle's weight sits left of its frame's centre.
                .offset(x: isPlaying ? 0 : 2)
                .frame(width: 68, height: 68)
                .background(isPlaying ? Theme.surface : Theme.amber, in: Circle())
                .overlay(Circle().strokeBorder(Theme.amber, lineWidth: 1.5).opacity(isPlaying ? 1 : 0))
                .shadow(color: isPlaying ? .clear : Theme.amber.opacity(Theme.steadyGlow), radius: 20)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isPlaying ? "Stop" : "Start")
    }
}

/// Previous song and Next song on the dock, in both contents: an arrow against a bar
/// with no fill. Dimmed and doing nothing at the ends of the setlist.
struct SongStepButton: View {
    let symbol: String
    let label: String
    let isEnabled: Bool
    let action: () -> Void

    static let size: CGFloat = 44

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .textStyle(.iconButton)
                .foregroundStyle(Theme.dialWhite)
                .frame(width: Self.size, height: Self.size)
                .opacity(isEnabled ? 1 : 0.4)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityLabel(label)
    }
}

/// The line with its knob and the times. On the dock (6.12) it is 22 pt tall, the times in
/// fixed 40 pt slots at the line's ends, 10 pt from it, and with no file the line spans the row
/// with no times. On Sync mode's full-size card (6.13) it is 40 pt tall: a 22 pt band for the
/// line and knob, then the times 2 pt below it, its unplayed line surface selected.
struct TrackProgressBar: View {
    @Environment(MetronomeModel.self) private var model
    let style: Style
    /// Where the knob has been dragged from and to. Gesture state goes back to nil when the
    /// drag is cancelled as well as when it ends, so the knob never sticks off the position.
    @GestureState private var drag: KnobDrag?
    /// The time the knob was last dragged to, sought when the finger lifts.
    @State private var dropTime: TimeInterval?

    enum Style: Equatable {
        /// The line takes what the two time slots leave: `DockLayout.progressLineWidth`.
        case dock
        case card
    }

    private struct KnobDrag {
        let start: TimeInterval
        var time: TimeInterval
    }

    static let height: CGFloat = 40
    /// The band holding the line and the knob; the line runs along its middle.
    nonisolated static let bandHeight: CGFloat = 22
    private static let knobSize: CGFloat = 14
    private static let lineHeight: CGFloat = 4

    /// The unplayed part of the line: the line colour on the dock's surface, surface selected on
    /// surface raised, where the line colour would not show.
    private var unplayed: Color {
        style == .card ? Theme.surfaceSelected : Theme.line
    }

    var body: some View {
        // The position is read from the engine and not observed, so it is redrawn while playing.
        // The timeline stays in place, paused while stopped, so a drag survives Start and Stop.
        TimelineView(.animation(minimumInterval: 0.1, paused: !model.isPlaying)) { _ in bar }
    }

    private var bar: some View {
        let hasNoFile = !model.trackCard.hasFile
        let length = model.trackLength ?? 0
        let countdown = model.countInNumber
        let shown = drag?.time ?? model.trackTime
        let fraction = length > 0 ? min(max(shown / length, 0), 1) : 0
        // While count-in beats sound, the countdown stands in the place of the elapsed time's
        // seconds, in amber: its right edge at the right edge of a time as wide as the length.
        let elapsed = Group {
            if let countdown {
                Text(TrackTime.elapsedTemplate(forLength: length))
                    .hidden()
                    .overlay(alignment: .trailing) {
                        Text(CountInCountdown.label(countdown))
                            .foregroundStyle(Theme.amber)
                            .fixedSize()
                    }
            } else {
                Text(TrackTime.label(shown))
                    .foregroundStyle(Theme.muted)
            }
        }
        let total = Text(TrackTime.label(length))
            .foregroundStyle(Theme.muted)
        return Group {
            switch style {
            case .dock:
                HStack(spacing: DockLayout.timeGap) {
                    if !hasNoFile {
                        // The time to the slot's left, and the countdown where its seconds stand.
                        elapsed
                            .frame(width: DockLayout.timeSlotWidth, alignment: .leading)
                    }
                    line(fraction: fraction, length: length)
                    if !hasNoFile {
                        total
                            .frame(width: DockLayout.timeSlotWidth, alignment: .trailing)
                    }
                }
                .textStyle(.trackTime)
                .lineLimit(1)
                // A track of an hour or more scales its times down rather than move the line.
                .minimumScaleFactor(0.6)
                .frame(height: Self.bandHeight)
            case .card:
                VStack(spacing: 2) {
                    line(fraction: fraction, length: length)
                    HStack {
                        if !hasNoFile {
                            elapsed
                            Spacer(minLength: 8)
                            total
                        }
                    }
                    .textStyle(.trackTime)
                    .lineLimit(1)
                    .frame(height: Self.height - Self.bandHeight - 2)
                }
                .frame(height: Self.height)
            }
        }
        // Flattened first, so the knob still covers the played stub when dimmed.
        .compositingGroup()
        .opacity(hasNoFile ? 0.4 : 1)
        .allowsHitTesting(!hasNoFile)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(
            countdown.map(CountInCountdown.spoken) ?? "\(TrackTime.spoken(shown)) of \(TrackTime.spoken(length))"
        )
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: model.skipTrack(by: TrackSkipButton.skip)
            case .decrement: model.skipTrack(by: -TrackSkipButton.skip)
            @unknown default: break
            }
        }
        // It would read "0 seconds of 0 seconds"; the file-name row already says there is no
        // file to play.
        .accessibilityHidden(hasNoFile)
    }

    /// The 22 pt band with the 4 pt line along its middle, its played part amber, and the knob.
    private func line(fraction: Double, length: TimeInterval) -> some View {
        GeometryReader { proxy in
            // The knob's centre travels between the line's ends, so it never overhangs them.
            let travel = max(proxy.size.width - Self.knobSize, 1)
            let knobX = Self.knobSize / 2 + travel * fraction
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(unplayed)
                    .frame(height: Self.lineHeight)
                Capsule()
                    .fill(Theme.amber)
                    .frame(width: knobX, height: Self.lineHeight)
                Circle()
                    .fill(Theme.dialWhite)
                    .frame(width: Self.knobSize, height: Self.knobSize)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                    .position(x: knobX, y: Self.bandHeight / 2)
                    .gesture(knobDrag(travel: travel, length: length))
            }
            .frame(height: Self.bandHeight)
        }
        .frame(height: Self.bandHeight)
    }

    /// The knob and the elapsed time follow the finger; the position changes on lift.
    private func knobDrag(travel: CGFloat, length: TimeInterval) -> some Gesture {
        func time(from start: TimeInterval, moved: CGFloat) -> TimeInterval {
            min(max(start + Double(moved / travel) * length, 0), length)
        }
        return DragGesture(minimumDistance: 1)
            .updating($drag) { value, state, _ in
                let start = state?.start ?? model.trackTime
                state = KnobDrag(start: start, time: time(from: start, moved: value.translation.width))
            }
            .onChanged { value in
                let start = drag?.start ?? model.trackTime
                dropTime = time(from: start, moved: value.translation.width)
            }
            .onEnded { _ in
                if let dropTime { model.seekTrack(to: dropTime) }
                dropTime = nil
            }
    }
}

/// Rewind and Fast-forward: 44 pt round with a double chevron, 15 seconds back or forward. On
/// surface raised on the dock, and on surface selected on Sync mode's playback cards.
/// Fast-forward is dimmed within the last 15 seconds; both are dimmed, do nothing and are
/// hidden from VoiceOver while there is no file to play: missing, no track or nothing loaded.
struct TrackSkipButton: View {
    @Environment(MetronomeModel.self) private var model
    let isForward: Bool
    var fill: Color = Theme.surfaceRaised

    static let skip: TimeInterval = 15

    var body: some View {
        if isForward {
            // Whether 15 seconds are left is read from the engine and not observed, so it is
            // read again while playing.
            TimelineView(.animation(minimumInterval: 0.1, paused: !model.isPlaying)) { _ in button }
        } else {
            button
        }
    }

    private var button: some View {
        let hasNoFile = !model.trackCard.hasFile
        let isEnabled = !hasNoFile && (!isForward || model.canSkipForward)
        return Button {
            model.skipTrack(by: isForward ? Self.skip : -Self.skip)
        } label: {
            Image(systemName: isForward ? "chevron.forward.2" : "chevron.backward.2")
                .textStyle(.skipSymbol)
                .foregroundStyle(Theme.dialWhite)
                .frame(width: 44, height: 44)
                .background(fill, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.4)
        .disabled(!isEnabled)
        .accessibilityLabel(isForward ? "Forward 15 seconds" : "Back 15 seconds")
        .accessibilityHidden(hasNoFile)
    }
}
