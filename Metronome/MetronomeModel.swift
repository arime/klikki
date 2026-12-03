import Foundation
import Observation

/// One beat as the views see it. `id` goes up by one per beat, so views can animate on change.
struct BeatEvent: Equatable {
    let id: Int
    let beat: Int
    let isAccented: Bool
}

/// A file chosen in the song editor and already checked: readable, with its first sound found.
struct PickedTrack: Equatable, Sendable {
    /// A temporary copy made by the song editor; the model copies it into the store and leaves it.
    let url: URL
    let fileName: String
    /// Hundredths of a second.
    let offset: Int
}

/// What a `Choose file` pill on the player card was tapped for: the loaded song's missing track's
/// file, the loaded song without a track, or with nothing loaded the loose track (6.12).
enum ChooseFileTarget: Equatable, Sendable {
    case missingTrack(fileID: UUID), song(id: UUID), looseTrack
}

/// What saving the song editor does to the song's backing track.
enum TrackEdit: Equatable, Sendable {
    case keep, remove, attach(PickedTrack)
}

/// The song as it was saved when Edit song opened. Saving writes a part only when the editor's
/// value differs from this, so a part left alone does not win over a change that arrived from
/// another device while the editor was open (10.2).
struct SongEditBaseline: Equatable, Sendable {
    let name: String
    let settings: MetronomeSettings

    init(_ song: Song) {
        name = song.name
        settings = song.settings
    }
}

/// What the dock shows: the elapsed time, bar count and transport, or the track (6.7, 6.12).
enum PlayerContent: Equatable {
    case metronome, track
}

/// The state of the app, and the rules for changing it.
@MainActor
@Observable
final class MetronomeModel {
    private(set) var settings: MetronomeSettings
    private(set) var isPlaying = false
    /// The beat that is sounding; nil when stopped.
    private(set) var currentBeat: Int?
    private(set) var lastBeat: BeatEvent?
    /// True while the click is silenced. Not saved: the app always launches with sound on.
    private(set) var isMuted = false
    /// Applies to the whole app and is remembered; songs do not store it.
    private(set) var clickSound: ClickSound
    /// When false the app plays no haptics at all. Applies to the whole app and is remembered.
    private(set) var hapticsEnabled: Bool
    /// When true the screen stays on while the app is open, even when stopped. Remembered on this device.
    private(set) var keepScreenAwake: Bool
    /// Whether the screen should be kept from dimming and locking right now.
    var screenStaysAwake: Bool { isPlaying || keepScreenAwake || stageMode != nil }

    private(set) var library: Library
    private(set) var loadedSongID: UUID?
    /// The setlist the loaded song was loaded from; always one that contains it.
    private(set) var loadedFromSetlistID: UUID?
    /// The setlist last opened, made or duplicated in the library; nil when there is none or it
    /// was deleted. Remembered on this device.
    private(set) var selectedSetlistID: UUID?
    /// When each song last became the loaded song on this device. Not synced.
    private(set) var lastPlayed: [UUID: Date]
    /// The Songs tab's order, remembered on this device. Saved directly, not through
    /// `persistLibrary()`, as the library does not change and nothing goes to iCloud.
    var songOrder: SongOrder {
        didSet { if songOrder != oldValue { libraryStore.save(currentLibraryState) } }
    }
    /// The Setlists tab's order, remembered on this device.
    var setlistOrder: SetlistOrder {
        didSet { if setlistOrder != oldValue { libraryStore.save(currentLibraryState) } }
    }
    var orderedSongs: [Song] { library.songs(orderedBy: songOrder, lastPlayed: lastPlayed) }
    var orderedSetlists: [Setlist] { library.setlists(orderedBy: setlistOrder) }

    /// True while sync with iCloud is switched on.
    private(set) var syncEnabled = false
    /// nil while sync is off.
    private(set) var syncStatus: SyncStatus?

    @ObservationIgnored private let engine: ClickEngine
    @ObservationIgnored private let store: SettingsStore
    @ObservationIgnored private let libraryStore: LibraryStore
    @ObservationIgnored private let hapticsPlayer: HapticsPlaying
    @ObservationIgnored private let sync: LibrarySync?
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let trackFiles: TrackFileStore
    @ObservationIgnored private let lengthOfTrack: (URL) -> TimeInterval?
    /// The system uptime; what the play count's times are measured in.
    @ObservationIgnored private let uptime: () -> TimeInterval
    /// The player while haptics are on, nil while they are off; every haptic goes through here.
    private var haptics: HapticsPlaying? { hapticsEnabled ? hapticsPlayer : nil }
    @ObservationIgnored private var taps = TapTempo()
    /// Sync mode's Tap tempo keeps a series of its own, apart from the tempo controls' pill.
    @ObservationIgnored private var trackTaps = TapTempo()
    @ObservationIgnored private var beatCount = 0

    init(engine: ClickEngine, store: SettingsStore, haptics: HapticsPlaying, libraryStore: LibraryStore,
         sync: LibrarySync? = nil, now: @escaping () -> Date = Date.init,
         saveOfferDelay: Duration = .milliseconds(500),
         trackFiles: TrackFileStore = TrackFileStore(),
         lengthOfTrack: @escaping (URL) -> TimeInterval? = { try? TrackAudio.length(of: $0) },
         uptime: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }) {
        self.uptime = uptime
        self.saveOfferDelay = saveOfferDelay
        self.trackFiles = trackFiles
        self.lengthOfTrack = lengthOfTrack
        self.sync = sync
        self.now = now
        self.engine = engine
        self.store = store
        self.libraryStore = libraryStore
        self.hapticsPlayer = haptics
        settings = store.load()
        hapticsEnabled = store.loadHapticsEnabled()
        keepScreenAwake = store.loadKeepScreenAwake()
        let sound = store.loadClickSound()
        clickSound = sound
        engine.setSound(sound)
        let state = libraryStore.load()
        library = state.library
        let stored = store.loadBackingTracksOn()
        let on = stored ?? state.library.songs.contains { $0.track != nil }
        backingTracksOn = on
        if stored == nil { store.saveBackingTracksOn(on) }
        loadedSongID = state.loadedSongID
        loadedFromSetlistID = state.loadedFromSetlistID
        selectedSetlistID = state.selectedSetlistID
        lastPlayed = state.lastPlayed
        songOrder = state.songOrder
        setlistOrder = state.setlistOrder
        // Only with nothing loaded, and only with its file here; otherwise dropped without a word,
        // as after a restore without the file.
        let loose = store.loadLooseTrack()
        if let loose, state.loadedSongID == nil, trackFiles.hasFile(loose.fileID) {
            looseTrack = loose
        } else if loose != nil {
            store.saveLooseTrack(nil)
        }
        // The stored copy only when it belongs to the loaded track's file. Stored at once, so a
        // change arriving from another device stays an unsaved difference after a relaunch.
        keepTrackSettings(loadedTrack.map { store.loadTrackSettings(for: $0.fileID) ?? $0.settings })
        engine.onBeat = { [weak self] beat in self?.beatSounded(beat) }
        engine.onStopped = { [weak self] in self?.engineStopped() }
        engine.onTrackEnded = { [weak self] in self?.trackEnded() }
        refreshTrackFile()
        isSaveOffered = isEdited
        if let sync {
            syncEnabled = sync.isOn
            syncStatus = sync.status
            sync.onStatusChange = { [weak self] in self?.syncChanged() }
            sync.onCloudChange = { [weak self] in self?.exchangeWithCloud() }
        }
    }

    // MARK: - Playback

    func togglePlayback() {
        haptics?.transport()
        if isPlaying {
            stop()
        } else {
            start()
        }
    }

    /// A backing track stops with the click and keeps its position.
    func stop() {
        guard isPlaying else { return }
        keepTrackPosition()
        engine.stop()
        becomeStopped()
    }

    /// Writes nothing; Sync mode stays shown.
    func appDidLeaveForeground() {
        stop()
    }

    /// With a playable track, starts track and click together: with the count-in at 0:00,
    /// otherwise from the position at once. A file that cannot be opened plays the click alone
    /// for this run. Either way the click plays at the song's tempo, and the offset, count-in and
    /// mix are the metronome's (`trackSettings`).
    private func start() {
        playCount.start(at: uptime())
        if isTrackPlayable, let file = loadedTrack, let track = trackSettings, let url = trackFiles.url(for: file.fileID) {
            let grid = TrackGrid(
                offset: track.offsetSeconds, bpm: settings.bpm, beatsPerBar: settings.timeSignature.beatsPerBar
            )
            let fromTheTop = trackPosition == 0
            let playback = TrackPlayback(
                fileURL: url,
                offset: track.offsetSeconds,
                startTime: fromTheTop ? grid.startTime(countIn: track.countIn) : trackPosition,
                firstClickIndex: fromTheTop ? grid.firstClickIndex(countIn: track.countIn) : 0,
                clickGain: TrackMix.clickGain(at: track.mix),
                trackGain: TrackMix.trackGain(at: track.mix)
            )
            do {
                try engine.start(with: settings, track: playback)
                isPlaying = true
                isPlayingTrack = true
                startedBeforeFile = playback.startTime < 0
                countInBars = track.countIn.rawValue
                countInNumber = CountInCountdown.atStart(
                    firstClickIndex: playback.firstClickIndex, startTime: playback.startTime,
                    beatsPerBar: settings.timeSignature.beatsPerBar
                )
                return
            } catch {
                // Falls through to the click alone.
            }
        }
        do {
            try engine.start(with: settings)
            isPlaying = true
        } catch {
            becomeStopped()
        }
    }

    /// Every way playback ends passes through here.
    private func becomeStopped() {
        isPlaying = false
        isPlayingTrack = false
        startedBeforeFile = false
        countInNumber = nil
        currentBeat = nil
        playCount.stop(at: uptime())
        closeStageModeIfItsSetlistIsGone()
    }

    /// An interruption, a route change or an engine failure: the track keeps its position, as with Stop.
    private func engineStopped() {
        keepTrackPosition()
        becomeStopped()
    }

    /// The file played to its end: stopped, and back to 0:00. A late call after Stop changes nothing.
    private func trackEnded() {
        guard isPlayingTrack else { return }
        trackPosition = 0
        becomeStopped()
    }

    /// Stopped during the count-in, before the file started, the position stays at 0:00. A position
    /// within the first second shows as 0:00, so it becomes 0:00 and the next Start counts in.
    private func keepTrackPosition() {
        guard isPlayingTrack else { return }
        trackPosition = roundedToStart(clampedToTrack(engine.trackTime ?? trackPosition))
    }

    /// Below one second, 0:00: whatever the elapsed time shows as 0:00 starts with the count-in.
    private func roundedToStart(_ time: TimeInterval) -> TimeInterval {
        time < 1 ? 0 : time
    }

    private func beatSounded(_ beat: ScheduledBeat) {
        // A callback that was already on its way when playback stopped.
        guard isPlaying else { return }
        playCount.count(beat, at: uptime())
        beatCount += 1
        currentBeat = beat.beat
        if isPlayingTrack {
            countInNumber = CountInCountdown.after(
                beat, bars: countInBars, beatsPerBar: settings.timeSignature.beatsPerBar
            )
        }
        lastBeat = BeatEvent(id: beatCount, beat: beat.beat, isAccented: beat.isAccented)
        haptics?.beat(accented: beat.isAccented)
    }

    // MARK: - The player

    /// The time and the bars played since the last Reset or change of song (7.13). Start carries
    /// it on. Not saved.
    private(set) var playCount = PlayCount()

    /// What the dock's readout shows now. Its time runs with the clock, which is not observed,
    /// so views read it again while playing.
    func readout() -> PlayReadout {
        playCount.readout(at: uptime())
    }

    /// Reset on the dock: `0:00` and `Bar 1`, stopped or playing, with a tick. While playing the
    /// count starts afresh from the next beat. At `0:00` and `Bar 1` it does nothing.
    func resetReadout() {
        guard !readout().isAtStart else { return }
        playCount.restart()
        haptics?.selection()
    }

    #if DEBUG
    /// Shows a count already running, for screenshot scenes.
    func showPlayCount(_ count: PlayCount) {
        playCount = count
    }
    #endif

    /// Whether the dock shows the metronome's readout and transport or the track's: it follows
    /// the Backing tracks switch alone, for every song and with nothing loaded.
    var playerContent: PlayerContent {
        backingTracksOn ? .track : .metronome
    }

    /// The readout starts again whenever the loaded song becomes another song or none; while
    /// playing it counts afresh from the next beat. Every such change passes through here.
    private func loadedSongChanged() {
        playCount.restart()
        // A loaded song leaves no loose track; its file goes with the next clean-up of the files.
        if loadedSongID != nil { setLooseTrack(nil) }
    }

    /// Silences the click or brings it back. The metronome keeps running either way,
    /// so the beat visuals and haptics carry on.
    func toggleMute() {
        isMuted.toggle()
        engine.setMuted(isMuted)
        haptics?.selection()
    }

    /// Selects the sound at once. When stopped it also plays a preview, even of the
    /// sound already selected; when playing, the metronome itself is the preview.
    func selectClickSound(_ sound: ClickSound) {
        haptics?.selection()
        if sound != clickSound {
            clickSound = sound
            store.saveClickSound(sound)
            engine.setSound(sound)
        }
        if !isPlaying { engine.preview(sound) }
    }

    /// Turning haptics on plays one tick, so the user feels they are back.
    func setHapticsEnabled(_ enabled: Bool) {
        guard enabled != hapticsEnabled else { return }
        hapticsEnabled = enabled
        store.saveHapticsEnabled(enabled)
        haptics?.selection()
    }

    /// Like the sync switch, it plays no haptic.
    func setKeepScreenAwake(_ enabled: Bool) {
        guard enabled != keepScreenAwake else { return }
        keepScreenAwake = enabled
        store.saveKeepScreenAwake(enabled)
    }

    // MARK: - Backing track

    /// The Backing tracks switch. Off, every song is a plain metronome. Applies to the whole app,
    /// is remembered on this device and changes only when tapped. With nothing stored it starts
    /// on only when the library already holds a song with a track, and that value is stored at
    /// once, so a track attached or synced later does not change it.
    private(set) var backingTracksOn: Bool

    /// The mode switch on the dock and in stage mode (7.12): the segment not selected turns backing tracks on or off,
    /// with a tick; the selected one changes nothing. Only while stopped and never in Sync mode.
    /// It changes no setting. The track's position is kept, so off and on again finds the track
    /// where it was.
    func setBackingTracksOn(_ on: Bool) {
        guard on != backingTracksOn, !isPlaying, !isSyncModeShown else { return }
        backingTracksOn = on
        store.saveBackingTracksOn(backingTracksOn)
        refreshTrackFile()
        haptics?.selection()
    }

    /// The mode switch's segments, the same on the dock and in stage mode: dimmed while playing,
    /// in stage mode also while a song with no tile plays.
    var modeSegments: [DockModeSegment] {
        DockModeSegment.segments(backingTracksOn: backingTracksOn, isPlaying: isPlaying)
    }

    /// Selects the segment that is not selected.
    func toggleBackingTracks() {
        setBackingTracksOn(!backingTracksOn)
    }

    /// The track on the metronome: the loaded song's, whether its file is here or not, or with
    /// nothing loaded the loose track; whatever the switch says.
    var loadedTrack: BackingTrack? { loadedSongID == nil ? looseTrack : loadedSong?.track }

    /// The loose track: a backing track chosen on the dock with nothing loaded, belonging to no
    /// song (4, 6.12). Part of the plain settings: kept on this device between launches, never
    /// synced, its offset, count-in and mix written as they change. nil whenever a song is loaded:
    /// loading one discards it and its file, and Unload never makes one.
    private(set) var looseTrack: BackingTrack?

    /// Backing tracks is on and the loaded song has a track, whether its file is here or not, or
    /// nothing is loaded and there is a loose track.
    var isTrackInUse: Bool { backingTracksOn && loadedTrack != nil }

    /// The track is in use and its file is on this device. Kept rather than read from the file
    /// store, as views read it many times a second; `refreshTrackFile()` updates it.
    private(set) var isTrackPlayable = false

    /// The track is in use but its file is not on this device.
    var isTrackMissing: Bool {
        isTrackInUse && !isTrackPlayable
    }

    /// What Track content's file-name row shows, and whether its file controls work (6.12).
    var trackCard: TrackCard {
        TrackCard.state(loadedSongID: loadedSongID, track: loadedTrack, isPlayable: isTrackPlayable)
    }

    /// The file's length in seconds; read with `isTrackPlayable`, so nil while the switch is off.
    private(set) var trackLength: TimeInterval?
    /// Where the track is while stopped. Not saved: 0:00 at launch and whenever a song is loaded.
    private(set) var trackPosition: TimeInterval = 0
    /// True while playing and this run was started with the file.
    private(set) var isPlayingTrack = false

    /// The place in the file being heard; the position while not playing the file.
    /// 0:00 during the count-in, before the file starts.
    var trackTime: TimeInterval {
        guard isPlayingTrack, let time = engine.trackTime else { return trackPosition }
        return clampedToTrack(time)
    }

    /// 0...trackLength, where every position is kept.
    private func clampedToTrack(_ time: TimeInterval) -> TimeInterval {
        min(max(time, 0), trackLength ?? .infinity)
    }

    /// This run started with the count-in's click before the file's start. A jump while playing
    /// carries on without a count-in, so it ends this.
    private var startedBeforeFile = false

    /// True while the count-in's click sounds alone, before the file has started. Only a run
    /// started before the file's start counts in: after any start or jump at 0:00 the place heard
    /// is behind the file's start by the output delay, with no count-in.
    var isCountingIn: Bool {
        isPlayingTrack && startedBeforeFile && (engine.trackTime ?? 0) < 0
    }

    /// The count-in's countdown while count-in beats sound, from the beats per bar down to 1:
    /// shown in the elapsed time's place until beat 1 at the offset, also once the file has
    /// started under them (`CountInCountdown`). nil otherwise.
    private(set) var countInNumber: Int?
    /// The count-in's bars for this run, each number of the countdown held for as many beats.
    @ObservationIgnored private var countInBars = 1

    /// Fast-forward does nothing within the last 15 seconds.
    var canSkipForward: Bool {
        guard isTrackPlayable, let trackLength else { return false }
        return trackTime < trackLength - Self.skipInterval
    }

    private static let skipInterval: TimeInterval = 15

    /// Rewind (-15) or Fast-forward (+15). Rewind within the first 15 seconds goes to 0:00, and so
    /// does one that lands within the first second.
    func skipTrack(by seconds: TimeInterval) {
        guard isTrackPlayable, seconds < 0 || canSkipForward else { return }
        moveTrack(to: trackTime + seconds)
    }

    /// From the progress bar, when the finger lifts. A drag to within the first second lands on 0:00.
    func seekTrack(to time: TimeInterval) {
        guard isTrackPlayable else { return }
        moveTrack(to: time)
    }

    /// Every move lands inside the file, and within its first second on 0:00, so that whatever the
    /// elapsed time shows as 0:00 starts with the count-in. Stopped, moves the position; playing
    /// the file, carries on from there with no count-in.
    private func moveTrack(to time: TimeInterval) {
        let place = roundedToStart(clampedToTrack(time))
        if isPlayingTrack {
            engine.seekTrack(to: place)
            startedBeforeFile = false
            countInNumber = nil
        } else {
            trackPosition = place
        }
    }

    /// Reads whether the loaded song's file is here, and its length. Called whenever either can
    /// change: at launch, when another song becomes the loaded one, when the loaded song's track
    /// changes, when its file is stored and when the switch is turned. With the switch off the file
    /// is not opened. Sync mode ends once there is no playable file to sync, saving nothing and
    /// setting nothing back.
    private func refreshTrackFile() {
        let url = backingTracksOn ? loadedTrack.flatMap { trackFiles.url(for: $0.fileID) } : nil
        isTrackPlayable = url != nil
        trackLength = url.flatMap(lengthOfTrack)
        if !isTrackPlayable { leaveSyncMode() }
    }

    /// Another song is loaded, or the loaded song's track is another file: back to 0:00, and the
    /// metronome takes the track's saved offset, count-in and mix, or none without a track.
    private func loadedTrackReplaced() {
        trackPosition = 0
        keepTrackSettings(loadedTrack?.settings)
        refreshTrackFile()
    }

    /// Whether the track would play if it were the loaded one: false while the switch is off.
    private func isPlayable(_ track: BackingTrack?) -> Bool {
        backingTracksOn && hasFile(track)
    }

    private func hasFile(_ track: BackingTrack?) -> Bool {
        track.map { trackFiles.hasFile($0.fileID) } ?? false
    }

    /// Whether a song's backing-track file is on this device, whatever the switch says; false for a
    /// song without a track. The song editor asks it for the song being edited, which need not be
    /// the loaded one.
    func hasTrackFile(for song: Song) -> Bool {
        hasFile(song.track)
    }

    /// Copies a picked file into the store; false when it cannot be copied. The picked file stays.
    private func store(_ picked: PickedTrack, as fileID: UUID) -> Bool {
        do {
            try trackFiles.store(picked.url, as: fileID)
            return true
        } catch {
            return false
        }
    }

    /// A file picked for a missing track, stored under the identifier the track already has (5.1,
    /// 10.3). Returns the track as it then is: with the picked file's name when the names differ,
    /// unchanged when they are the same, its offset, count-in and mix kept either way. nil when the
    /// file cannot be stored.
    private func storePicked(_ picked: PickedTrack, forMissing missing: BackingTrack) -> BackingTrack? {
        guard store(picked, as: missing.fileID) else { return nil }
        var track = missing
        track.fileName = picked.fileName
        return track
    }

    /// A picked file stored under a new identifier, with its offset. The count-in and the mix are
    /// kept from the track it replaces. nil when the file cannot be stored.
    private func newTrack(_ picked: PickedTrack, replacing old: BackingTrack?) -> BackingTrack? {
        let fileID = UUID()
        guard store(picked, as: fileID) else { return nil }
        return BackingTrack(
            fileID: fileID, fileName: picked.fileName, offset: picked.offset,
            countIn: old?.countIn ?? .twoBars, mix: old?.mix ?? 0
        )
    }

    // MARK: - Sync mode
    // Everything Sync mode sets, the tempo and the track's offset, count-in and mix, is an ordinary
    // edit of the loaded song: it reaches the engine at once and makes the song edited. Sync mode's
    // `Done` writes only what Sync mode changed; Save changes writes everything.

    /// Whether the Sync mode sheet (6.13) is shown. Not saved, so off at launch.
    private(set) var isSyncModeShown = false

    /// The loaded song's track's offset, count-in and mix as set on the metronome, kept between
    /// launches on this device; nil without a loaded track. Like `settings`, a working copy:
    /// `isEdited` compares it with the song's track, Save changes writes it and Revert sets it back.
    private(set) var trackSettings: TrackSettings?

    /// The settings and the track's settings as Sync mode found them, which cancelling it puts
    /// back; nil while it is not shown.
    @ObservationIgnored private var beforeSyncMode: (settings: MetronomeSettings, track: TrackSettings?)?

    /// The Sync pill of Track content; only with the file here. Playback carries on as it is.
    func enterSyncMode() {
        guard isTrackPlayable else { return }
        beforeSyncMode = (settings, trackSettings)
        isSyncModeShown = true
    }

    /// `Done`: keeps Sync mode's changes and writes into the loaded song those of the tempo, offset,
    /// count-in and mix that differ from when Sync mode opened, with the success haptic, then leaves
    /// Sync mode. Unsaved edits made before it, and values it left alone, stay unsaved. With
    /// nothing to write it only closes, as it does on the loose track, whose changes are already
    /// kept as the plain settings. Playback carries on.
    func finishSyncMode() {
        guard isSyncModeShown else { return }
        if let id = loadedSongID, let save = syncModeSave {
            library.updateSong(id, settings: save.settings, trackSettings: save.track, now: now())
            persistLibrary()
            syncSaveOffer()
            haptics?.success()
        }
        leaveSyncMode()
    }

    /// Whether `Done` has anything to write into the loaded song.
    var hasSyncModeChangesToSave: Bool { syncModeSave != nil }

    /// The loaded song as saved, with each of the tempo, offset, count-in and mix that Sync mode
    /// changed taken from the metronome. As with Edit song's baseline (`SongEditBaseline`), a value
    /// is compared with what it was when Sync mode opened, so one left alone, or changed and set
    /// back, keeps the saved song's, also one that arrived from another device meanwhile. nil
    /// outside Sync mode, and when that leaves the saved song as it is.
    private var syncModeSave: (settings: MetronomeSettings, track: TrackSettings?)? {
        guard isSyncModeShown, let before = beforeSyncMode, let song = loadedSong else { return nil }
        var saved = song.settings
        if settings.bpm != before.settings.bpm { saved.setBPM(settings.bpm) }
        var savedTrack = song.track?.settings
        if var track = savedTrack, let current = trackSettings, let opened = before.track {
            if current.offset != opened.offset { track.offset = current.offset }
            if current.countIn != opened.countIn { track.countIn = current.countIn }
            if current.mix != opened.mix { track.mix = current.mix }
            savedTrack = track
        }
        guard saved != song.settings || savedTrack != song.track?.settings else { return nil }
        return (saved, savedTrack)
    }

    /// The sheet swiped down: the tempo and the track's offset, count-in and mix go back to what
    /// they were when Sync mode opened, unsaved edits made before it included, and nothing is
    /// saved. While playing, playback carries on with them, as with any change of them.
    func cancelSyncMode() {
        guard isSyncModeShown, let before = beforeSyncMode else { return }
        apply(before.settings, startNewBar: before.settings.timeSignature != settings.timeSignature)
        if let track = before.track, trackSettings != nil { changeTrackSettings(track) }
        syncSaveOffer()
        leaveSyncMode()
    }

    /// Done or cancel, or the file going away while shown, which keeps the settings as they are.
    private func leaveSyncMode() {
        guard isSyncModeShown else { return }
        beforeSyncMode = nil
        isSyncModeShown = false
    }

    /// To the beginning: stopped, the position goes to 0:00, so the next Start counts in; playing
    /// the file, it carries on from 0:00 without a count-in; during the count-in, nothing.
    func goToTrackStart() {
        guard isTrackPlayable, !isCountingIn else { return }
        moveTrack(to: 0)
    }

    /// To the end: what the end of the file does. Playing, it stops; either way the position goes
    /// to 0:00, so the next Start counts in. The loaded song stays.
    func goToTrackEnd() {
        guard isTrackPlayable else { return }
        if isPlaying {
            engine.stop()
            becomeStopped()
        }
        trackPosition = 0
    }

    /// Sync mode's Tap tempo: the rules of the tempo controls' tap tempo, on the song's tempo, with
    /// a series of its own. A tick for every tap. Its − / + and typed tempo are the dial's
    /// `nudgeBPM(by:)` and `setBPM(_:)`.
    func syncTapTempo(at time: TimeInterval) {
        haptics?.selection()
        guard let bpm = trackTaps.tap(at: time) else { return }
        applyBPM(bpm)
    }

    /// The offsets allowed, in hundredths of a second: from 0:00 to the file's end, which has no
    /// limit while the file's length is not known. Never negative.
    var offsetRange: ClosedRange<Int> {
        0...(trackLength.map { Int(($0 * 100).rounded(.down)) } ?? .max)
    }

    /// Each step is 0.01 s; the offset stays in `offsetRange`.
    func nudgeOffset(by steps: Int) {
        guard let offset = trackSettings?.offset else { return }
        setOffset(offset + steps)
    }

    /// An offset typed in Sync mode, or one step of − / +: brought into `offsetRange`, applied at
    /// once, with a selection tick when it changes the offset.
    func setOffset(_ hundredths: Int) {
        guard var track = trackSettings else { return }
        let offset = min(max(hundredths, offsetRange.lowerBound), offsetRange.upperBound)
        guard offset != track.offset else { return }
        track.offset = offset
        changeTrackSettings(track)
        userChangedSettings()
        haptics?.selection()
    }

    // MARK: - Tap on beat 1

    /// Only while the file itself is playing, not during the count-in's click alone. Read from
    /// the engine and not observed, so views read it again while playing.
    var canTapDownbeat: Bool {
        isPlayingTrack && !isCountingIn
    }

    /// Takes the place being heard as beat 1 and sets only the offset from it, folded back to the
    /// first bar at the song's tempo. Each tap sets it afresh; the tempo is never changed.
    func tapDownbeat() {
        guard canTapDownbeat, var track = trackSettings, let heard = engine.trackTime, heard >= 0 else { return }
        haptics?.selection()
        let offset = TrackGrid.foldedOffset(
            heard, bpm: settings.bpm, beatsPerBar: settings.timeSignature.beatsPerBar
        )
        guard offset != track.offset else { return }
        track.offset = offset
        changeTrackSettings(track)
        userChangedSettings()
    }

    func setCountIn(_ countIn: CountIn) {
        guard var track = trackSettings, track.countIn != countIn else { return }
        track.countIn = countIn
        changeTrackSettings(track)
        userChangedSettings()
        haptics?.selection()
    }

    /// -1...1; a tick when it arrives at the centre.
    func setMix(_ position: Double) {
        guard var track = trackSettings else { return }
        let mix = min(max(position, -1), 1)
        guard mix != track.mix else { return }
        track.mix = mix
        changeTrackSettings(track)
        userChangedSettings()
        if mix == 0 { haptics?.selection() }
    }

    /// Takes the track settings, remembered on this device with the loaded track's file, without
    /// touching the engine: for a track that is another file, or none. The loose track belongs to
    /// no song, so it takes them at once, as the plain tempo does.
    private func keepTrackSettings(_ new: TrackSettings?) {
        trackSettings = new
        if let new, let fileID = loadedTrack?.fileID {
            store.saveTrackSettings(new, for: fileID)
        } else {
            store.removeTrackSettings()
        }
        if loadedSongID == nil, let new, var loose = looseTrack, loose.settings != new {
            loose.settings = new
            setLooseTrack(loose)
        }
    }

    /// Takes the track settings and applies them at once: a new offset moves the grid while the
    /// file plays, a new mix reaches the engine; the count-in waits for the next Start at 0:00.
    private func changeTrackSettings(_ new: TrackSettings) {
        let old = trackSettings
        keepTrackSettings(new)
        if new.offset != old?.offset, isPlayingTrack { engine.setOffset(new.offsetSeconds) }
        if new.mix != old?.mix { sendMix(new.mix) }
    }

    private func sendMix(_ mix: Double) {
        engine.setMix(clickGain: TrackMix.clickGain(at: mix), trackGain: TrackMix.trackGain(at: mix))
    }

    // MARK: - Tempo
    // The dial, - / +, tap tempo and the tempo sheet, here and in Sync mode, set the song's one
    // tempo, with a track in use or not: an ordinary edit, saved only with Save changes.

    func setBPM(_ bpm: Int) {
        guard applyBPM(bpm) else { return }
        haptics?.selection()
    }

    func nudgeBPM(by delta: Int) {
        setBPM(settings.bpm + delta)
    }

    /// The tempo controls' series; Sync mode keeps its own.
    func tapTempo(at time: TimeInterval) {
        haptics?.selection()
        guard let bpm = taps.tap(at: time) else { return }
        applyBPM(bpm)
    }

    /// Sets the metronome's tempo. Returns true when it changed.
    @discardableResult
    private func applyBPM(_ bpm: Int) -> Bool {
        let before = settings.bpm
        settings.setBPM(bpm)
        guard settings.bpm != before else { return false }
        settingsChanged(startNewBar: false)
        userChangedSettings()
        return true
    }

    // MARK: - Time signature and accents

    func toggleAccent(beat: Int) {
        let before = settings.accents
        settings.toggleAccent(beat: beat)
        guard settings.accents != before else { return }
        haptics?.selection()
        settingsChanged(startNewBar: false)
        userChangedSettings()
    }

    /// A different signature resets the accents and, while playing, starts a new bar.
    /// The same one does nothing.
    func selectTimeSignature(_ signature: TimeSignature) {
        guard settings.setTimeSignature(signature) else { return }
        settingsChanged(startNewBar: true)
        userChangedSettings()
    }

    /// With a track the bar is worked out again from the offset, so no change starts a new bar.
    private func settingsChanged(startNewBar: Bool) {
        store.save(settings)
        if isPlaying { engine.update(settings, startNewBar: startNewBar && !isPlayingTrack) }
    }

    /// Replaces all the settings at once, as loading a song does.
    private func apply(_ newSettings: MetronomeSettings, startNewBar: Bool = true) {
        guard newSettings != settings else { return }
        settings = newSettings
        settingsChanged(startNewBar: startNewBar)
    }

    // MARK: - The loaded song

    var loadedSong: Song? {
        loadedSongID.flatMap(library.song(id:))
    }

    /// The setlist the loaded song was loaded from; nil when there is none or it no longer exists.
    var loadedFromSetlist: Setlist? {
        loadedFromSetlistID.flatMap(library.setlist(id:))
    }

    /// True when a song is loaded and the current settings, or the track's offset, count-in and
    /// mix, differ from it, with a track in use or not.
    var isEdited: Bool {
        loadedSong.map { $0.settings != settings || $0.track?.settings != trackSettings } ?? false
    }

    /// Whether the badge on the header's menu button is shown. It follows `isEdited`, except
    /// that it stays for a moment when the user's own changes bring the settings back to the
    /// saved ones: turning the dial past the saved tempo must not make the badge blink out
    /// and in again.
    private(set) var isSaveOffered = false
    @ObservationIgnored private var saveOfferHide: Task<Void, Never>?
    @ObservationIgnored private let saveOfferDelay: Duration

    /// After the user changed the tempo, time signature, accents, or the track's offset, count-in
    /// or mix.
    private func userChangedSettings() {
        saveOfferHide?.cancel()
        saveOfferHide = nil
        if isEdited {
            isSaveOffered = true
        } else if isSaveOffered {
            // Back on the saved values: take the badge away only if they stay there.
            saveOfferHide = Task { [weak self, saveOfferDelay] in
                try? await Task.sleep(for: saveOfferDelay)
                guard !Task.isCancelled, let self else { return }
                self.isSaveOffered = self.isEdited
            }
        }
    }

    /// After anything else that can change whether the song is edited: saving, reverting,
    /// loading, unloading, or a change arriving from another device. These take effect at once.
    private func syncSaveOffer() {
        saveOfferHide?.cancel()
        saveOfferHide = nil
        isSaveOffered = isEdited
    }

    /// The loaded song's place in the setlist it was loaded from.
    var position: (index: Int, count: Int)? {
        guard let songID = loadedSongID, let setlistID = loadedFromSetlistID,
              let ids = library.setlist(id: setlistID)?.songIDs,
              let index = ids.firstIndex(of: songID)
        else { return nil }
        return (index, ids.count)
    }

    /// Whether a list of songs marks this song as the loaded one: a setlist only when the song
    /// was loaded from that setlist, and all the songs (`setlistID` nil) only when it was loaded
    /// on its own. So a row is marked only where tapping it would change nothing. The marked row
    /// is also the one that offers Unload (8.2, 8.3).
    func marksLoaded(_ songID: UUID, inSetlist setlistID: UUID?) -> Bool {
        songID == loadedSongID && setlistID == loadedFromSetlistID
    }

    var canGoPrevious: Bool {
        position.map { $0.index > 0 } ?? false
    }

    var canGoNext: Bool {
        position.map { $0.index < $0.count - 1 } ?? false
    }

    var headerTitle: String {
        loadedSong?.name ?? "Library"
    }

    /// The header's second line; nil when the song's name says it all, and with nothing loaded,
    /// when the title is `Library` alone. It is the same with and without unsaved changes, which
    /// the badge on the header's menu button shows.
    var headerSubtitle: String? {
        guard loadedSong != nil else { return nil }
        guard let position else { return nil }
        let place = "\(position.index + 1) of \(position.count)"
        let source = loadedFromSetlistID.flatMap(library.setlist(id:))?.name ?? ""
        return "\(source) · \(place)"
    }

    /// What VoiceOver reads for the header title. Unsaved changes are shown by the badge on the
    /// header's menu button, which cannot be heard, so they are said here.
    var headerAccessibilityLabel: String {
        [headerTitle, isEdited ? "edited" : nil, headerSubtitle].compactMap { $0 }.joined(separator: ", ")
    }

    /// Applies the song to the metronome. Unsaved edits to the previous song are dropped.
    /// While playing it keeps playing, with a new bar, unless the song being left or the one
    /// being loaded has a playable track; then it stops. The track is at 0:00 either way.
    /// The song that is already loaded is not loaded again: the metronome, its unsaved edits
    /// and the track's position stay as they are, playing or stopped, and only the setlist it
    /// is loaded from follows the rule below.
    /// `start` also starts a stopped metronome.
    /// Where the song is tapped decides: loaded from a setlist that holds it, it is loaded
    /// from that setlist; loaded from all songs (`setlistID` nil), it is loaded on its own,
    /// whatever was being stepped through, and Previous and Next go.
    func loadSong(_ id: UUID, from setlistID: UUID?, start shouldStart: Bool = false) {
        guard load(id, from: setlistID) else { return }
        haptics?.selection()
        if shouldStart, !isPlaying { start() }
    }

    /// `loadSong` without its tick and without starting; false when there is no such song.
    private func load(_ id: UUID, from setlistID: UUID?) -> Bool {
        guard let song = library.song(id: id) else { return false }
        let isAnotherSong = id != loadedSongID
        if isAnotherSong, isTrackPlayable || isPlayable(song.track) { stop() }
        loadedSongID = id
        let members = setlistID.flatMap(library.setlist(id:))?.songIDs ?? []
        loadedFromSetlistID = members.contains(id) ? setlistID : nil
        if let loadedFromSetlistID { library.touchSetlist(loadedFromSetlistID, now: now()) }
        if isAnotherSong {
            loadedSongChanged()
            loadedTrackReplaced()
            apply(song.settings)
            markPlayed(id)
        }
        persistLibrary()
        return true
    }

    func goToPrevious() {
        step(by: -1)
    }

    func goToNext() {
        step(by: 1)
    }

    /// Does nothing at either end of the setlist: it does not wrap around.
    private func step(by offset: Int) {
        guard let position, let setlistID = loadedFromSetlistID,
              let ids = library.setlist(id: setlistID)?.songIDs,
              ids.indices.contains(position.index + offset)
        else { return }
        loadSong(ids[position.index + offset], from: setlistID)
    }

    /// Writes the current settings, and the track's offset, count-in and mix, into the loaded
    /// song. The badge on the header's menu button goes away at once, with a success haptic.
    func saveChanges() {
        guard let id = loadedSongID else { return }
        library.updateSong(id, settings: settings, trackSettings: trackSettings, now: now())
        persistLibrary()
        syncSaveOffer()
        haptics?.success()
    }

    /// Sets the metronome back to the loaded song, the track's offset, count-in and mix included.
    /// While playing, the bar carries on unless the time signature goes back too, as with any other
    /// change of tempo or accents; an offset or mix that goes back applies at once.
    func discardChanges() {
        guard let song = loadedSong, isEdited else { return }
        apply(song.settings, startNewBar: song.settings.timeSignature != settings.timeSignature)
        if let track = song.track { changeTrackSettings(track.settings) }
        syncSaveOffer()
        haptics?.selection()
    }

    /// What Revert goes back to, for example "120 BPM · 4/4"; nil when nothing is loaded.
    var revertDescription: String? {
        loadedSong.map { "\($0.settings.bpm) BPM · \($0.settings.timeSignature.rawValue)" }
    }

    /// Unloads the song. The metronome keeps its settings, playing or stopped, and the
    /// song itself is not changed; unsaved edits simply stay as plain settings. Its track does
    /// not become the loose track, so none is left. Playing with its track, it stops.
    func unloadSong() {
        guard loadedSongID != nil else { return }
        if isPlayingTrack { stop() }
        loadedSongID = nil
        loadedFromSetlistID = nil
        loadedSongChanged()
        loadedTrackReplaced()
        persistLibrary()
        haptics?.selection()
    }

    /// Creates a song and makes it the loaded one, loaded on its own and in no setlist, so
    /// Previous and Next go (7.6). When either song has a playable track, playback stops. nil
    /// when the name is empty or a picked file cannot be stored; then nothing changes (10.3).
    @discardableResult
    func saveAsNewSong(
        name: String, settings newSettings: MetronomeSettings, track picked: PickedTrack? = nil
    ) -> Song? {
        saveAsNewSong(name: name, settings: newSettings, track: picked.map(TrackEdit.attach) ?? .keep)
    }

    /// Save as new song with the track the editor shows: with nothing loaded the loose track, which
    /// the new song keeps (`.keep`), with its file, offset, count-in and mix, and which is then the
    /// song's and no longer loose; a song loaded shows none. A file picked in the editor replaces
    /// it, keeping its count-in and mix (10.3). Either way the song is loaded, so no loose track is
    /// left, and a file no song keeps is deleted.
    @discardableResult
    func saveAsNewSong(name: String, settings newSettings: MetronomeSettings, track edit: TrackEdit) -> Song? {
        guard Library.cleanName(name) != nil else { return nil }
        let shown = loadedSongID == nil ? looseTrack : nil
        var track: BackingTrack?
        switch edit {
        case .keep:
            track = shown
        case .remove:
            break
        case .attach(let picked):
            guard let stored = newTrack(picked, replacing: shown) else { return nil }
            track = stored
        }
        if isTrackPlayable || isPlayable(track) { stop() }
        guard let song = library.addSong(name: name, settings: newSettings, track: track, now: now()) else { return nil }
        loadedSongID = song.id
        loadedFromSetlistID = nil
        loadedSongChanged()
        loadedTrackReplaced()
        apply(song.settings)
        markPlayed(song.id)
        persistLibrary()
        return song
    }

    /// Duplicate song (10.4): a new song, in no setlist, with the name, settings and track the
    /// editor saves. Kept, the original's track is the copy's with a new identifier, and the
    /// original's file, when it is here, is copied under it first, so the two songs never share a
    /// file (5.1); without the file the copy's track is missing too. A file picked in the editor is
    /// attached as a replaced file, keeping the original's count-in and mix (10.3).
    ///
    /// From the row menu (`loading` false) the copy is not loaded, whatever the metronome holds.
    /// From the header menu (`loading` true) it becomes the loaded song, loaded on its own, as
    /// with Save as new song; when either song has a playable track, playback stops.
    ///
    /// nil, changing nothing, when there is no such song, the name is empty or a file cannot be
    /// copied or stored.
    @discardableResult
    func duplicateSong(
        _ id: UUID, name: String, settings newSettings: MetronomeSettings, track edit: TrackEdit = .keep, loading: Bool
    ) -> Song? {
        guard let original = library.song(id: id), Library.cleanName(name) != nil else { return nil }
        var track: BackingTrack?
        switch edit {
        case .keep:
            if let kept = original.track {
                let fileID = UUID()
                if trackFiles.hasFile(kept.fileID) {
                    do {
                        try trackFiles.copy(kept.fileID, as: fileID)
                    } catch {
                        return nil
                    }
                }
                track = BackingTrack(
                    fileID: fileID, fileName: kept.fileName, offset: kept.offset, countIn: kept.countIn, mix: kept.mix
                )
            }
        case .remove:
            break
        case .attach(let picked):
            guard let stored = newTrack(picked, replacing: original.track) else { return nil }
            track = stored
        }
        if loading, isTrackPlayable || isPlayable(track) { stop() }
        guard let copy = library.addSong(name: name, settings: newSettings, track: track, now: now()) else { return nil }
        if loading {
            loadedSongID = copy.id
            loadedFromSetlistID = nil
            loadedSongChanged()
            loadedTrackReplaced()
            apply(copy.settings)
            markPlayed(copy.id)
        }
        persistLibrary()
        return copy
    }

    /// For a song that has just become the loaded one. Not for restoring or combining a state.
    private func markPlayed(_ id: UUID) {
        lastPlayed[id] = now()
    }

    // MARK: - Stage mode

    /// Whether stage mode is shown (9.4), and for which setlist. Not saved, so off at launch.
    private(set) var stageMode: StageMode?

    /// Only for a setlist with songs, and only while stopped.
    func canEnterStageMode(setlistID: UUID) -> Bool {
        guard let setlist = library.setlist(id: setlistID) else { return false }
        return StageMode.canEnter(songCount: setlist.songIDs.count, isPlaying: isPlaying)
    }

    /// Makes the setlist the active one, as a tap on a row of its view does: the loaded song, when
    /// it is in the setlist, becomes loaded from it and is otherwise left as it is; any other
    /// song, or nothing, gives way to the setlist's first song. Loaded from it already, nothing
    /// changes on the metronome.
    func enterStageMode(setlistID: UUID) {
        guard canEnterStageMode(setlistID: setlistID),
              let songIDs = library.setlist(id: setlistID)?.songIDs, let first = songIDs.first
        else { return }
        if let loadedSongID, songIDs.contains(loadedSongID) {
            if loadedFromSetlistID != setlistID { loadSong(loadedSongID, from: setlistID) }
        } else {
            loadSong(first, from: setlistID)
        }
        stageMode = StageMode(setlistID: setlistID)
    }

    /// The active tile's song: the loaded song, loaded from stage mode's setlist and still in it.
    private var stageActiveSongID: UUID? {
        guard let stageMode, let setlist = library.setlist(id: stageMode.setlistID) else { return nil }
        return StageMode.activeSongID(
            in: setlist, loadedSongID: loadedSongID, loadedFromSetlistID: loadedFromSetlistID)
    }

    /// The playing tile's song: the active song while it plays. nil when no tile plays.
    var stagePlayingSongID: UUID? {
        isPlaying ? stageActiveSongID : nil
    }

    var stageTiles: [StageTile] {
        guard let stageMode else { return [] }
        return StageMode.tiles(
            for: library.songs(inSetlist: stageMode.setlistID), activeSongID: stageActiveSongID,
            isPlaying: isPlaying, backingTracksOn: backingTracksOn)
    }

    /// The playing tile's track time while a playable track plays, with the dock's countdown in
    /// the elapsed time's place while it is shown. nil otherwise, and the tile shows the mark.
    var stageTrackTime: StageTrackTime? {
        guard isPlayingTrack, let length = trackLength else { return nil }
        return StageTrackTime(time: trackTime, length: length, countdown: countInNumber)
    }

    var canLeaveStageMode: Bool {
        StageMode.canLeave(playingSongID: stagePlayingSongID)
    }

    /// Stopped, loads the tile's song from the setlist, as its row there does, and starts it from
    /// the top. The playing tile stops; the other tiles do nothing while one plays.
    func tapStageTile(_ songID: UUID) {
        guard let stageMode else { return }
        switch StageMode.tap(on: songID, playingSongID: stagePlayingSongID, isPlaying: isPlaying) {
        case .start(let id):
            guard load(id, from: stageMode.setlistID) else { return }
            haptics?.transport()
            trackPosition = 0
            start()
        case .stop:
            haptics?.transport()
            stop()
        case .nothing:
            break
        }
    }

    /// `Done`: not while a tile plays.
    func leaveStageMode() {
        guard canLeaveStageMode else { return }
        stageMode = nil
    }

    /// Its setlist deleted or emptied on another device: closes as `Done` does, at once while
    /// stopped, or else when playback stops.
    private func closeStageModeIfItsSetlistIsGone() {
        guard let stageMode, !isPlaying,
              library.setlist(id: stageMode.setlistID)?.songIDs.isEmpty ?? true
        else { return }
        self.stageMode = nil
    }

    // MARK: - The library

    /// Creates a song, optionally at the end of a setlist. It is not loaded, with one
    /// exception: when nothing is loaded and the song holds exactly what the metronome is
    /// set to, the user has just named the current settings, so it becomes the loaded song,
    /// loaded from the setlist it was added to. The metronome itself is not touched, except
    /// that a song loaded this way stops it when its own track or the loose track it discards is
    /// playable, which needs Backing tracks on. nil when the name is empty or a picked file
    /// cannot be stored; then nothing changes (10.3).
    @discardableResult
    func createSong(
        name: String, settings newSettings: MetronomeSettings, addingTo setlistID: UUID?, track picked: PickedTrack? = nil
    ) -> Song? {
        guard Library.cleanName(name) != nil else { return nil }
        let moment = now()
        let namesCurrentSettings = loadedSongID == nil && newSettings == settings
        var track: BackingTrack?
        if let picked {
            guard let stored = newTrack(picked, replacing: nil) else { return nil }
            track = stored
        }
        guard let song = library.addSong(name: name, settings: newSettings, track: track, now: moment) else { return nil }
        if let setlistID { library.add(song.id, toSetlist: setlistID, now: moment) }
        if namesCurrentSettings {
            if isTrackPlayable || isPlayable(track) { stop() }
            loadedSongID = song.id
            let members = setlistID.flatMap(library.setlist(id:))?.songIDs ?? []
            loadedFromSetlistID = members.contains(song.id) ? setlistID : nil
            if let loadedFromSetlistID { library.touchSetlist(loadedFromSetlistID, now: moment) }
            loadedSongChanged()
            loadedTrackReplaced()
            markPlayed(song.id)
        }
        persistLibrary()
        return song
    }

    /// The song a song editor pushed in the library has just saved, until the list it goes back
    /// to takes it to scroll to its row (8.2, 9.3). Kept here rather than in the editor's
    /// route, as a screen under a pushed one does not see values handed to it later.
    @ObservationIgnored private var savedSongID: UUID?

    func noteSavedSong(_ id: UUID) {
        savedSongID = id
    }

    /// The song last saved in a pushed song editor, once: taking it forgets it, so that a list
    /// shown later does not scroll to it again.
    func takeSavedSong() -> UUID? {
        defer { savedSongID = nil }
        return savedSongID
    }

    func renameSong(_ id: UUID, to name: String) {
        library.renameSong(id, to: name, now: now())
        persistLibrary()
    }

    /// The tempo, time signature and accents Edit song starts from: for the loaded song the
    /// metronome's current ones, unsaved changes included; for any other song its saved ones.
    func editSongSettings(for song: Song) -> MetronomeSettings {
        song.id == loadedSongID ? settings : song.settings
    }

    /// Writes a new name and settings into a song, from Edit song. Only what changed is
    /// written, so an untouched part does not win over another device's change: the name and the
    /// settings are compared with `baseline`, the song as it was saved when the editor opened
    /// (nil: as it is saved now), and a part is written only when the editor's value differs.
    ///
    /// For the loaded song, saving is Save changes with the editor's values: its settings, which
    /// started from the metronome's, are written when they differ from the song as saved now, as
    /// Save changes writes the metronome's over an arrived change (7.9); the track's current
    /// offset, count-in and mix are written with them, the metronome takes the saved song, and
    /// nothing is left unsaved. Values the metronome already has reach the engine as nothing:
    /// no new bar, no move of the track. A different tempo or accents keep the bar while playing;
    /// a different time signature starts a new one.
    ///
    /// The track: a file picked for a missing one is stored under its identifier; the part takes
    /// the picked file's name when it differs and is left alone when it is the same. Any other
    /// file gets a new identifier and a new part, keeping the count-in and mix, the metronome's
    /// current ones for the loaded song. On the loaded song, a file picked or a playable
    /// track removed stops playback and goes to 0:00; with the switch off nothing stops, and a
    /// file picked still goes to 0:00.
    ///
    /// Returns false only when a picked file cannot be stored; then nothing is saved at all, so the
    /// song editor can stay open with what the user entered (10.3). True otherwise, also when there
    /// was nothing to save.
    @discardableResult
    func editSong(
        _ id: UUID, name: String, settings newSettings: MetronomeSettings, track edit: TrackEdit = .keep,
        openedFrom baseline: SongEditBaseline? = nil
    ) -> Bool {
        guard let song = library.song(id: id), Library.cleanName(name) != nil else { return true }
        let moment = now()
        let isLoaded = loadedSongID == id
        // The song's track as the metronome has it: for the loaded song, with its current offset,
        // count-in and mix.
        var currentTrack = song.track
        if isLoaded, let trackSettings { currentTrack?.settings = trackSettings }
        var filePicked = false
        // nil leaves the part alone; .some(nil) removes the track.
        var newPart: BackingTrack??
        switch edit {
        case .keep:
            break
        case .remove:
            if song.track != nil { newPart = .some(nil) }
        case .attach(let picked):
            if let missing = currentTrack, !trackFiles.hasFile(missing.fileID) {
                guard let track = storePicked(picked, forMissing: missing) else { return false }
                if track != song.track { newPart = .some(track) }
            } else {
                guard let track = newTrack(picked, replacing: currentTrack) else { return false }
                newPart = .some(track)
            }
            filePicked = true
        }
        let removesPlayable = newPart != nil && !filePicked && isTrackPlayable
        if isLoaded, (filePicked && backingTracksOn) || removesPlayable { stop() }
        if Library.cleanName(name) != (baseline?.name ?? song.name) {
            library.renameSong(id, to: name, now: moment)
        }
        // A track that stays takes the metronome's offset, count-in and mix; each part is stamped
        // only when it changes. The loaded song's settings are written as Save changes writes them,
        // when they differ from the song as it is saved now.
        let keptTrackSettings = isLoaded && newPart == nil && !filePicked ? trackSettings : nil
        let settingsBaseline = isLoaded ? song.settings : (baseline?.settings ?? song.settings)
        let settingsChanged = newSettings.sanitized() != settingsBaseline
        let trackSettingsChanged = keptTrackSettings != nil && keptTrackSettings != song.track?.settings
        if settingsChanged || trackSettingsChanged {
            library.updateSong(
                id, settings: settingsChanged ? newSettings : song.settings, trackSettings: keptTrackSettings, now: moment
            )
        }
        if let newPart {
            library.setTrack(id, to: newPart, now: moment)
        }
        if isLoaded, let updated = library.song(id: id) {
            apply(updated.settings, startNewBar: updated.settings.timeSignature != settings.timeSignature)
        }
        if isLoaded, filePicked || newPart != nil { loadedTrackReplaced() }
        syncSaveOffer()
        persistLibrary()
        return true
    }

    /// `Choose file` on the player card (6.12): the file is stored at once for the loaded song's
    /// missing track, by the rule for a file picked for a missing track (see `editSong`), and the
    /// song's settings are not touched, so it does not become edited. With Backing tracks on,
    /// playback stops; either way the position goes to 0:00 (7.10).
    ///
    /// `fileID` is the identifier of the track the file was chosen for, so a pick still being read
    /// when another song is loaded is never stored on that song's track.
    ///
    /// Returns false only when the file cannot be stored; then nothing changes. True, doing
    /// nothing, when no song is loaded, it has no track, its track is not the one with `fileID`
    /// or its file is on this device.
    @discardableResult
    func chooseFileForLoadedTrack(_ picked: PickedTrack, for fileID: UUID) -> Bool {
        guard let songID = loadedSongID, let missing = loadedTrack, missing.fileID == fileID,
              !trackFiles.hasFile(missing.fileID)
        else {
            return true
        }
        guard let track = storePicked(picked, forMissing: missing) else { return false }
        if backingTracksOn, isPlaying { stop() }
        if track != missing { library.setTrack(songID, to: track, now: now()) }
        loadedTrackReplaced()
        persistLibrary()
        return true
    }

    /// `Choose file` in the player card's no-track state (6.12): the file is attached to the loaded
    /// song at once, as a newly attached file of the song editor (10.3): its offset found, a two-bar
    /// count-in and the mix at the centre, at the song's saved tempo. The settings are not touched,
    /// so unsaved changes to the tempo, time signature and accents stay unsaved, with the badge;
    /// the metronome takes the track's offset, count-in and mix. With Backing tracks on, playback
    /// stops; either way the position goes to 0:00 (7.10).
    ///
    /// Returns false only when the file cannot be stored; then nothing changes. True, doing
    /// nothing, when the song is no longer the loaded one or has got a track meanwhile.
    @discardableResult
    func attachFileToLoadedSong(_ picked: PickedTrack, for songID: UUID) -> Bool {
        guard loadedSongID == songID, loadedTrack == nil else { return true }
        guard let track = newTrack(picked, replacing: nil) else { return false }
        if backingTracksOn, isPlaying { stop() }
        library.setTrack(songID, to: track, now: now())
        loadedTrackReplaced()
        persistLibrary()
        return true
    }

    /// `Choose file` on the player card, for what its pill was tapped for.
    @discardableResult
    func chooseFile(_ picked: PickedTrack, for target: ChooseFileTarget) -> Bool {
        switch target {
        case .missingTrack(let fileID): chooseFileForLoadedTrack(picked, for: fileID)
        case .song(let id): attachFileToLoadedSong(picked, for: id)
        case .looseTrack: chooseLooseTrack(picked)
        }
    }

    /// `Choose file` with nothing loaded (6.12): the file becomes the loose track, with the starting
    /// values of a newly attached file (10.3): its offset found, a two-bar count-in and the mix at the
    /// centre, playing at the plain settings. Nothing in the library changes and nothing is synced.
    /// With Backing tracks on, playback stops; either way the position goes to 0:00 (7.10).
    ///
    /// Returns false only when the file cannot be stored; then nothing changes. True, doing nothing,
    /// when a song has been loaded meanwhile or there is a loose track already.
    @discardableResult
    func chooseLooseTrack(_ picked: PickedTrack) -> Bool {
        guard loadedSongID == nil, looseTrack == nil else { return true }
        guard let track = newTrack(picked, replacing: nil) else { return false }
        if backingTracksOn, isPlaying { stop() }
        setLooseTrack(track)
        loadedTrackReplaced()
        return true
    }

    /// `Remove backing track` in the header menu, with nothing loaded: the loose track and its file
    /// go at once, playing with it stops, and the dock offers `Choose file` again.
    func removeLooseTrack() {
        guard loadedSongID == nil, looseTrack != nil else { return }
        if isPlayingTrack { stop() }
        setLooseTrack(nil)
        loadedTrackReplaced()
        removeUnusedTrackFiles()
        haptics?.selection()
    }

    /// Keeps the loose track, or forgets it with nil, on this device.
    private func setLooseTrack(_ track: BackingTrack?) {
        guard track != looseTrack else { return }
        looseTrack = track
        store.saveLooseTrack(track)
    }

    /// The metronome keeps its settings if the deleted song was the loaded one; playing with
    /// its track, it stops. The song's file is deleted with it.
    func deleteSong(_ id: UUID) {
        let isLoaded = loadedSongID == id
        if isLoaded, isPlayingTrack { stop() }
        library.deleteSong(id, now: now())
        lastPlayed[id] = nil
        if isLoaded {
            loadedSongID = nil
            loadedFromSetlistID = nil
            loadedSongChanged()
            loadedTrackReplaced()
        }
        persistLibrary()
    }

    // MARK: - Setlists

    /// A setlist's view opened from the Setlists tab: remembers it as the setlist last opened and
    /// counts as using it (9.1); nil forgets it. Loads nothing.
    func selectFilter(_ setlistID: UUID?) {
        selectedSetlistID = setlistID.flatMap(library.setlist(id:))?.id
        if let selectedSetlistID { library.touchSetlist(selectedSetlistID, now: now()) }
        persistLibrary()
    }

    /// The songs stay in the library, and a song loaded from the setlist stays loaded.
    func deleteSetlist(_ id: UUID) {
        library.deleteSetlist(id, now: now())
        if selectedSetlistID == id { selectedSetlistID = nil }
        if loadedFromSetlistID == id { loadedFromSetlistID = nil }
        persistLibrary()
    }

    /// Copies the setlist and selects the copy.
    @discardableResult
    func duplicateSetlist(_ id: UUID) -> UUID? {
        guard let copy = library.duplicateSetlist(id, now: now()) else { return nil }
        selectedSetlistID = copy.id
        persistLibrary()
        return copy.id
    }

    /// Adds the song at the end of the setlist, or takes it out. It always stays in the library.
    func setSong(_ songID: UUID, inSetlist setlistID: UUID, included: Bool) {
        if included {
            library.add(songID, toSetlist: setlistID, now: now())
        } else {
            library.remove(songID, fromSetlist: setlistID, now: now())
            if loadedSongID == songID, loadedFromSetlistID == setlistID {
                loadedFromSetlistID = nil
            }
        }
        persistLibrary()
    }

    /// Adds the songs not yet in the setlist to its end, in the given order, and saves once.
    /// It does not count as using the setlist (8.7, 9.1).
    func addSongs(_ ids: [UUID], toSetlist setlistID: UUID) {
        let moment = now()
        for id in ids { library.add(id, toSetlist: setlistID, now: moment) }
        persistLibrary()
    }

    /// Save in the setlist editor (9.2). New setlist makes the setlist with the draft's name and
    /// its songs that still exist, in order, and selects it. Edit setlist writes only what the
    /// editor changed, so a part left alone does not win over another device's change (5.1): the
    /// name when renamed; each song taken out that is still in the setlist, so a song deleted from
    /// the library keeps its membership; each song added, at the end; and, when a row was moved,
    /// the draft's order of the songs the setlist now holds, followed by those it holds that the
    /// draft does not, such as a song added elsewhere, in their current order. A loaded song taken
    /// out of the setlist it was loaded from stays loaded on its own. Saving does not count as
    /// using the setlist (9.1).
    ///
    /// Returns the setlist's id; nil, changing nothing, when the draft cannot be saved or its
    /// setlist no longer exists.
    @discardableResult
    func saveSetlist(_ draft: SetlistDraft) -> UUID? {
        guard draft.canSave else { return nil }
        let moment = now()
        guard let original = draft.original else {
            let setlist = library.addSetlist(name: draft.name, now: moment)
            for songID in draft.songIDs { library.add(songID, toSetlist: setlist.id, now: moment) }
            selectedSetlistID = setlist.id
            persistLibrary()
            return setlist.id
        }
        let id = original.id
        guard let current = library.setlist(id: id) else { return nil }
        if let name = draft.renamed { library.renameSetlist(id, to: name, now: moment) }
        for songID in draft.removed where current.songIDs.contains(songID) {
            library.remove(songID, fromSetlist: id, now: moment)
            if loadedSongID == songID, loadedFromSetlistID == id { loadedFromSetlistID = nil }
        }
        for songID in draft.added { library.add(songID, toSetlist: id, now: moment) }
        if draft.isReordered, let held = library.setlist(id: id)?.songIDs {
            let heldIDs = Set(held)
            let drafted = draft.songIDs.filter(heldIDs.contains)
            let draftedIDs = Set(drafted)
            library.reorder(setlist: id, to: drafted + held.filter { !draftedIDs.contains($0) }, now: moment)
        }
        persistLibrary()
        return id
    }

    /// What is needed to put a song back where it was in a setlist (8.5).
    struct SetlistRemoval: Equatable {
        /// The removed song, as a list so that `undo` reads like an addition.
        let songIDs: [UUID]
        let songName: String
        let setlistID: UUID
        /// The setlist's order just before the removal.
        let order: [UUID]
        /// The removed song, when it was loaded from this setlist.
        let loadedSongID: UUID?

        /// The Undo bar's text: `Removed <song name>`.
        var text: String {
            "Removed \(songName)"
        }
    }

    /// Takes the song out of the setlist and returns what `undo` needs to put it back; nil when
    /// it was not in the setlist. A removed song loaded from this setlist stays loaded on its own.
    @discardableResult
    func removeSong(_ songID: UUID, fromSetlist setlistID: UUID) -> SetlistRemoval? {
        guard let setlist = library.setlist(id: setlistID), setlist.songIDs.contains(songID),
              let song = library.song(id: songID)
        else { return nil }
        let wasLoaded = loadedSongID == songID && loadedFromSetlistID == setlistID
        let removal = SetlistRemoval(
            songIDs: [songID], songName: song.name, setlistID: setlistID,
            order: setlist.songIDs, loadedSongID: wasLoaded ? songID : nil
        )
        library.remove(songID, fromSetlist: setlistID, now: now())
        if wasLoaded { loadedFromSetlistID = nil }
        persistLibrary()
        return removal
    }

    /// Moves a song of the setlist to `place` in its order, a place past either end being that
    /// end, and saves the order at once (8.3). A song not in the setlist, or already at that
    /// place, changes nothing. The loaded song stays the loaded one wherever it goes, so its
    /// position and Previous / Next follow the new order. It does not count as using the
    /// setlist (9.1).
    func moveSong(_ songID: UUID, inSetlist setlistID: UUID, to place: Int) {
        guard var order = library.setlist(id: setlistID)?.songIDs,
              let start = order.firstIndex(of: songID)
        else { return }
        let end = min(max(place, 0), order.count - 1)
        guard end != start else { return }
        order.remove(at: start)
        order.insert(songID, at: end)
        library.reorder(setlist: setlistID, to: order, now: now())
        persistLibrary()
    }

    /// A moment of a drag that moves a row, in a setlist's view or the setlist editor (8.3, 9.2).
    enum RowDragMoment {
        /// The row lifts: the hold is recognised, or the handle's drag begins.
        case lifted
        /// The finger lets go and the row settles, in a new place or its own.
        case dropped
        /// The system cancelled the drag, or a change to the list put the row back.
        case cancelled
    }

    /// A light tap as the row lifts and a softer one as it is dropped; nothing when the drag is
    /// cancelled, nothing while the row passes the others, and nothing with haptics off (12).
    func playRowDragHaptic(_ moment: RowDragMoment) {
        switch moment {
        case .lifted: haptics?.lift()
        case .dropped: haptics?.drop()
        case .cancelled: break
        }
    }

    /// Puts the removed song back in its place. If the setlist has changed since, it goes back
    /// at the end. A song deleted from the library meanwhile does not come back, and nothing
    /// happens when the setlist is gone (8.5).
    func undo(_ removal: SetlistRemoval) {
        let songIDs = removal.songIDs.filter { library.song(id: $0) != nil }
        guard !songIDs.isEmpty, library.setlist(id: removal.setlistID) != nil else { return }
        let moment = now()
        for id in songIDs { library.add(id, toSetlist: removal.setlistID, now: moment) }
        library.reorder(setlist: removal.setlistID, to: removal.order, now: moment)
        if let loaded = removal.loadedSongID, loadedSongID == loaded, loadedFromSetlistID == nil {
            loadedFromSetlistID = removal.setlistID
        }
        persistLibrary()
    }

    /// Shows the setlist the loaded song came from, so the library opens where the user is.
    /// Without one, the list chosen last stays.
    func showLoadedSetlist() {
        guard let setlistID = loadedFromSetlistID, selectedSetlistID != setlistID else { return }
        selectedSetlistID = setlistID
        persistLibrary()
    }

    /// Saves the library, and sends it to iCloud when sync is on. Track files no song refers to
    /// any more are deleted, so a picked file must be stored before a song refers to it.
    private func persistLibrary() {
        syncSaveOffer()
        libraryStore.save(currentLibraryState)
        removeUnusedTrackFiles()
        if sync?.isOn == true { exchangeWithCloud() }
    }

    /// Deletes the track files that neither a song nor the loose track refers to.
    private func removeUnusedTrackFiles() {
        var kept = library.referencedFileIDs
        if let looseTrack { kept.insert(looseTrack.fileID) }
        trackFiles.removeAll(except: kept)
    }

    private var currentLibraryState: LibraryState {
        LibraryState(
            library: library,
            loadedSongID: loadedSongID,
            loadedFromSetlistID: loadedFromSetlistID,
            selectedSetlistID: selectedSetlistID,
            lastPlayed: lastPlayed,
            songOrder: songOrder,
            setlistOrder: setlistOrder
        )
    }

    // MARK: - Sync

    /// Switching on exchanges the library at once; switching off leaves it as it is.
    func setSyncEnabled(_ enabled: Bool) {
        guard let sync else { return }
        if enabled {
            sync.turnOn(now: now())
            exchangeWithCloud()
        } else {
            sync.turnOff(now: now())
        }
    }

    /// Call when the app becomes active.
    func appDidBecomeActive() {
        guard let sync else { return }
        sync.appOpened(now: now())
        exchangeWithCloud()
    }

    private func syncChanged() {
        syncEnabled = sync?.isOn ?? false
        syncStatus = sync?.status
    }

    /// Combines the library with iCloud and keeps what the user has open. It never touches the
    /// metronome's settings: none are applied and no haptic plays. A loaded song that arrived
    /// changed shows as edited, because the settings no longer match it. Only a loaded song's
    /// track that is another file, or none, reaches the metronome (`loadedTrackArrived`).
    /// It saves directly, so it cannot start itself again through `persistLibrary()`, and only
    /// when the exchange changed something, since this runs on every library change.
    private func exchangeWithCloud() {
        guard let sync, sync.isOn else { return }
        let before = currentLibraryState
        var state = before
        state.library = sync.exchange(library, now: now())
        state = state.sanitized()
        guard state != before else { return }
        let trackBefore = loadedTrack
        library = state.library
        loadedSongID = state.loadedSongID
        loadedFromSetlistID = state.loadedFromSetlistID
        selectedSetlistID = state.selectedSetlistID
        // This device's own: the orders stay, and only times for songs that went are dropped.
        lastPlayed = state.lastPlayed
        if loadedSongID != before.loadedSongID { loadedSongChanged() }
        if loadedTrack != trackBefore { loadedTrackArrived(replacing: trackBefore) }
        libraryStore.save(state)
        removeUnusedTrackFiles()
        syncSaveOffer()
        closeStageModeIfItsSetlistIsGone()
    }

    /// The loaded song's track changed on another device, or the song went. The same file with a
    /// new name, offset, count-in or mix changes nothing on the metronome: a new offset, count-in
    /// or mix makes the song edited, as `exchangeWithCloud` shows. A track removed or replaced
    /// stops playback only while playing with its file, and goes to 0:00; an attached one arrives
    /// missing and playback carries on. Either way the metronome takes the arrived track's offset,
    /// count-in and mix, or none.
    private func loadedTrackArrived(replacing old: BackingTrack?) {
        if let old, let track = loadedTrack, track.fileID == old.fileID { return }
        if isPlayingTrack { stop() }
        loadedTrackReplaced()
    }
}
