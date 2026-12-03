import Foundation

/// A song's position number in a setlist (8.3): two digits, three from 100.
enum SetlistNumber {
    static func text(_ number: Int) -> String {
        String(format: "%02d", number)
    }
}
