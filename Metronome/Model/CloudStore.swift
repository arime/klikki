import Foundation

/// Something that happened in iCloud that the app has to react to.
enum CloudChange: Sendable {
    /// Another device wrote something.
    case changed
    /// iCloud refused a write because the storage is full.
    case quotaExceeded
    /// The signed-in iCloud account is no longer the one the data came from.
    case accountChanged
}

/// Who is signed in to iCloud, as far as the app can tell.
enum CloudAccount: Equatable, Sendable {
    /// Not signed in, or iCloud is unavailable to the app.
    case signedOut
    /// Signed in, but the identity cannot be read in a form that tells one account from another.
    case unverifiable
    /// Signed in; the identity is the same on every read for one account and differs between accounts.
    case signedIn(Data)
}

/// The small key-value storage in iCloud, behind a protocol so tests can use an in-memory copy.
@MainActor
protocol CloudStore: AnyObject {
    var keys: [String] { get }
    func data(forKey key: String) -> Data?
    func set(_ data: Data, forKey key: String)
    func remove(_ key: String)
    var account: CloudAccount { get }
    var onChange: (@MainActor (CloudChange) -> Void)? { get set }
    /// Starts listening and asks iCloud for the latest data.
    func start()
}
