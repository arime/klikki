#if DEBUG
import AVFoundation
import Foundation

/// A screen set up with sample songs for the App Store screenshots. Debug builds only.
///
/// `scripts/screenshots.sh` launches the app with `-screenshotScene <name>`. The scene's
/// library and settings live in their own defaults domain, so the simulator's real data is
/// never touched, and there is no iCloud. The App Store scenes play no sound or haptics (`trackSync`
/// has the real engine but stays stopped); the other track scenes play and vibrate for real, so the
/// click and the track can be heard together.
enum ScreenshotScene: String, CaseIterable {
    /// The metronome playing a song loaded from a setlist, with an accented beat sounding.
    case playing
    /// The library on the Songs tab, with the song loaded on its own marked: Copper
    /// Sky, first by name, so the list opens unscrolled.
    case library
    /// The library showing the setlist's view of the setlist the loaded song was
    /// loaded from, in its order.
    case setlist
    /// The library with no songs and no setlists. Not an App Store screenshot; for
    /// checking the empty tabs in the simulator.
    case emptyLibrary
    /// The Edit setlist editor of the sample setlist, over its view. Not an App Store screenshot.
    case setlistEdit
    /// The Add songs screen over the sample setlist's view, adding to the setlist itself. Not an
    /// App Store screenshot.
    case addSongs
    /// The Edit song editor of the loaded song, pushed from the Songs tab. Not an App Store
    /// screenshot.
    case editSong
    /// The Duplicate song editor of the loaded song, opened from the header menu over the
    /// metronome. Not an App Store screenshot.
    case duplicateSong
    /// The rhythm sheet over the metronome, opened from the time signature chip.
    case timeSignature
    /// The settings sheet.
    case settings
    /// The metronome with a song loaded from the setlist, stopped, and its tempo 4 BPM up, so
    /// the badge and the full header menu show. Not an App Store screenshot; for checking the
    /// header in the simulator.
    case edited
    /// The song of `edited` loaded on its own, stopped, so the pill shows without Previous and
    /// Next.
    case metronomeSolo
    /// Track content: a song with a playable backing track, loaded from the setlist and
    /// stopped. Not an App Store screenshot; for checking the screen in the simulator. The
    /// click and the track play for real, so their sync can be heard.
    case trackScreen
    /// Track content of `trackScreen`, playing from launch, so the dial's number marking the
    /// beat can be caught in a screenshot. It plays nothing: its beats come from a timer, so the
    /// screen pulses even where the simulator's audio does not run.
    case trackPlaying
    /// Track content of `trackScreen`, stopped part-way through the song with a song-length file,
    /// so the elapsed time shows and the transport is ready. On an engine that plays nothing.
    case trackReady
    /// Track content in Sync mode.
    case trackSync
    /// Sync mode of `trackSync` with the widest values the steppers show: 270 BPM and an offset
    /// of 25.40 s.
    case trackSyncWide
    /// Sync mode of `trackSync` with 9/8 chosen, as on the metronome screen, for the time signature
    /// beside Tempo.
    case trackSyncNine
    /// Sync mode of `trackSync`, stopped, with an engine that plays nothing: its beats come from a
    /// timer and its file time from the clock, count-in included, so Start, the tap pads and the
    /// transport can be tried where the simulator's audio does not run.
    case trackSyncTimer
    /// Sync mode of `trackSyncTimer`, playing from launch, with the compact playback card on every
    /// phone, so its Stop can be checked on a phone that shows the full-size card. Not an App Store
    /// screenshot.
    case trackSyncCompact
    /// Track content for the same song loaded on its own, outside the setlist.
    case trackSolo
    /// Track content for a song whose backing track's file is not on this device.
    case trackMissing
    /// Track content with the track on the setlist's first song, loaded from the setlist.
    case trackFirst
    /// Track content with the track on the setlist's last song, loaded from the setlist.
    case trackLast
    /// Track content in its no-track state: Backing tracks on and the sample library without a
    /// track, Seven Bridges loaded from the setlist. On an engine that plays nothing, as
    /// `trackSyncTimer`'s. Not an App Store screenshot.
    case trackNone
    /// Track content of `trackNone` with nothing loaded. Not an App Store screenshot.
    case trackNothingLoaded
    /// Track content with nothing loaded and the demo track as the loose track, at 120 BPM in 4/4,
    /// stopped. The click and the track play for real, as in `trackScreen`. Not an App Store
    /// screenshot.
    case trackLoose
    /// Stage mode for the sample setlist, stopped, with the loaded song's tile marked. Not an App
    /// Store screenshot; for checking stage mode in the simulator.
    case stage
    /// Stage mode with the track song's tile playing from launch, on an engine that plays nothing,
    /// as `trackSyncTimer`'s, so the beat dots and the track's time run where the simulator's audio
    /// does not.
    case stagePlaying
    /// Stage mode, stopped, for the sample setlist with eight more songs, sixteen in all, so the
    /// tiles scroll on every phone. Songs 2, 7 and 13 have the demo track and Backing tracks is
    /// on, so the track marks follow the mode switch; the first song is loaded from the setlist,
    /// so its tile is active. The click and the track play for real, as in `trackScreen`. Not an
    /// App Store screenshot; for checking stage mode's scrolling in the simulator.
    case stageLong

    /// The scenes with a backing track. They write their own audio file at launch, except
    /// the scene whose file is missing.
    var hasTrack: Bool {
        switch self {
        case .trackScreen, .trackPlaying, .trackReady, .trackSync, .trackSyncWide, .trackSyncNine, .trackSyncTimer, .trackSyncCompact, .trackSolo,
             .trackMissing, .trackFirst, .trackLast, .stagePlaying: true
        default: false
        }
    }

    /// The App Store scenes with a track, whose file is as long as a song so its times look real.
    private var hasSongLengthTrack: Bool {
        self == .trackReady || self == .trackSync || self == .stagePlaying
    }

    /// Where `trackReady` is stopped in the song: 1:42.
    private static let readyTrackSeconds: TimeInterval = 102

    /// The scenes with Backing tracks on and no track in the library.
    private var isNoTrack: Bool {
        self == .trackNone || self == .trackNothingLoaded
    }

    /// The scenes that launch with nothing loaded.
    private var isNothingLoaded: Bool {
        self == .trackNothingLoaded || self == .trackLoose
    }

    /// Where in the setlist the song with the track is.
    private var trackIndex: Int {
        switch self {
        case .trackFirst: 0
        case .trackLast: 7
        default: 1
        }
    }

    /// The scenes that open the library as the app launches.
    var opensLibrary: Bool {
        switch self {
        case .library, .setlist, .emptyLibrary, .setlistEdit, .addSongs, .editSong: true
        default: false
        }
    }

    /// The tab and the screens pushed over it that the library opens with in this scene, when
    /// they are not the ones it opens with anyway (8, "Where it opens").
    @MainActor
    func libraryOpening(in model: MetronomeModel) -> (tab: LibraryTab, path: [LibraryRoute])? {
        switch self {
        case .setlistEdit:
            guard let setlistID = model.loadedFromSetlistID else { return nil }
            return (.setlists, [.setlist(setlistID), .editSetlist(setlistID)])
        case .addSongs:
            guard let setlistID = model.loadedFromSetlistID else { return nil }
            return (.setlists, [.setlist(setlistID), .addSongs(toSetlist: setlistID)])
        case .editSong:
            guard let songID = model.loadedSongID else { return nil }
            return (.songs, [.editSong(songID)])
        default:
            return nil
        }
    }

    /// The scene the app was launched with, if any.
    static let current: ScreenshotScene? = UserDefaults.standard
        .string(forKey: "screenshotScene")
        .flatMap(ScreenshotScene.init(rawValue:))

    /// The beat shown sounding in the playing scene; accented in the loaded song.
    private static let soundingBeat = 5
    /// How long the playing scene's song has been playing: its readout starts at 2:14.
    private static let playingSeconds: TimeInterval = 134
    /// Every change time in the sample library; the date itself never shows.
    private static let date = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private static let suiteName = "metronome.screenshots"

    @MainActor
    func makeModel() -> MetronomeModel {
        guard let defaults = UserDefaults(suiteName: Self.suiteName) else {
            fatalError("The screenshot defaults domain could not be opened")
        }
        defaults.removePersistentDomain(forName: Self.suiteName)
        let settingsStore = SettingsStore(defaults: defaults)
        let libraryStore = LibraryStore(defaults: defaults)

        // The library scene loads Copper Sky, first by name, so the Songs tab opens unscrolled
        // with the card's top in view.
        var sample = SampleLibrary(
            now: Self.date, trackIndex: trackIndex, loadedIndex: self == .library ? 1 : self == .stageLong ? 0 : 2
        )
        let trackFiles = TrackFileStore(
            directory: FileManager.default.temporaryDirectory.appending(path: "ScreenshotTracks", directoryHint: .isDirectory)
        )
        if isNoTrack {
            trackFiles.removeAll(except: [])
        } else if self == .stageLong {
            sample.addLongSetlist(track: DemoTrack.make(in: trackFiles), now: Self.date)
        } else if self == .trackLoose {
            settingsStore.saveLooseTrack(DemoTrack.make(in: trackFiles))
        } else if self == .trackMissing {
            trackFiles.removeAll(except: [])
            sample.attachTrack(
                BackingTrack(fileID: UUID(), fileName: DemoTrack.fileName, offset: 50), now: Self.date
            )
        } else if hasTrack {
            var track = DemoTrack.make(
                in: trackFiles, seconds: hasSongLengthTrack ? DemoTrack.songSeconds : DemoTrack.testSeconds
            )
            if self == .trackSyncWide {
                track.offset = 2540
                sample.attachTrack(track, bpm: 270, now: Self.date)
            } else {
                sample.attachTrack(track, now: Self.date)
            }
        }
        if self == .emptyLibrary {
            libraryStore.save(LibraryState())
        } else {
            libraryStore.save(LibraryState(
                library: sample.library,
                loadedSongID: isNothingLoaded ? nil : sample.loadedSongID,
                // The library opens on the setlist its loaded song came from, so the scene
                // that shows all songs has the song loaded on its own.
                loadedFromSetlistID: self == .library || self == .trackSolo
                    || self == .metronomeSolo || isNothingLoaded ? nil : sample.setlistID,
                selectedSetlistID: self == .setlist
                    ? sample.setlistID : nil
            ))
        }
        // The loose track plays at the plain settings, which match the demo file's ticks.
        settingsStore.save(
            self == .trackLoose ? MetronomeSettings(bpm: 120, timeSignature: .fourFour, accents: [1]) : sample.loadedSettings
        )
        settingsStore.saveClickSound(.woodblock)
        // Stored rather than left to the switch's starting value, so a scene without a track keeps
        // the dock's Metronome content, the time and bar readout in `playing`, and the no-track
        // and loose-track scenes keep Track content, whatever that value or the sample library becomes.
        if !hasTrack { settingsStore.saveBackingTracksOn(isNoTrack || self == .trackLoose || self == .stageLong) }

        if self == .trackPlaying {
            let model = MetronomeModel(
                engine: ScreenshotEngine(soundingBeat: 1, repeats: true),
                store: settingsStore,
                haptics: NoHaptics(),
                libraryStore: libraryStore,
                now: { Self.date },
                trackFiles: trackFiles
            )
            model.togglePlayback()
            return model
        }
        if self == .trackReady {
            let model = MetronomeModel(
                engine: ScreenshotEngine(soundingBeat: 1, repeats: true, clocksTrack: true),
                store: settingsStore,
                haptics: NoHaptics(),
                libraryStore: libraryStore,
                now: { Self.date },
                trackFiles: trackFiles
            )
            model.seekTrack(to: Self.readyTrackSeconds)
            return model
        }
        if self == .trackSyncTimer || self == .trackSyncCompact || self == .stagePlaying || isNoTrack {
            let model = MetronomeModel(
                engine: ScreenshotEngine(soundingBeat: 1, repeats: true, clocksTrack: true),
                store: settingsStore,
                haptics: NoHaptics(),
                libraryStore: libraryStore,
                now: { Self.date },
                trackFiles: trackFiles
            )
            if self == .trackSyncTimer || self == .trackSyncCompact {
                model.enterSyncMode()
                if self == .trackSyncCompact { model.togglePlayback() }
            } else if self == .stagePlaying, let trackSongID = sample.loadedSongID {
                // The track song is the loaded one.
                model.enterStageMode(setlistID: sample.setlistID)
                model.tapStageTile(trackSongID)
            }
            return model
        }
        if hasTrack || self == .trackLoose || self == .stageLong {
            let model = MetronomeModel(
                engine: AudioClickEngine(),
                store: settingsStore,
                haptics: Haptics(),
                libraryStore: libraryStore,
                now: { Self.date },
                trackFiles: trackFiles
            )
            if self == .stageLong { model.enterStageMode(setlistID: sample.setlistID) }
            if self == .trackSync || self == .trackSyncWide || self == .trackSyncNine { model.enterSyncMode() }
            if self == .trackSyncNine { model.selectTimeSignature(.nineEight) }
            return model
        }
        let model = MetronomeModel(
            engine: ScreenshotEngine(soundingBeat: Self.soundingBeat),
            store: settingsStore,
            haptics: NoHaptics(),
            libraryStore: libraryStore,
            now: { Self.date }
        )
        if self == .playing {
            model.togglePlayback()
            // The engine sounds a single beat, so the readout is seeded with a run already going;
            // its time runs on from 2:14.
            let settings = sample.loadedSettings
            let bar = 1 + Int(Self.playingSeconds * Double(settings.bpm) / 60) / settings.timeSignature.beatsPerBar
            model.showPlayCount(PlayCount(
                runningSince: ProcessInfo.processInfo.systemUptime - Self.playingSeconds, bar: bar
            ))
        }
        if self == .edited { model.nudgeBPM(by: 4) }
        if self == .stage { model.enterStageMode(setlistID: sample.setlistID) }
        return model
    }
}

/// A file to test sync by ear, named as the track song so it can show in the App Store
/// screenshots: half a second of silence, then from 0.50 s a tick every half second (120 BPM),
/// higher on each bar's first beat in 4/4, over a quiet low tone. 30 seconds long, or as long as
/// a song for the App Store scenes.
private enum DemoTrack {
    static let fileName = "Copper Sky.wav"
    static let testSeconds = 30.0
    /// 3:24.
    static let songSeconds = 204.0
    private static let sampleRate = 44_100.0
    private static let offset = 0.5
    private static let beatInterval = 0.5

    /// Stores the file under a new identifier and returns its track, at 120 BPM with the offset at 0.50 s.
    static func make(in store: TrackFileStore, seconds: TimeInterval = testSeconds) -> BackingTrack {
        let fileID = UUID()
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        let source = folder.appending(path: fileName)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try write(to: source, seconds: seconds)
            store.removeAll(except: [])
            try store.store(source, as: fileID)
            try? FileManager.default.removeItem(at: folder)
        } catch {
            fatalError("The demo track could not be written: \(error)")
        }
        return BackingTrack(fileID: fileID, fileName: fileName, offset: Int(offset * 100))
    }

    private static func write(to url: URL, seconds: TimeInterval) throws {
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else {
            throw TrackAudioError.unreadable
        }
        let frames = AVAudioFrameCount(seconds * sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let samples = buffer.floatChannelData?[0]
        else { throw TrackAudioError.unreadable }
        buffer.frameLength = frames
        let start = Int(offset * sampleRate)
        for frame in 0..<Int(frames) {
            guard frame >= start else {
                samples[frame] = 0
                continue
            }
            let time = Double(frame - start) / sampleRate
            let beat = Int(time / beatInterval)
            let sinceBeat = time - Double(beat) * beatInterval
            let pitch = beat % 4 == 0 ? 2_000.0 : 1_400.0
            let tick = 0.6 * sin(2 * .pi * pitch * sinceBeat) * exp(-sinceBeat / 0.012)
            let tone = 0.04 * sin(2 * .pi * 110 * time)
            samples[frame] = Float(tick + tone)
        }
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
        ]
        let file = try AVAudioFile(forWriting: url, settings: settings, commonFormat: .pcmFormatFloat32, interleaved: false)
        try file.write(from: buffer)
    }
}

/// A gig setlist and a few practice songs, with the third song of the setlist loaded unless a
/// scene asks for another.
private struct SampleLibrary {
    private(set) var library = Library()
    private(set) var setlistID = UUID()
    private(set) var loadedSongID: UUID?
    private(set) var loadedSettings = MetronomeSettings()
    /// The song that gets the track: Copper Sky, at 120 BPM in 4/4 like the demo track, unless
    /// a scene needs the track at an end of the setlist.
    private var trackSongID: UUID?

    /// Gives the track song a backing track at `bpm`, the song's tempo, which is 120 like the
    /// demo file's ticks unless a scene needs another, and loads it in place of the third song.
    mutating func attachTrack(_ track: BackingTrack, bpm: Int = 120, now: Date) {
        guard let trackSongID, var settings = library.song(id: trackSongID)?.settings else { return }
        settings.setBPM(bpm)
        library.updateSong(trackSongID, settings: settings, now: now)
        library.setTrack(trackSongID, to: track, now: now)
        loadedSongID = trackSongID
        loadedSettings = library.song(id: trackSongID)?.settings ?? settings
    }

    /// Adds eight more songs to the end of the setlist, sixteen in all, and gives `track` to songs
    /// 2, 7 and 13. The songs loaded and given a track by `init` and `attachTrack` stay as they are.
    mutating func addLongSetlist(track: BackingTrack, now: Date) {
        let more: [(String, Int, TimeSignature, Set<Int>)] = [
            ("Glass Harbour", 108, .fourFour, [1]),
            ("Tin Roof Rain", 90, .sixEight, [1, 4]),
            ("Lanterns", 176, .threeFour, [1]),
            ("Hollow Hill", 58, .twelveEight, [1, 4, 7, 10]),
            ("Ballad of the Long Way Home Tonight", 120, .fourFour, [1, 3]),
            ("Fast Lane", 212, .twoFour, [1]),
            ("Seventh Wave", 132, .sevenEight, [1, 3, 5]),
            ("Encore", 160, .nineEight, [1, 3, 5, 7]),
        ]
        for entry in more {
            guard let song = add(entry, now: now) else { continue }
            library.add(song.id, toSetlist: setlistID, now: now)
        }
        let songs = library.songs(inSetlist: setlistID)
        for index in [1, 6, 12] where index < songs.count {
            library.setTrack(songs[index].id, to: track, now: now)
        }
    }

    /// `trackIndex` is the place in the setlist of the song that a track can be attached to;
    /// `loadedIndex` the place of the song that is loaded.
    init(now: Date, trackIndex: Int = 1, loadedIndex: Int = 2) {
        let setlist: [(String, Int, TimeSignature, Set<Int>)] = [
            ("Harbour Lights", 96, .fourFour, [1]),
            ("Copper Sky", 120, .fourFour, [1, 3]),
            ("Seven Bridges", 168, .sevenEight, [1, 3, 5]),
            ("Midnight Ferry", 72, .sixEight, [1, 4]),
            ("Waltz for June", 138, .threeFour, [1]),
            ("Slow Burn", 64, .twelveEight, [1, 4, 7, 10]),
            ("Northern Line", 152, .fiveFour, [1, 4]),
            ("Last Orders", 184, .twoFour, [1]),
        ]
        let practice: [(String, Int, TimeSignature, Set<Int>)] = [
            ("Paradiddle warm-up", 80, .fourFour, [1]),
            ("Scales in thirds", 100, .fourFour, [1]),
            ("Odd-time drill", 140, .nineEight, [1, 3, 5, 7]),
        ]
        setlistID = library.addSetlist(name: "Friday gig", now: now).id
        for (index, entry) in setlist.enumerated() {
            guard let song = add(entry, now: now) else { continue }
            library.add(song.id, toSetlist: setlistID, now: now)
            if index == trackIndex { trackSongID = song.id }
            if index == loadedIndex {
                loadedSongID = song.id
                loadedSettings = song.settings
            }
        }
        for entry in practice { add(entry, now: now) }
    }

    @discardableResult
    private mutating func add(_ entry: (String, Int, TimeSignature, Set<Int>), now: Date) -> Song? {
        let settings = MetronomeSettings(bpm: entry.1, timeSignature: entry.2, accents: entry.3)
        return library.addSong(name: entry.0, settings: settings, now: now)
    }
}

/// Plays nothing. Starting reports one beat, so the screen shows it sounding and stays still;
/// one that repeats goes on reporting a beat at the tempo until stopped. One that clocks the track
/// reports a file time that runs with the clock from where the run starts, negative during the
/// count-in, and follows seeks and tempo changes.
@MainActor
private final class ScreenshotEngine: ClickEngine {
    var onBeat: ((ScheduledBeat) -> Void)?
    var onStopped: (() -> Void)?
    private let soundingBeat: Int
    private let repeats: Bool
    private let clocksTrack: Bool
    private var ticker: Task<Void, Never>?
    private var settings = MetronomeSettings()
    /// The file time at `clockStart`; nil unless playing with a track.
    private var trackStart: TimeInterval?
    private var clockStart = ContinuousClock.now
    /// Count-in beats for the run about to start; set by a start with a track.
    private var pendingCountIn = 0

    init(soundingBeat: Int, repeats: Bool = false, clocksTrack: Bool = false) {
        self.soundingBeat = soundingBeat
        self.repeats = repeats
        self.clocksTrack = clocksTrack
    }

    func start(with settings: MetronomeSettings) throws {
        self.settings = settings
        let first = ScheduledBeat(
            beat: soundingBeat, isAccented: settings.accents.contains(soundingBeat), sampleTime: 0
        )
        guard repeats else {
            // After start returns, as from the audio engine: the model counts as playing by then.
            Task { @MainActor [weak self] in self?.onBeat?(first) }
            return
        }
        let firstBeat = soundingBeat
        // The count-in's beats left, counted down to beat 1 at the offset when the run clocks one.
        let countIn = pendingCountIn
        pendingCountIn = 0
        ticker = Task { @MainActor [weak self] in
            var beat = countIn > 0 ? 1 : firstBeat
            var countInLeft = countIn
            while !Task.isCancelled, let self {
                let current = self.settings
                let scheduled = ScheduledBeat(
                    beat: beat, isAccented: current.accents.contains(beat), sampleTime: 0,
                    countInBeatsLeft: countInLeft
                )
                self.onBeat?(scheduled)
                countInLeft = max(countInLeft - 1, 0)
                beat = beat % current.timeSignature.beatsPerBar + 1
                try? await Task.sleep(for: .seconds(60 / Double(max(current.bpm, 1))))
            }
        }
    }

    var onTrackEnded: (() -> Void)?
    var trackTime: TimeInterval? {
        guard let trackStart else { return nil }
        let elapsed = ContinuousClock.now - clockStart
        return trackStart + Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
    }

    func start(with settings: MetronomeSettings, track: TrackPlayback) throws {
        if clocksTrack {
            trackStart = track.startTime
            clockStart = .now
            // The count-in's clicks come first only when the file starts after them.
            pendingCountIn = track.startTime < 0 ? -track.firstClickIndex : 0
        }
        try start(with: settings)
    }

    func update(_ settings: MetronomeSettings, startNewBar: Bool) {
        self.settings = settings
    }

    func seekTrack(to time: TimeInterval) {
        guard trackStart != nil else { return }
        trackStart = time
        clockStart = .now
    }
    func setOffset(_ offset: TimeInterval) {}
    func setMix(clickGain: Float, trackGain: Float) {}
    func setMuted(_ muted: Bool) {}
    func setSound(_ sound: ClickSound) {}
    func preview(_ sound: ClickSound) {}

    func stop() {
        ticker?.cancel()
        ticker = nil
        trackStart = nil
    }
}

@MainActor
private struct NoHaptics: HapticsPlaying {
    func beat(accented: Bool) {}
    func selection() {}
    func transport() {}
    func success() {}
    func lift() {}
    func drop() {}
}
#endif
