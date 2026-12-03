import Foundation

/// Bars of click alone before the track starts; the raw value is the number of bars.
enum CountIn: Int, Codable, CaseIterable, Sendable {
    case off = 0, oneBar = 1, twoBars = 2
}

/// An audio file that plays locked to a song's click. Only these settings sync; the file stays on the device.
struct BackingTrack: Codable, Equatable, Sendable {
    /// Names the device's copy of the file.
    var fileID: UUID
    /// The file's name as shown to the user.
    var fileName: String
    /// Hundredths of a second, so 0.01 s steps compare exactly.
    var offset: Int
    var countIn: CountIn
    /// -1 (Click end) ... 0 (centre) ... +1 (Track end).
    var mix: Double

    init(fileID: UUID, fileName: String, offset: Int, countIn: CountIn = .twoBars, mix: Double = 0) {
        self.fileID = fileID
        self.fileName = fileName
        self.offset = max(offset, 0)
        self.countIn = countIn
        self.mix = min(max(mix, -1), 1)
    }

    /// Read through `init`, so stored values are kept in range too.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            fileID: try container.decode(UUID.self, forKey: .fileID),
            fileName: try container.decode(String.self, forKey: .fileName),
            offset: try container.decode(Int.self, forKey: .offset),
            countIn: try container.decode(CountIn.self, forKey: .countIn),
            mix: try container.decode(Double.self, forKey: .mix)
        )
    }

    var offsetSeconds: TimeInterval {
        TimeInterval(offset) / 100
    }

    /// The offset keeps its stored name, so tracks already on devices and in iCloud still read.
    /// The song's tempo, which the stored track part repeats, is `SongRecord`'s to write and read.
    private enum CodingKeys: String, CodingKey {
        case fileID, fileName, offset = "firstBeat", countIn, mix
    }
}

/// A track's offset, count-in and mix: what Sync mode sets, held on the metronome as a working copy
/// of the loaded song's track's, like the tempo.
struct TrackSettings: Codable, Equatable, Sendable {
    /// Hundredths of a second.
    var offset: Int
    var countIn: CountIn
    /// -1 (Click end) ... 0 (centre) ... +1 (Track end).
    var mix: Double

    init(offset: Int, countIn: CountIn = .twoBars, mix: Double = 0) {
        self.offset = max(offset, 0)
        self.countIn = countIn
        self.mix = min(max(mix, -1), 1)
    }

    /// Read through `init`, so stored values are kept in range too.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            offset: try container.decode(Int.self, forKey: .offset),
            countIn: try container.decode(CountIn.self, forKey: .countIn),
            mix: try container.decode(Double.self, forKey: .mix)
        )
    }

    var offsetSeconds: TimeInterval {
        TimeInterval(offset) / 100
    }

    private enum CodingKeys: String, CodingKey {
        case offset, countIn, mix
    }
}

/// The rules for an offset typed in place in Sync mode, in seconds with two decimals, as the Offset
/// stepper shows it; the offset itself is kept in hundredths. The decimal pad has no minus key,
/// and an offset is never negative.
enum OffsetText {
    /// Typed or pasted, either is the decimal separator, whatever the pad shows; a point is shown.
    private static let separators: Set<Character> = [".", ","]

    /// Two decimals, worked out in whole numbers: 48 is `0.48`, 2540 is `25.40`.
    static func shown(_ hundredths: Int) -> String {
        let fraction = hundredths % 100
        return "\(hundredths / 100).\(fraction < 10 ? "0" : "")\(fraction)"
    }

    /// As many whole-second digits as the longest offset in `range` (hundredths) has.
    static func maxIntegerDigits(for range: ClosedRange<Int>) -> Int {
        String(range.upperBound / 100).count
    }

    /// Keeps the digits 0 to 9 and the first separator, shown as a point, with up to
    /// `maxIntegerDigits` digits before it and two after it.
    static func filtered(_ text: String, maxIntegerDigits: Int) -> String {
        var whole = "", decimals = "", hasSeparator = false
        for character in text {
            if character.isASCII, character.isNumber {
                if hasSeparator {
                    if decimals.count < 2 { decimals.append(character) }
                } else if whole.count < maxIntegerDigits {
                    whole.append(character)
                }
            } else if separators.contains(character) {
                hasSeparator = true
            }
        }
        return hasSeparator ? whole + "." + decimals : whole
    }

    /// The field's text after its first edit, by the rule of `TempoText.firstEdit`: what is typed
    /// after the offset shown replaces it; a deletion or a character put elsewhere edits it.
    static func firstEdit(_ text: String, shown: String, maxIntegerDigits: Int) -> String {
        guard text.count > shown.count, text.hasPrefix(shown) else {
            return filtered(text, maxIntegerDigits: maxIntegerDigits)
        }
        return filtered(String(text.dropFirst(shown.count)), maxIntegerDigits: maxIntegerDigits)
    }

    /// The offset in hundredths the typed text sets: `before` when it holds no digit, and
    /// otherwise the number brought into `range`.
    static func committed(_ text: String, before: Int, range: ClosedRange<Int>) -> Int {
        let clean = filtered(text, maxIntegerDigits: maxIntegerDigits(for: range))
        let parts = clean.split(separator: ".", omittingEmptySubsequences: false)
        let whole = parts.first.map(String.init) ?? ""
        let decimals = parts.count > 1 ? String(parts[1]) : ""
        guard !(whole + decimals).isEmpty else { return before }
        let seconds = Int(whole) ?? 0
        let fraction = Int(decimals.padding(toLength: 2, withPad: "0", startingAt: 0)) ?? 0
        let (scaled, tooLong) = seconds.multipliedReportingOverflow(by: 100)
        let (sum, tooLongToo) = scaled.addingReportingOverflow(fraction)
        let hundredths = tooLong || tooLongToo ? range.upperBound : sum
        return min(max(hundredths, range.lowerBound), range.upperBound)
    }
}

extension BackingTrack {
    var settings: TrackSettings {
        get { TrackSettings(offset: offset, countIn: countIn, mix: mix) }
        set {
            offset = newValue.offset
            countIn = newValue.countIn
            mix = newValue.mix
        }
    }
}
