import Foundation
import Testing
@testable import Metronome

/// A clock the tests move by hand, so that a later change really is later.
@MainActor
private final class Clock {
    private var current = Date(timeIntervalSince1970: 2_000_000_000)

    func now() -> Date {
        current
    }

    func advance() {
        current += 10
    }
}

/// Saving the setlist editor's draft (9.2): only what the editor changed is written (5.1).
@MainActor
struct SetlistEditorModelTests {
    private let cloud = FakeCloudStore()
    private let clock = Clock()
    /// Where the single-device model keeps its library.
    private let libraryStore = LibraryStore(defaults: UserDefaults(suiteName: UUID().uuidString)!)

    private func settings(_ bpm: Int) -> MetronomeSettings {
        MetronomeSettings(bpm: bpm, timeSignature: .fourFour, accents: [1])
    }

    /// The songs A to E and the setlist Gig holding A, B and C, in that order.
    private struct Setup {
        let model: MetronomeModel
        let songs: [String: UUID]
        let gig: UUID

        subscript(_ name: String) -> UUID { songs[name]! }
    }

    private func makeLibrary(in model: MetronomeModel) -> Setup {
        var songs: [String: UUID] = [:]
        for (index, name) in ["A", "B", "C", "D", "E"].enumerated() {
            songs[name] = model.createSong(name: name, settings: settings(100 + index), addingTo: nil)!.id
        }
        let gig = model.makeSetlist("Gig", songs: [songs["A"]!, songs["B"]!, songs["C"]!])
        clock.advance()
        return Setup(model: model, songs: songs, gig: gig)
    }

    private func makeModel() -> Setup {
        let clock = clock
        let model = MetronomeModel(
            engine: FakeClickEngine(), store: SettingsStore(defaults: UserDefaults(suiteName: UUID().uuidString)!),
            haptics: FakeHaptics(), libraryStore: libraryStore, now: { clock.now() }, trackFiles: .temporary()
        )
        return makeLibrary(in: model)
    }

    private func draft(for setlist: UUID, in model: MetronomeModel) throws -> SetlistDraft {
        SetlistDraft(editing: try #require(model.library.setlist(id: setlist)))
    }

    private func record(_ setlist: UUID, in model: MetronomeModel) throws -> SetlistRecord {
        try #require(model.library.setlistRecords[setlist])
    }

    private func nameTime(_ setlist: UUID, in model: MetronomeModel) throws -> Date? {
        try record(setlist, in: model).parts[SetlistRecord.nameKey]?.time
    }

    private func orderTime(_ setlist: UUID, in model: MetronomeModel) throws -> Date? {
        try record(setlist, in: model).parts[SetlistRecord.orderKey]?.time
    }

    private func memberships(_ setlist: UUID, in model: MetronomeModel) throws -> [String: Membership] {
        try record(setlist, in: model).members
    }

    // MARK: - New setlist

    @Test func savingANewDraftMakesTheSetlistInOrder() throws {
        let setup = makeModel()
        let model = setup.model
        model.loadSong(setup["B"], from: nil)
        var draft = SetlistDraft(newWith: [setup["C"], setup["A"]])
        draft.name = "Encore"
        let id = try #require(model.saveSetlist(draft))
        let setlist = try #require(model.library.setlist(id: id))
        #expect(setlist.name == "Encore")
        #expect(setlist.songIDs == [setup["C"], setup["A"]])
        #expect(model.selectedSetlistID == id)
        #expect(model.loadedSongID == setup["B"])
        #expect(model.loadedFromSetlistID == nil)
        #expect(model.library.setlists.count == 2)
    }

    @Test func aNewDraftWithoutANameMakesNothing() {
        let setup = makeModel()
        let model = setup.model
        let library = model.library
        #expect(model.saveSetlist(SetlistDraft(newWith: [setup["A"]])) == nil)
        #expect(model.library.setlists.count == 1)
        #expect(model.library == library)
    }

    @Test func aNewDraftLeavesOutASongDeletedMeanwhile() throws {
        let setup = makeModel()
        let model = setup.model
        var draft = SetlistDraft(newWith: [setup["A"], setup["D"]])
        draft.name = "Encore"
        model.deleteSong(setup["D"])
        let id = try #require(model.saveSetlist(draft))
        #expect(model.library.setlist(id: id)?.songIDs == [setup["A"]])
    }

    // MARK: - Edit setlist

    @Test func anUntouchedDraftWritesNothing() throws {
        let setup = makeModel()
        let model = setup.model
        let library = model.library
        #expect(model.saveSetlist(try draft(for: setup.gig, in: model)) == nil)
        #expect(model.library == library)
    }

    @Test func savingARenameWritesOnlyTheName() throws {
        let setup = makeModel()
        let model = setup.model
        let nameBefore = try nameTime(setup.gig, in: model)
        let orderBefore = try orderTime(setup.gig, in: model)
        let membersBefore = try memberships(setup.gig, in: model)
        var draft = try draft(for: setup.gig, in: model)
        draft.name = "Friday"
        #expect(model.saveSetlist(draft) == setup.gig)
        #expect(model.library.setlist(id: setup.gig)?.name == "Friday")
        #expect(model.library.setlist(id: setup.gig)?.songIDs == [setup["A"], setup["B"], setup["C"]])
        #expect(try nameTime(setup.gig, in: model) == clock.now())
        #expect(try nameTime(setup.gig, in: model) != nameBefore)
        #expect(try orderTime(setup.gig, in: model) == orderBefore)
        #expect(try memberships(setup.gig, in: model) == membersBefore)
    }

    @Test func savingRemovalsAndAdditions() throws {
        let setup = makeModel()
        let model = setup.model
        let nameBefore = try nameTime(setup.gig, in: model)
        let orderBefore = try orderTime(setup.gig, in: model)
        let membersBefore = try memberships(setup.gig, in: model)
        var draft = try draft(for: setup.gig, in: model)
        draft.remove(setup["B"])
        draft.append([setup["D"], setup["E"]])
        #expect(model.saveSetlist(draft) == setup.gig)
        #expect(model.library.setlist(id: setup.gig)?.songIDs == [setup["A"], setup["C"], setup["D"], setup["E"]])
        let members = try memberships(setup.gig, in: model)
        #expect(members[setup["B"].uuidString]?.isIn == false)
        #expect(members[setup["D"].uuidString]?.isIn == true)
        #expect(members[setup["E"].uuidString]?.isIn == true)
        // Untouched parts keep their times.
        #expect(members[setup["A"].uuidString] == membersBefore[setup["A"].uuidString])
        #expect(members[setup["C"].uuidString] == membersBefore[setup["C"].uuidString])
        #expect(try nameTime(setup.gig, in: model) == nameBefore)
        #expect(try orderTime(setup.gig, in: model) == orderBefore)
        // The songs stay in the library.
        #expect(model.library.song(id: setup["B"]) != nil)
    }

    @Test func savingAMoveWritesTheOrder() throws {
        let setup = makeModel()
        let model = setup.model
        let nameBefore = try nameTime(setup.gig, in: model)
        let orderBefore = try orderTime(setup.gig, in: model)
        let membersBefore = try memberships(setup.gig, in: model)
        var draft = try draft(for: setup.gig, in: model)
        draft.move(fromOffsets: [1], toOffset: 0)
        #expect(model.saveSetlist(draft) == setup.gig)
        #expect(model.library.setlist(id: setup.gig)?.songIDs == [setup["B"], setup["A"], setup["C"]])
        let orderAfter = try #require(try orderTime(setup.gig, in: model))
        #expect(orderAfter > (orderBefore ?? .distantPast))
        #expect(try memberships(setup.gig, in: model) == membersBefore)
        #expect(try nameTime(setup.gig, in: model) == nameBefore)
    }

    @Test func savingAnAddedSongMovedToTheTop() throws {
        let setup = makeModel()
        let model = setup.model
        var draft = try draft(for: setup.gig, in: model)
        draft.append([setup["D"]])
        draft.move(fromOffsets: [3], toOffset: 0)
        model.saveSetlist(draft)
        #expect(model.library.setlist(id: setup.gig)?.songIDs == [setup["D"], setup["A"], setup["B"], setup["C"]])
    }

    @Test func aRemovedSongAddedBackIsSavedAtTheEnd() throws {
        let setup = makeModel()
        let model = setup.model
        let membersBefore = try memberships(setup.gig, in: model)
        var draft = try draft(for: setup.gig, in: model)
        draft.remove(setup["A"])
        draft.append([setup["A"]])
        model.saveSetlist(draft)
        #expect(model.library.setlist(id: setup.gig)?.songIDs == [setup["B"], setup["C"], setup["A"]])
        // Only the order is written: A never went out.
        #expect(try memberships(setup.gig, in: model) == membersBefore)
    }

    /// Every kind of change in one Save: each changed part gets the Save's time, and the parts left
    /// alone keep theirs.
    @Test func savingARenameRemovalAdditionAndMoveStampsEachChangedPart() throws {
        let setup = makeModel()
        let model = setup.model
        let membersBefore = try memberships(setup.gig, in: model)
        var draft = try draft(for: setup.gig, in: model)
        draft.name = "Friday"
        draft.remove(setup["B"])
        draft.append([setup["D"]])
        draft.move(fromOffsets: [2], toOffset: 0)
        clock.advance()
        let saved = clock.now()
        #expect(model.saveSetlist(draft) == setup.gig)

        #expect(model.library.setlist(id: setup.gig)?.name == "Friday")
        #expect(model.library.setlist(id: setup.gig)?.songIDs == [setup["D"], setup["A"], setup["C"]])
        #expect(try nameTime(setup.gig, in: model) == saved)
        // The order is stamped no earlier than the added song's time, so it places that song.
        let order = try #require(try orderTime(setup.gig, in: model))
        #expect(order >= saved && order < saved.addingTimeInterval(1))
        let members = try memberships(setup.gig, in: model)
        #expect(members[setup["B"].uuidString]?.isIn == false)
        #expect(members[setup["B"].uuidString]?.time == saved)
        #expect(members[setup["D"].uuidString]?.isIn == true)
        #expect(members[setup["D"].uuidString]?.time == saved)
        #expect(members[setup["A"].uuidString] == membersBefore[setup["A"].uuidString])
        #expect(members[setup["C"].uuidString] == membersBefore[setup["C"].uuidString])
    }

    @Test func takingOutTheLoadedSongLeavesItLoadedOnItsOwn() throws {
        let setup = makeModel()
        let model = setup.model
        model.loadSong(setup["B"], from: setup.gig)
        #expect(model.position?.index == 1)
        var draft = try draft(for: setup.gig, in: model)
        draft.remove(setup["B"])
        model.saveSetlist(draft)
        #expect(model.loadedSongID == setup["B"])
        #expect(model.loadedFromSetlistID == nil)
        #expect(model.position == nil)
    }

    @Test func takingOutTheLoadedSongLoadedOnItsOwnChangesNothingLoaded() throws {
        let setup = makeModel()
        let model = setup.model
        model.loadSong(setup["B"], from: nil)
        let other = try #require(model.saveSetlist({
            var draft = SetlistDraft(newWith: [setup["B"]])
            draft.name = "Other"
            return draft
        }()))
        model.loadSong(setup["B"], from: other)
        var draft = try draft(for: setup.gig, in: model)
        draft.remove(setup["B"])
        model.saveSetlist(draft)
        #expect(model.loadedSongID == setup["B"])
        #expect(model.loadedFromSetlistID == other)
    }

    @Test func movingTheLoadedSongKeepsItsSetlist() throws {
        let setup = makeModel()
        let model = setup.model
        model.loadSong(setup["C"], from: setup.gig)
        var draft = try draft(for: setup.gig, in: model)
        draft.move(fromOffsets: [2], toOffset: 0)
        model.saveSetlist(draft)
        #expect(model.position?.index == 0)
        #expect(model.loadedFromSetlistID == setup.gig)
    }

    @Test func savingADraftForADeletedSetlistDoesNothing() throws {
        let setup = makeModel()
        let model = setup.model
        var draft = try draft(for: setup.gig, in: model)
        model.deleteSetlist(setup.gig)
        let library = model.library
        draft.name = "Friday"
        #expect(model.saveSetlist(draft) == nil)
        #expect(model.library.setlists.contains { $0.name == "Friday" } == false)
        #expect(model.library == library)
    }

    @Test func savingDoesNotCountAsUsingTheSetlist() throws {
        let setup = makeModel()
        let model = setup.model
        let lastUsed = try record(setup.gig, in: model).lastUsed
        var draft = try draft(for: setup.gig, in: model)
        draft.name = "Friday"
        draft.remove(setup["A"])
        draft.append([setup["D"]])
        draft.move(fromOffsets: [0], toOffset: 3)
        model.saveSetlist(draft)
        #expect(try record(setup.gig, in: model).lastUsed == lastUsed)
        #expect(model.library.setlist(id: setup.gig)?.lastUsed == lastUsed)
    }

    @Test func aSavedDraftIsKeptOnTheDevice() throws {
        let setup = makeModel()
        let model = setup.model
        var draft = try draft(for: setup.gig, in: model)
        draft.name = "Friday"
        model.saveSetlist(draft)
        #expect(libraryStore.load().library == model.library)
        #expect(libraryStore.load().library.setlist(id: setup.gig)?.name == "Friday")
    }

    // MARK: - Changes from another device

    /// One phone with sync on the shared fake iCloud. Devices are numbered in the order they are
    /// made: the first is 0 for `cloud.send`.
    private func makeDevice() -> MetronomeModel {
        let clock = clock
        let model = MetronomeModel(
            engine: FakeClickEngine(),
            store: SettingsStore(defaults: UserDefaults(suiteName: UUID().uuidString)!),
            haptics: FakeHaptics(),
            libraryStore: LibraryStore(defaults: UserDefaults(suiteName: UUID().uuidString)!),
            sync: LibrarySync(cloud: cloud, defaults: UserDefaults(suiteName: UUID().uuidString)!, syncingDelay: .seconds(3600)),
            now: { clock.now() },
            trackFiles: .temporary()
        )
        model.setSyncEnabled(true)
        return model
    }

    /// A makes the library; B has it after a notice from iCloud.
    private func twoDevicesSharingGig() -> (a: Setup, b: MetronomeModel) {
        let a = makeLibrary(in: makeDevice())
        let b = makeDevice()
        cloud.send(.changed, toDevice: 1)
        return (a, b)
    }

    @Test func bothDevicesStartWithTheSameGig() {
        let (a, b) = twoDevicesSharingGig()
        #expect(b.library.setlist(id: a.gig)?.songIDs == [a["A"], a["B"], a["C"]])
    }

    @Test func aSongAddedElsewhereStaysAfterSave() throws {
        let (a, b) = twoDevicesSharingGig()
        var draft = try draft(for: a.gig, in: b)
        clock.advance()
        a.model.addSongs([a["D"]], toSetlist: a.gig)
        cloud.send(.changed, toDevice: 1)
        #expect(b.library.setlist(id: a.gig)?.songIDs == [a["A"], a["B"], a["C"], a["D"]])
        clock.advance()
        draft.move(fromOffsets: [0], toOffset: 3)
        #expect(b.saveSetlist(draft) == a.gig)
        let saved = try #require(b.library.setlist(id: a.gig)?.songIDs)
        #expect(saved == [a["B"], a["C"], a["A"], a["D"]])
        cloud.send(.changed, toDevice: 0)
        #expect(a.model.library.setlist(id: a.gig)?.songIDs == saved)
    }

    /// The reorder is saved on A before B's added song reaches A: the newer order wins whole and
    /// the song added on B goes to the end (5.1), on both devices.
    @Test func aReorderSavedBeforeASongAddedElsewhereArrivesKeepsBoth() throws {
        let (a, b) = twoDevicesSharingGig()
        var draft = try draft(for: a.gig, in: a.model)
        clock.advance()
        b.addSongs([a["D"]], toSetlist: a.gig)
        clock.advance()
        draft.move(fromOffsets: [2], toOffset: 0)
        #expect(a.model.saveSetlist(draft) == a.gig)

        cloud.send(.changed, toDevice: 0)
        cloud.send(.changed, toDevice: 1)
        for device in [a.model, b] {
            #expect(device.library.setlist(id: a.gig)?.songIDs == [a["C"], a["A"], a["B"], a["D"]])
        }
    }

    /// The setlist is deleted on A, and B saves its editor before the delete arrives: B's change is
    /// newer than the delete marker, so the setlist comes back with it on both devices (5.1).
    @Test func savingBeforeADeleteElsewhereArrivesBringsTheSetlistBack() throws {
        let (a, b) = twoDevicesSharingGig()
        var draft = try draft(for: a.gig, in: b)
        clock.advance()
        a.model.deleteSetlist(a.gig)
        clock.advance()
        draft.name = "Friday"
        #expect(b.saveSetlist(draft) == a.gig)

        cloud.send(.changed, toDevice: 0)
        cloud.send(.changed, toDevice: 1)
        for device in [a.model, b] {
            #expect(device.library.setlist(id: a.gig)?.name == "Friday")
            #expect(device.library.setlist(id: a.gig)?.songIDs == [a["A"], a["B"], a["C"]])
        }
    }

    @Test func aSongRemovedElsewhereStaysOut() throws {
        let (a, b) = twoDevicesSharingGig()
        var draft = try draft(for: a.gig, in: b)
        clock.advance()
        a.model.removeSong(a["B"], fromSetlist: a.gig)
        cloud.send(.changed, toDevice: 1)
        clock.advance()
        draft.name = "Friday"
        b.saveSetlist(draft)
        #expect(b.library.setlist(id: a.gig)?.songIDs == [a["A"], a["C"]])
        #expect(b.library.setlist(id: a.gig)?.name == "Friday")
        cloud.send(.changed, toDevice: 0)
        #expect(a.model.library.setlist(id: a.gig)?.songIDs == [a["A"], a["C"]])
        #expect(a.model.library.setlist(id: a.gig)?.name == "Friday")
    }

    @Test func aSongRemovedElsewhereStaysOutAfterAMove() throws {
        let (a, b) = twoDevicesSharingGig()
        var draft = try draft(for: a.gig, in: b)
        clock.advance()
        a.model.removeSong(a["B"], fromSetlist: a.gig)
        cloud.send(.changed, toDevice: 1)
        clock.advance()
        draft.move(fromOffsets: [2], toOffset: 0)
        b.saveSetlist(draft)
        #expect(b.library.setlist(id: a.gig)?.songIDs == [a["C"], a["A"]])
    }

    @Test func aNameChangedElsewhereIsKeptWhenTheFieldWasNot() throws {
        let (a, b) = twoDevicesSharingGig()
        var draft = try draft(for: a.gig, in: b)
        clock.advance()
        a.model.renameInEditor(a.gig, to: "Tour")
        cloud.send(.changed, toDevice: 1)
        clock.advance()
        draft.remove(a["C"])
        b.saveSetlist(draft)
        #expect(b.library.setlist(id: a.gig)?.name == "Tour")
        #expect(b.library.setlist(id: a.gig)?.songIDs == [a["A"], a["B"]])
        cloud.send(.changed, toDevice: 0)
        #expect(a.model.library.setlist(id: a.gig)?.name == "Tour")
        #expect(a.model.library.setlist(id: a.gig)?.songIDs == [a["A"], a["B"]])
    }

    @Test func aDraftDropsASongDeletedElsewhere() throws {
        let (a, b) = twoDevicesSharingGig()
        var draft = try draft(for: a.gig, in: b)
        clock.advance()
        a.model.deleteSong(a["B"])
        cloud.send(.changed, toDevice: 1)
        draft.keep(only: Set(b.library.songs.map(\.id)))
        #expect(draft.songIDs == [a["A"], a["C"]])
    }

    /// A deleted song keeps its membership (5.1), so a save after it dropped out of the draft
    /// does not take it out of the setlist: it is back in the setlist if it comes back.
    @Test func savingAfterASongWasDeletedElsewhereKeepsItsMembership() throws {
        let (a, b) = twoDevicesSharingGig()
        var draft = try draft(for: a.gig, in: b)
        clock.advance()
        a.model.deleteSong(a["B"])
        cloud.send(.changed, toDevice: 1)
        let membership = try memberships(a.gig, in: b)[a["B"].uuidString]
        draft.keep(only: Set(b.library.songs.map(\.id)))
        clock.advance()
        draft.name = "Friday"
        b.saveSetlist(draft)
        #expect(try memberships(a.gig, in: b)[a["B"].uuidString] == membership)
        #expect(membership?.isIn == true)
        #expect(b.library.setlist(id: a.gig)?.songIDs == [a["A"], a["C"]])
    }

    /// A song deleted on one device and edited later on a third comes back with its memberships
    /// (5.1). The editor that dropped it while it was gone did not take it out, so saving another
    /// change leaves it in the setlist everywhere.
    @Test func aSongDeletedElsewhereThatComesBackStaysInAfterASave() throws {
        let (a, b) = twoDevicesSharingGig()
        let c = makeDevice()
        cloud.send(.changed, toDevice: 2)
        #expect(c.library.setlist(id: a.gig)?.songIDs == [a["A"], a["B"], a["C"]])
        var draft = try draft(for: a.gig, in: b)
        clock.advance()
        a.model.deleteSong(a["B"])
        cloud.send(.changed, toDevice: 1)
        draft.keep(only: Set(b.library.songs.map(\.id)))
        #expect(draft.songIDs == [a["A"], a["C"]])
        #expect(draft.canSave == false)
        clock.advance()
        c.renameSong(a["B"], to: "B again")
        cloud.send(.changed, toDevice: 1)
        #expect(b.library.song(id: a["B"])?.name == "B again")
        #expect(b.library.setlist(id: a.gig)?.songIDs == [a["A"], a["B"], a["C"]])
        clock.advance()
        draft.name = "Friday"
        #expect(b.saveSetlist(draft) == a.gig)
        #expect(b.library.setlist(id: a.gig)?.songIDs == [a["A"], a["B"], a["C"]])
        cloud.send(.changed, toDevice: 0)
        cloud.send(.changed, toDevice: 2)
        for device in [a.model, b, c] {
            #expect(device.library.setlist(id: a.gig)?.name == "Friday")
            #expect(device.library.setlist(id: a.gig)?.songIDs == [a["A"], a["B"], a["C"]])
        }
    }
}
