import SwiftUI
import UniformTypeIdentifiers

/// The song editor (10): New song, Edit song and Duplicate song. Pushed in the library, or shown
/// on its own over the metronome screen with a × in the back button's place. The tempo, time
/// signature and accents in it can be changed without touching the metronome; `Save` in its top
/// row writes them, and leaving it any other way saves nothing.
struct SongEditor: View {
    enum Purpose: Hashable, Identifiable {
        /// The library's + or an empty library's New song, or the Add songs screen's New song row.
        case new
        /// Save as new song in the header menu.
        case saveAsNew
        case edit(UUID)
        /// Duplicate in a song's row menu, or Duplicate song in the header menu.
        case duplicate(UUID, fromMetronome: Bool)

        var id: Self { self }
    }

    enum Presentation: Equatable {
        /// Pushed in the library; a nil name shows the back button's chevron alone.
        case pushed(backName: String?)
        case onItsOwn
    }

    @Environment(MetronomeModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.librarySideMargin) private var margin

    let purpose: Purpose
    let presentation: Presentation
    /// Called with the new song's id after `.new` saved it, before the editor pops; nil from the
    /// Songs tab. Never called when the editor is left without saving or `createSong` returns nil.
    var created: ((UUID) -> Void)? = nil

    @State private var name = ""
    @State private var draft = MetronomeSettings()
    /// The values are taken once, as the editor first appears.
    @State private var hasOpened = false
    /// Edit song: the song as saved when the editor opened; saving writes only what differs (10.2).
    @State private var baseline: SongEditBaseline?
    /// The name and settings the editor opened with.
    @State private var start: SongEditorStart?
    /// The tempo typed in place and the time signature row opened in place; no sheet opens over the
    /// library's.
    @State private var editors = InlineEditors()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// What saving does to the backing track; the row shows the result.
    @State private var trackEdit = TrackEdit.keep
    /// The source song has a track whose file is not on this device. Read once, as the editor opens.
    @State private var isSavedTrackMissing = false
    @State private var isFilePickerShown = false
    /// The file being copied and read; while set the row is dimmed and `Save` waits.
    @State private var pickToRead: URL?
    @State private var isUnplayableShown = false
    @State private var isTrackNotStoredShown = false
    @FocusState private var isNameFocused: Bool
    @AccessibilityFocusState private var isSignatureRowFocused: Bool

    static func title(for purpose: Purpose) -> String {
        switch purpose {
        case .new, .saveAsNew: "New song"
        case .edit: "Edit song"
        case .duplicate: "Duplicate song"
        }
    }

    /// The song the editor starts from: the edited song or the duplicated one.
    private var sourceID: UUID? {
        switch purpose {
        case .new, .saveAsNew: nil
        case .edit(let id), .duplicate(let id, _): id
        }
    }

    private var sourceSong: Song? {
        sourceID.flatMap(model.library.song(id:))
    }

    /// Edit song also needs something changed; the others only a name. Never while a picked file
    /// is read.
    private var canSave: Bool {
        guard !isReadingPick else { return false }
        let changes: SongSheetChanges =
            if case .edit = purpose, let sourceSong { SongSheetChanges(editing: sourceSong) } else { .newSong }
        return changes.canSave(name: name, settings: draft, track: trackEdit)
    }

    private var isReadingPick: Bool {
        pickToRead != nil
    }

    /// Something was changed since the editor opened, or a picked file is being read.
    private var hasChanges: Bool {
        isReadingPick || start?.hasChanges(name: name, settings: draft, track: trackEdit) == true
    }

    /// The track the editor starts from: the edited or duplicated song's, or for Save as new song
    /// with nothing loaded the loose track, which the new song takes unless it is removed (10.1).
    private var sourceTrack: BackingTrack? {
        if case .saveAsNew = purpose { return model.loadedSongID == nil ? model.looseTrack : nil }
        return sourceSong?.track
    }

    private var trackState: TrackRowState {
        TrackRowState(saved: sourceTrack, isSavedMissing: isSavedTrackMissing, edit: trackEdit)
    }

    /// The file picked in this editor, while there is one; its copy is the editor's to delete.
    private var pickedTrack: PickedTrack? {
        if case .attach(let picked) = trackEdit { return picked }
        return nil
    }

    /// Changes the track edit, deleting the copy of a pick it no longer holds.
    private func setTrackEdit(_ edit: TrackEdit) {
        if let old = pickedTrack, edit != trackEdit { PickedFileReader.discard(old) }
        trackEdit = edit
    }

    var body: some View {
        VStack(spacing: 0) {
            LibraryTopRow(leading: leading, title: Self.title(for: purpose)) {
                TopRowAction(title: "Save", accessibilityLabel: "Save", isReady: canSave, action: save)
            }
            ScrollViewReader { scroller in
                ScrollView {
                    VStack(alignment: .leading, spacing: Self.sectionGap) {
                        group("NAME") { nameField }
                        group("TEMPO") { tempo }
                            .id(InlineEditors.Part.tempo)
                        signatureRow
                        accentsGroup
                            .id(InlineEditors.Part.timeSignature)
                        group("BACKING TRACK") { backingTrack }
                    }
                    .padding(.horizontal, margin)
                    .padding(.top, 28)
                    .padding(.bottom, 28)
                }
                .scrollDismissesKeyboard(.interactively)
                // The tempo being typed stays above the keyboard, and opened choices come into view.
                .onChange(of: editors.open) { _, open in
                    guard let open else { return }
                    Task { @MainActor in
                        withAnimation(TimeSignatureChoices.animation(reduceMotion: reduceMotion)) {
                            scroller.scrollTo(open, anchor: open == .tempo ? nil : .bottom)
                        }
                    }
                }
            }
        }
        .background(Theme.ink)
        .libraryHasUnsavedChanges(hasChanges)
        .onAppear(perform: open)
        // The edited or duplicated song deleted elsewhere takes the editor away.
        .onChange(of: model.library.songs.map(\.id)) { _, ids in
            if let sourceID, !ids.contains(sourceID) { dismiss() }
        }
        .onChange(of: name) { _, newName in
            if newName.count > Library.maxNameLength { name = String(newName.prefix(Library.maxNameLength)) }
        }
        .fileImporter(isPresented: $isFilePickerShown, allowedContentTypes: [.audio]) { result in
            switch result {
            case .success(let url):
                pickToRead = url
            case .failure(let error):
                // Closing the picker is not a failure to read a file.
                if (error as? CocoaError)?.code != .userCancelled { isUnplayableShown = true }
            }
        }
        // Leaving the editor cancels the read; a copy that arrives then is deleted.
        .task(id: pickToRead) {
            guard let url = pickToRead,
                  let result = await PickedFileReader.readInBackground(url) else { return }
            switch result {
            case .success(let picked): setTrackEdit(.attach(picked))
            case .failure: isUnplayableShown = true
            }
            pickToRead = nil
        }
        // A pick that was not saved is not needed any more; after a save the model has its own copy.
        .onDisappear {
            if let pickedTrack { PickedFileReader.discard(pickedTrack) }
            editors.close()
        }
        .alert("This file can't be played", isPresented: $isUnplayableShown) {
            Button("OK", role: .cancel) {}
        }
        .alert("The track couldn't be saved", isPresented: $isTrackNotStoredShown) {
            Button("OK", role: .cancel) {}
        }
    }

    private var leading: LibraryTopRow<TopRowAction>.Leading {
        switch presentation {
        case .pushed(let backName): .back(name: backName, action: { dismiss() })
        case .onItsOwn: .close(action: { dismiss() })
        }
    }

    /// New song starts from the metronome's settings with the keyboard up (10.1). Edit song from
    /// the saved name and, for the loaded song, the metronome's current settings (10.2); the
    /// keyboard waits for a tap on the name, as the change is more often to the tempo or accents.
    /// Duplicate song from the song as saved, named as its copy (10.4).
    private func open() {
        guard !hasOpened else { return }
        hasOpened = true
        switch purpose {
        case .new, .saveAsNew:
            draft = model.settings
            isNameFocused = true
        case .edit:
            guard let song = sourceSong else { return }
            name = song.name
            draft = model.editSongSettings(for: song)
            baseline = SongEditBaseline(song)
            isSavedTrackMissing = song.track != nil && !model.hasTrackFile(for: song)
        case .duplicate:
            guard let song = sourceSong else { return }
            name = Library.copyName(of: song.name)
            draft = song.settings
            isSavedTrackMissing = song.track != nil && !model.hasTrackFile(for: song)
        }
        start = SongEditorStart(name: name, settings: draft)
    }

    /// When a picked or copied file cannot be stored nothing is saved: the editor stays open with
    /// everything entered, the pick included, and says so (10.3, 10.4).
    private func save() {
        isNameFocused = false
        // A tempo being typed is saved with the rest.
        editors.close()
        let picked = pickedTrack
        let saved: UUID?
        switch purpose {
        case .new:
            let song = model.createSong(name: name, settings: draft, addingTo: nil, track: picked)
            if let song { created?(song.id) }
            saved = song?.id
        case .saveAsNew:
            saved = model.saveAsNewSong(name: name, settings: draft, track: trackEdit)?.id
        case .edit(let id):
            saved = model.editSong(id, name: name, settings: draft, track: trackEdit, openedFrom: baseline) ? id : nil
        case .duplicate(let id, let fromMetronome):
            saved = model.duplicateSong(id, name: name, settings: draft, track: trackEdit, loading: fromMetronome)?.id
        }
        guard let saved else {
            isTrackNotStoredShown = true
            return
        }
        // The list the editor goes back to scrolls to the song's row (8.2, 8.3, 9.3).
        if presentation != .onItsOwn { model.noteSavedSong(saved) }
        // The model has copied the picked file into its own store; the editor's copy goes.
        if let picked { PickedFileReader.discard(picked) }
        dismiss()
    }

    // MARK: - The parts

    /// A group with its label 10 pt above it (10).
    private func group(_ label: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: label, variant: .editor)
                .frame(maxWidth: .infinity, alignment: .leading)
            content()
        }
    }

    private var nameField: some View {
        TextField(
            "Song title",
            text: $name,
            prompt: Text("Song title").textStyle(.nameFieldPrompt).foregroundStyle(Theme.mutedDim)
        )
        .textStyle(.nameField)
        .foregroundStyle(Theme.dialWhite)
        .tint(Theme.amber)
        // Names are often not words; a correction would be applied when Save ends editing.
        .autocorrectionDisabled()
        .submitLabel(.done)
        .focused($isNameFocused)
        .padding(.horizontal, 18)
        .frame(height: 56)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .putsKeyboardAwayOnTapOutside(isFocused: isNameFocused)
        .accessibilityLabel("Song name")
    }

    /// − / + while a tempo is typed step from the typed tempo.
    private var tempo: some View {
        HStack(spacing: 12) {
            StepButton(symbol: "minus", label: "Slower", size: 56, fill: Theme.surface, symbolSize: 22) {
                editors.commitTyping()
                draft.setBPM(draft.bpm - 1)
            }
            Spacer(minLength: 0)
            // Tapping the number types a tempo in its place, as on the dial.
            if editors.open == .tempo {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    InlineNumberField(
                        editors: editors,
                        font: TextStyle.editorTempo.font.monospacedDigit(),
                        tracking: TextStyle.editorTempo.tracking,
                        hugsText: true
                    )
                    bpmLabel
                }
                .lineLimit(1)
                .frame(height: 64)
            } else {
                Button {
                    editors.beginTempo(current: draft.bpm) { draft.setBPM($0) }
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(draft.bpm)")
                            .textStyle(.editorTempo)
                            .monospacedDigit()
                            .foregroundStyle(Theme.dialWhite)
                        bpmLabel
                    }
                    .lineLimit(1)
                    .frame(height: 64)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Tempo")
                .accessibilityValue("\(draft.bpm) beats per minute")
                .accessibilityHint("Type a tempo")
                .accessibilityAddTraits(.isButton)
            }
            Spacer(minLength: 0)
            StepButton(symbol: "plus", label: "Faster", size: 56, fill: Theme.surface, symbolSize: 22) {
                editors.commitTyping()
                draft.setBPM(draft.bpm + 1)
            }
        }
    }

    private var bpmLabel: some View {
        Text("BPM")
            .textStyle(.bpmLabel)
            .foregroundStyle(Theme.muted)
            .accessibilityHidden(true)
    }

    /// The row opens its choices in the accent tiles' place; choosing one, or the row again,
    /// closes them.
    private var signatureRow: some View {
        let isOpen = editors.open == .timeSignature
        return Button {
            isNameFocused = false
            withAnimation(TimeSignatureChoices.animation(reduceMotion: reduceMotion)) {
                editors.toggleTimeSignature()
            }
        } label: {
            HStack(spacing: 12) {
                Text("Time signature")
                    .textStyle(.settingRow)
                    .foregroundStyle(Theme.dialWhite)
                Spacer(minLength: 0)
                Text(draft.timeSignature.rawValue)
                    .textStyle(.timeSignature)
                    .foregroundStyle(Theme.amber)
                Image(systemName: "chevron.right")
                    .textStyle(.rowChevron)
                    .foregroundStyle(Theme.mutedDim)
                    .rotationEffect(.degrees(isOpen ? 90 : 0))
            }
            .padding(.leading, 20)
            .padding(.trailing, 18)
            .frame(height: 60)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Time signature")
        .accessibilityValue(TimeSignatureChoices.spokenValue(draft.timeSignature, isOpen: isOpen))
        .accessibilityAddTraits(.isButton)
        .accessibilityFocused($isSignatureRowFocused)
    }

    /// `ACCENTS` and the tiles, or while the row is open the choices close under the row, in
    /// their place, with the accents kept there hidden so that nothing below moves.
    private var accentsGroup: some View {
        AccentsOrChoices(
            isOpen: editors.open == .timeSignature,
            selected: draft.timeSignature,
            sectionGap: Self.sectionGap,
            idleFill: Theme.surface,
            choose: choose
        ) {
            VStack(alignment: .leading, spacing: 10) {
                SectionLabel(text: "ACCENTS", variant: .editor)
                    .frame(maxWidth: .infinity, alignment: .leading)
                accents
            }
        }
    }

    /// Sets the editor's signature and closes the row, VoiceOver going back to it as the
    /// choices go.
    private func choose(_ signature: TimeSignature) {
        draft.setTimeSignature(signature)
        withAnimation(TimeSignatureChoices.animation(reduceMotion: reduceMotion)) { editors.close() }
        isSignatureRowFocused = true
    }

    private static let oneRowTileHeight: CGFloat = 64
    /// Between the editor's groups.
    private static let sectionGap: CGFloat = 26

    /// 64 pt tiles with 18 pt corners, or the metronome screen's two rows in 9/8 and 12/8.
    private var accents: some View {
        let rows = AccentTiles.rows(forBeats: draft.timeSignature.beatsPerBar)
        let isCompact = rows.count > 1
        return VStack(spacing: AccentTiles.rowGap) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: AccentTiles.tileGap) {
                    ForEach(row, id: \.self) { beat in
                        BeatTile(
                            beat: beat,
                            isAccented: draft.accents.contains(beat),
                            isSounding: false,
                            soundsAccented: false,
                            isCompact: isCompact,
                            height: isCompact ? AccentTiles.twoRowTileHeight : Self.oneRowTileHeight,
                            idleFill: Theme.surface,
                            oneRowCornerRadius: Theme.cardRadius,
                            oneRowNumberSize: 26
                        ) {
                            draft.toggleAccent(beat: beat)
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Accents")
    }

    /// Attaches, replaces or removes the track (10.3). The text opens the Files picker in every
    /// state; × is a separate target that only removes.
    private var backingTrack: some View {
        let state = trackState
        return HStack(spacing: 0) {
            Button {
                isNameFocused = false
                isFilePickerShown = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "music.note")
                        .textStyle(.fieldSymbol)
                        .foregroundStyle(Theme.muted)
                    Group {
                        switch state {
                        case .none:
                            Text("Add backing track").foregroundStyle(Theme.dialWhite)
                        case .file(let fileName):
                            Text(fileName).foregroundStyle(Theme.dialWhite)
                        case .missing:
                            Text("Track missing").foregroundStyle(Theme.amber)
                        }
                    }
                    .textStyle(.settingRow)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    Spacer(minLength: 0)
                }
                .padding(.leading, 18)
                // Without ×, the text keeps clear of the row's right end.
                .padding(.trailing, state == .none ? 18 : 0)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(trackLabel(for: state))
            .accessibilityAddTraits(.isButton)
            if state != .none {
                Button(action: removeTrack) {
                    Image(systemName: "xmark")
                        .textStyle(.fieldSymbol)
                        .foregroundStyle(Theme.muted)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Remove backing track")
            }
        }
        .frame(height: 60)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .opacity(isReadingPick ? 0.4 : 1)
        .allowsHitTesting(!isReadingPick)
    }

    private func trackLabel(for state: TrackRowState) -> String {
        switch state {
        case .none: "Add backing track"
        case .file(let fileName): "Backing track, \(fileName)"
        case .missing: "Track missing"
        }
    }

    /// Back to no track. A file picked for a song that had none just goes away, so saving
    /// never asks to remove a track that is not there.
    private func removeTrack() {
        setTrackEdit(sourceTrack == nil ? .keep : .remove)
    }
}
