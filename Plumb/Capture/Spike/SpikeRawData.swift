#if DEBUG || SPIKE
import Foundation

/// A capture's raw data encoded for saving, or the record of why it couldn't be.
///
/// On iOS 27.3 `CapturedRoomData` threw `EncodingError.invalidValue … "Invalid data"` when it
/// was encoded at save time, long after RoomPlan handed it over. The cause isn't known, so
/// encoding is tried at two moments (inside RoomPlan's delegate callback, before the room is
/// built, and again when saving) and in a few formats, and every attempt is logged to
/// `export-log.txt`. The first encoding that works is kept. Debug and Spike builds only; removed in task 2.4.
nonisolated struct SpikeRawData: Sendable {
    /// One way of encoding the raw data, tried in `Strategy.allCases` order.
    enum Strategy: CaseIterable, Sendable {
        /// `JSONEncoder()` with no options.
        case plainJSON
        /// `SpikeScan.encoder()`: pretty-printed, sorted keys, NaN as strings. The encoder that failed on device.
        case spikeJSON
        /// `PropertyListEncoder` in binary format.
        case binaryPlist

        var name: String {
            switch self {
            case .plainJSON: "JSONEncoder()"
            case .spikeJSON: "SpikeScan.encoder()"
            case .binaryPlist: "PropertyListEncoder(.binary)"
            }
        }

        var file: SpikeScan.File {
            self == .binaryPlist ? .rawDataPlist : .rawData
        }

        func encode(_ value: some Encodable) throws -> Data {
            switch self {
            case .plainJSON:
                return try JSONEncoder().encode(value)
            case .spikeJSON:
                return try SpikeScan.encoder().encode(value)
            case .binaryPlist:
                let encoder = PropertyListEncoder()
                encoder.outputFormat = .binary
                return try encoder.encode(value)
            }
        }
    }

    /// When an attempt ran.
    enum Stage: String, Sendable {
        /// Inside `captureView(shouldPresent:error:)`, before RoomPlan builds the room.
        case callback
        /// When the user saves the scan, on a background thread.
        case save
    }

    /// The encoded bytes and the strategy that made them, once an attempt has worked.
    private(set) var encoded: (data: Data, strategy: Strategy)?
    /// One line per attempt, for the export log.
    private(set) var log: [String] = []

    /// Why the raw data is missing: the last attempt's error, or nil once it is encoded.
    private(set) var failure: String?

    /// Tries each strategy in order at `stage` until one works. Does nothing once encoded.
    mutating func encode(
        _ value: some Encodable, at stage: Stage, strategies: [Strategy] = Strategy.allCases
    ) {
        for strategy in strategies where encoded == nil {
            if let data = attempt(value, at: stage, with: strategy) {
                encoded = (data, strategy)
                failure = nil
            }
        }
    }

    /// At save time: encodes when the callback couldn't. When it could, runs the strategy that
    /// worked once more, only to log whether encoding this late still works (is timing the cause?).
    mutating func encodeForSaving(_ value: some Encodable) {
        if let strategy = encoded?.strategy {
            _ = attempt(value, at: .save, with: strategy)
        } else {
            encode(value, at: .save)
        }
    }

    /// Runs one strategy and logs the outcome; returns the bytes when it worked.
    private mutating func attempt(_ value: some Encodable, at stage: Stage, with strategy: Strategy) -> Data? {
        let clock = ContinuousClock()
        let start = clock.now
        let label = "raw data attempt \(log.count + 1) (\(stage.rawValue), \(strategy.name))"
        do {
            let data = try strategy.encode(value)
            let seconds = start.duration(to: clock.now) / .seconds(1)
            log.append("\(label): ok, \(data.count) bytes in \(seconds.formatted(.number.precision(.fractionLength(2)))) s")
            return data
        } catch {
            let detail = SpikeExport.describe(error)
            log.append("\(label): failed: \(detail)")
            if encoded == nil {
                failure = detail
            }
            return nil
        }
    }
}
#endif
