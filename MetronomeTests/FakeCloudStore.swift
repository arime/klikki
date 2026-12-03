import Foundation
@testable import Metronome

/// iCloud key-value storage kept in memory. Two sync objects on one fake stand for two devices.
@MainActor
final class FakeCloudStore: CloudStore {
    private(set) var storage: [String: Data] = [:]
    /// Every set and remove, so a test can tell that nothing was written.
    private(set) var writes = 0
    /// Every listing of the keys and every value read, so a test can tell that nothing was read.
    private(set) var reads = 0
    var account: CloudAccount = .signedIn(Data([1]))
    /// The handler of the sync object created last.
    var onChange: (@MainActor (CloudChange) -> Void)? {
        didSet { if let onChange { handlers.append(onChange) } }
    }
    /// Every handler ever set, in order, one per device.
    private var handlers: [@MainActor (CloudChange) -> Void] = []
    private(set) var started = false

    var keys: [String] {
        reads += 1
        return Array(storage.keys)
    }

    func data(forKey key: String) -> Data? {
        reads += 1
        return storage[key]
    }

    func set(_ data: Data, forKey key: String) {
        storage[key] = data
        writes += 1
    }

    func remove(_ key: String) {
        storage[key] = nil
        writes += 1
    }

    /// Starts the count again, so a test can ignore what setting up wrote.
    func forgetWrites() {
        writes = 0
    }

    /// Starts the count again, so a test can ignore what setting up and checking read.
    func forgetReads() {
        reads = 0
    }

    func start() {
        started = true
    }

    func send(_ change: CloudChange) {
        onChange?(change)
    }

    /// Delivers a notice to one device only; 0 is the first sync object created on this store.
    func send(_ change: CloudChange, toDevice index: Int) {
        handlers[index](change)
    }

    /// Puts data in as if another device had written it, without counting a write.
    func plant(_ data: Data, forKey key: String) {
        storage[key] = data
    }
}
