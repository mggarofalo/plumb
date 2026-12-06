#if DEBUG || SPIKE
import Foundation

/// Identity, naming and metadata for one accuracy-spike scan (task 1.1).
/// Debug and Spike builds only; removed in task 2.4.
nonisolated struct SpikeScan: Codable, Equatable {
    var room: String
    var attempt: Int
    var startedAt: Date
    var durationSeconds: Double
    var osVersion: String
    var deviceModel: String
    /// Highest `ProcessInfo.ThermalState` raw value seen during capture (0 nominal ... 3 critical).
    var maxThermalState: Int
    /// Plan label ("W1", "D1", "Win1", "O1") → RoomPlan surface identifier.
    var labels: [String: String]
    var processingError: String?
    /// Seconds spent creating `RoomCaptureView` and starting its session on the main thread.
    /// Recorded to find what blocks the first Scan tap; nil in scans exported before they were added.
    var viewSetupSeconds: Double?
    var sessionStartSeconds: Double?

    /// Folder and file prefix, e.g. "living-room-2".
    var scanID: String { Self.scanID(room: room, attempt: attempt) }

    static func scanID(room: String, attempt: Int) -> String { "\(slug(room))-\(attempt)" }

    /// Lowercase ASCII letters and digits joined by single dashes; "room" when nothing is left.
    static func slug(_ name: String) -> String {
        let words = slugWords(name)
        return words.isEmpty ? "room" : words.joined(separator: "-")
    }

    private static func slugWords(_ name: String) -> [Substring] {
        let folded = name.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).lowercased()
        return folded.split { !($0.isASCII && ($0.isLetter || $0.isNumber)) }
    }

    /// The room name to save under: `input` trimmed, or nil when it has no letter or digit
    /// to build a scan ID from. A scan can start without a name; saving needs one.
    static func roomName(from input: String) -> String? {
        let name = input.trimmingCharacters(in: .whitespacesAndNewlines)
        return slugWords(name).isEmpty ? nil : name
    }

    enum File: String, CaseIterable {
        case rawData = "capturedRoomData.json"
        /// The raw data when only `PropertyListEncoder` could encode it; see `SpikeRawData`.
        case rawDataPlist = "capturedRoomData.plist"
        case room = "capturedRoom.json"
        case metadata = "meta.json"
        /// Lists every raw-data encoding attempt and each file that failed to encode or write, in full.
        case exportLog = "export-log.txt"
    }

    /// Exported file name. The scan ID prefix keeps AirDropped files from different scans apart.
    func fileName(_ file: File) -> String { "\(scanID).\(file.rawValue)" }

    /// `Documents/SpikeScans/<scanID>/`; "Share All Scans" shares every file in it.
    static func directory(for scanID: String, documents: URL = .documentsDirectory) -> URL {
        documents.appending(path: "SpikeScans", directoryHint: .isDirectory)
            .appending(path: scanID, directoryHint: .isDirectory)
    }

    /// JSON can't hold NaN or infinity, and RoomPlan's results can contain them, so they are
    /// written as these strings instead of failing the whole file. Decode with `decoder()`.
    static let nonFiniteStrings = (positiveInfinity: "Infinity", negativeInfinity: "-Infinity", nan: "NaN")

    static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let s = nonFiniteStrings
        encoder.nonConformingFloatEncodingStrategy = .convertToString(
            positiveInfinity: s.positiveInfinity, negativeInfinity: s.negativeInfinity, nan: s.nan
        )
        return encoder
    }

    static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let s = nonFiniteStrings
        decoder.nonConformingFloatDecodingStrategy = .convertFromString(
            positiveInfinity: s.positiveInfinity, negativeInfinity: s.negativeInfinity, nan: s.nan
        )
        return decoder
    }

    /// "Version 26.1 (Build 23B85)", which carries the iOS build the CSV needs.
    static var currentOSVersion: String { ProcessInfo.processInfo.operatingSystemVersionString }

    /// Hardware identifier such as "iPhone17,1".
    static var currentDeviceModel: String {
        var info = utsname()
        uname(&info)
        return withUnsafeBytes(of: info.machine) { bytes in
            String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
        }
    }
}
#endif
