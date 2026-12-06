#if DEBUG || SPIKE
import Foundation
import RoomPlan

/// Writes a spike scan's files and builds its labelled plan. Debug and Spike builds only; removed in task 2.4.
enum SpikeExport {
    /// Writes the raw data, the processed room (when processing succeeded) and the metadata
    /// into `SpikeScan.directory(for:)`, replacing an earlier export with the same scan ID.
    /// Returns the written files in share order.
    static func write(
        scan: SpikeScan,
        rawData: CapturedRoomData,
        room: CapturedRoom?,
        documents: URL = .documentsDirectory
    ) throws -> [URL] {
        let directory = SpikeScan.directory(for: scan.scanID, documents: documents)
        let manager = FileManager.default
        if manager.fileExists(atPath: directory.path(percentEncoded: false)) {
            try manager.removeItem(at: directory)
        }
        try manager.createDirectory(at: directory, withIntermediateDirectories: true)

        let encoder = SpikeScan.encoder()
        var urls: [URL] = []
        func write(_ data: Data, _ file: SpikeScan.File) throws {
            let url = directory.appending(path: scan.fileName(file))
            try data.write(to: url, options: .atomic)
            urls.append(url)
        }
        try write(encoder.encode(rawData), .rawData)
        if let room {
            try write(encoder.encode(room), .room)
        }
        try write(encoder.encode(scan), .metadata)
        return urls
    }

    /// A saved scan read back from disk.
    struct Saved {
        var scan: SpikeScan
        var files: [URL]
        var plan: SpikePlan?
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

    /// Reads a saved scan's metadata and, when present, its processed room for the plan.
    static func load(scanID: String, documents: URL = .documentsDirectory) throws -> Saved {
        let directory = SpikeScan.directory(for: scanID, documents: documents)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let metadataURL = directory.appending(path: "\(scanID).\(SpikeScan.File.metadata.rawValue)")
        let scan = try decoder.decode(SpikeScan.self, from: Data(contentsOf: metadataURL))
        let files = SpikeScan.File.allCases
            .map { directory.appending(path: scan.fileName($0)) }
            .filter { FileManager.default.fileExists(atPath: $0.path(percentEncoded: false)) }
        let roomURL = directory.appending(path: scan.fileName(.room))
        let room = try? decoder.decode(CapturedRoom.self, from: Data(contentsOf: roomURL))
        return Saved(scan: scan, files: files, plan: room.map { SpikePlan(footprints: footprints(of: $0)) })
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
