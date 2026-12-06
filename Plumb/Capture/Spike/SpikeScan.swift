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

    /// Folder and file prefix, e.g. "living-room-2".
    var scanID: String { "\(Self.slug(room))-\(attempt)" }

    /// Lowercase ASCII letters and digits joined by single dashes; "room" when nothing is left.
    static func slug(_ name: String) -> String {
        let folded = name.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).lowercased()
        let words = folded.split { !($0.isASCII && ($0.isLetter || $0.isNumber)) }
        return words.isEmpty ? "room" : words.joined(separator: "-")
    }

    enum File: String, CaseIterable {
        case rawData = "capturedRoomData.json"
        case room = "capturedRoom.json"
        case metadata = "meta.json"
    }

    /// Exported file name. The scan ID prefix keeps AirDropped files from different scans apart.
    func fileName(_ file: File) -> String { "\(scanID).\(file.rawValue)" }

    /// `Documents/SpikeScans/<scanID>/`; "Share All Scans" shares every file in it.
    static func directory(for scanID: String, documents: URL = .documentsDirectory) -> URL {
        documents.appending(path: "SpikeScans", directoryHint: .isDirectory)
            .appending(path: scanID, directoryHint: .isDirectory)
    }

    static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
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
