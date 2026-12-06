#if DEBUG || SPIKE
import Foundation
import RoomPlan

/// Writes a spike scan's files and builds its labelled plan. Debug and Spike builds only; removed in task 2.4.
nonisolated enum SpikeExport {
    /// One file that could not be encoded or written.
    struct Failure: Equatable, Sendable {
        var file: SpikeScan.File
        var detail: String
    }

    /// Thrown when a scan could not be saved well enough to read back; `message` names every failure.
    struct SaveError: LocalizedError {
        var message: String
        var errorDescription: String? { message }
    }

    /// Saves `capture` as `room`'s attempt `attempt` and reads it back. Runs off the main
    /// thread: encoding a whole room's raw data takes long enough to hang the UI.
    @concurrent
    static func save(
        _ capture: SpikeCapture,
        room: String,
        attempt: Int,
        documents: URL = .documentsDirectory
    ) async throws -> Saved {
        let scan = capture.scan(room: room, attempt: attempt, labels: capture.room.map(labels(of:)) ?? [:])
        let failures = try write(scan: scan, rawData: capture.rawData, room: capture.room, documents: documents)
        do {
            return try load(scanID: scan.scanID, documents: documents)
        } catch {
            let lines = failures.map { "\(scan.fileName($0.file)): \($0.detail)" }
                + ["Reading \(scan.fileName(.metadata)) back: \(describe(error))"]
            throw SaveError(message: "Saving \(scan.scanID) failed.\n" + lines.joined(separator: "\n"))
        }
    }

    /// Writes the raw data, the processed room (when there is one) and the metadata into
    /// `SpikeScan.directory(for:)`, replacing an earlier export with the same scan ID.
    /// Each file is encoded and written on its own, raw data first, so one file failing never
    /// loses the others. Failures are returned and also written to the scan's export log.
    /// Throws only when the scan's folder can't be made.
    static func write(
        scan: SpikeScan,
        rawData: some Encodable,
        room: (some Encodable)?,
        documents: URL = .documentsDirectory
    ) throws -> [Failure] {
        let directory = SpikeScan.directory(for: scan.scanID, documents: documents)
        let manager = FileManager.default
        if manager.fileExists(atPath: directory.path(percentEncoded: false)) {
            try manager.removeItem(at: directory)
        }
        try manager.createDirectory(at: directory, withIntermediateDirectories: true)

        let encoder = SpikeScan.encoder()
        var failures: [Failure] = []
        func write(_ value: some Encodable, _ file: SpikeScan.File) {
            do {
                try encoder.encode(value).write(to: directory.appending(path: scan.fileName(file)), options: .atomic)
            } catch {
                failures.append(Failure(file: file, detail: describe(error)))
            }
        }
        write(rawData, .rawData)
        if let room {
            write(room, .room)
        }
        write(scan, .metadata)
        if !failures.isEmpty {
            let log = (["Export of \(scan.scanID) at \(Date.now.ISO8601Format())"]
                + failures.map { "\(scan.fileName($0.file)): \($0.detail)" }).joined(separator: "\n") + "\n"
            try? Data(log.utf8).write(to: directory.appending(path: scan.fileName(.exportLog)), options: .atomic)
        }
        return failures
    }

    /// An error in full: for an encoding error, the failing value's type and its coding path,
    /// which `localizedDescription` ("isn't in the correct format") leaves out.
    static func describe(_ error: any Error) -> String {
        func path(_ codingPath: [any CodingKey]) -> String {
            let path = codingPath.map { $0.intValue.map { "[\($0)]" } ?? ".\($0.stringValue)" }.joined()
            return path.isEmpty ? "the top level" : path
        }
        switch error {
        case EncodingError.invalidValue(let value, let context):
            return "EncodingError.invalidValue: \(type(of: value)) \(value) at \(path(context.codingPath)): \(context.debugDescription)"
        case let error as DecodingError:
            return "DecodingError: \(error)"
        default:
            let error = error as NSError
            return "\(error.domain) \(error.code): \(error.localizedDescription) \(error.userInfo)"
        }
    }

    /// A saved scan read back from disk.
    struct Saved: Sendable {
        var scan: SpikeScan
        var files: [URL]
        var plan: SpikePlan?
        /// Lines of the export log, plus any problem reading the processed room back.
        var problems: [String]
    }

    /// Scan IDs saved under `Documents/SpikeScans/`, sorted by name.
    static func savedScanIDs(documents: URL = .documentsDirectory) -> [String] {
        let root = documents.appending(path: "SpikeScans", directoryHint: .isDirectory)
        let names = (try? FileManager.default.contentsOfDirectory(atPath: root.path(percentEncoded: false))) ?? []
        return names.filter { !$0.hasPrefix(".") }.sorted()
    }

    /// Every saved scan's files, for sharing them all at once.
    static func allSavedFiles(documents: URL = .documentsDirectory) -> [URL] {
        savedScanIDs(documents: documents).flatMap { scanID in
            SpikeScan.File.allCases
                .map { SpikeScan.directory(for: scanID, documents: documents).appending(path: "\(scanID).\($0.rawValue)") }
                .filter { FileManager.default.fileExists(atPath: $0.path(percentEncoded: false)) }
        }
    }

    /// Reads a saved scan's metadata, its export log and, when present, its processed room for the plan.
    static func load(scanID: String, documents: URL = .documentsDirectory) throws -> Saved {
        let directory = SpikeScan.directory(for: scanID, documents: documents)
        let decoder = SpikeScan.decoder()
        let metadataURL = directory.appending(path: "\(scanID).\(SpikeScan.File.metadata.rawValue)")
        let scan = try decoder.decode(SpikeScan.self, from: Data(contentsOf: metadataURL))
        let exists = { (url: URL) in FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) }
        let files = SpikeScan.File.allCases.map { directory.appending(path: scan.fileName($0)) }.filter(exists)

        var problems: [String] = []
        let logURL = directory.appending(path: scan.fileName(.exportLog))
        if let log = try? String(contentsOf: logURL, encoding: .utf8) {
            problems += log.split(separator: "\n").dropFirst().map(String.init)
        }
        var plan: SpikePlan?
        let roomURL = directory.appending(path: scan.fileName(.room))
        if exists(roomURL) {
            do {
                let room = try decoder.decode(CapturedRoom.self, from: Data(contentsOf: roomURL))
                plan = SpikePlan(footprints: footprints(of: room))
            } catch {
                problems.append("Reading \(scan.fileName(.room)) back: \(describe(error))")
            }
        }
        return Saved(scan: scan, files: files, plan: plan, problems: problems)
    }

    /// Plan footprints in the order of `capturedRoom.json`'s walls, doors, windows and openings arrays.
    static func footprints(of room: CapturedRoom) -> [SpikePlan.Footprint] {
        let groups: [(SpikePlan.Kind, [CapturedRoom.Surface])] = [
            (.wall, room.walls), (.door, room.doors), (.window, room.windows), (.opening, room.openings),
        ]
        return groups.flatMap { kind, surfaces in
            surfaces.map { surface in
                let t = surface.transform
                return SpikePlan.Footprint(
                    kind: kind,
                    center: CGPoint(x: CGFloat(t.columns.3.x), y: CGFloat(t.columns.3.z)),
                    axis: CGPoint(x: CGFloat(t.columns.0.x), y: CGFloat(t.columns.0.z)),
                    width: CGFloat(surface.dimensions.x)
                )
            }
        }
    }

    /// Plan label → surface identifier, matching `SpikePlan`'s labelling.
    static func labels(of room: CapturedRoom) -> [String: String] {
        let surfaces = room.walls + room.doors + room.windows + room.openings
        let plan = SpikePlan(footprints: footprints(of: room))
        return Dictionary(uniqueKeysWithValues: zip(plan.segments, surfaces).map {
            ($0.label, $1.identifier.uuidString)
        })
    }
}
#endif
