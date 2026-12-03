import Foundation

/// The real iCloud key-value storage, a thin layer over NSUbiquitousKeyValueStore.
@MainActor
final class UbiquitousCloudStore: CloudStore {
    private static let accountArchiveKey = "metronome.sync.accountArchive"

    private let store = NSUbiquitousKeyValueStore.default
    private let defaults: UserDefaults
    private var observer: NSObjectProtocol?

    var onChange: (@MainActor (CloudChange) -> Void)?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var keys: [String] { Array(store.dictionaryRepresentation.keys) }

    func data(forKey key: String) -> Data? { store.data(forKey: key) }

    func set(_ data: Data, forKey key: String) { store.set(data, forKey: key) }

    func remove(_ key: String) { store.removeObject(forKey: key) }

    /// The current account token, read fresh each time so a switch of account shows up.
    ///
    /// The archived token last returned is remembered, and while the signed-in token is equal to
    /// it those same bytes are returned again. So the value stays the same for one account by
    /// construction, on every read and launch, even if archiving one token twice gave different
    /// bytes; only a different token gives a different value.
    ///
    /// No token means signed out; that leaves the remembered value as it is. A token that cannot
    /// be archived is unverifiable rather than signed out or a known account: it cannot be told
    /// apart from another account's, so sync waits until a token can be archived again.
    var account: CloudAccount {
        guard let token = FileManager.default.ubiquityIdentityToken else { return .signedOut }
        if let remembered = defaults.data(forKey: Self.accountArchiveKey),
           let previous = Self.unarchived(remembered, as: type(of: token)), token.isEqual(previous) {
            return .signedIn(remembered)
        }
        guard let data = Self.archived(token) else { return .unverifiable }
        defaults.set(data, forKey: Self.accountArchiveKey)
        return .signedIn(data)
    }

    /// Secure archiving first, then non-secure; nil when neither works.
    private static func archived(_ token: any NSCoding & NSCopying & NSObjectProtocol) -> Data? {
        if let data = try? NSKeyedArchiver.archivedData(withRootObject: token, requiringSecureCoding: true) {
            return data
        }
        return try? NSKeyedArchiver.archivedData(withRootObject: token, requiringSecureCoding: false)
    }

    /// The remembered token, allowing only the class of the token signed in now; the class is
    /// private to iOS, so it is taken from the token itself. Non-secure when secure unarchiving
    /// fails, as the token may have been archived that way or its class may have changed.
    private static func unarchived(_ data: Data, as tokenClass: AnyClass) -> Any? {
        if let object = try? NSKeyedUnarchiver.unarchivedObject(ofClasses: [tokenClass], from: data) {
            return object
        }
        guard let unarchiver = try? NSKeyedUnarchiver(forReadingFrom: data) else { return nil }
        unarchiver.requiresSecureCoding = false
        defer { unarchiver.finishDecoding() }
        return unarchiver.decodeObject(forKey: NSKeyedArchiveRootObjectKey)
    }

    func start() {
        guard observer == nil else { return }
        observer = NotificationCenter.default.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: store, queue: .main
        ) { [weak self] notification in
            // Pull out the plain integer here; the notification itself is not Sendable.
            let reason = notification.userInfo?[NSUbiquitousKeyValueStoreChangeReasonKey] as? Int
            MainActor.assumeIsolated { self?.handleChange(reason: reason) }
        }
        store.synchronize()
    }

    private func handleChange(reason: Int?) {
        switch reason {
        case NSUbiquitousKeyValueStoreServerChange, NSUbiquitousKeyValueStoreInitialSyncChange:
            onChange?(.changed)
        case NSUbiquitousKeyValueStoreQuotaViolationChange:
            onChange?(.quotaExceeded)
        case NSUbiquitousKeyValueStoreAccountChange:
            onChange?(.accountChanged)
        default:
            break
        }
    }
}
