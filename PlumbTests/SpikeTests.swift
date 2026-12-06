#if DEBUG || SPIKE
import CoreGraphics
import Foundation
import Testing
@testable import Plumb

@MainActor
struct SpikeTests {
    @Test(arguments: [
        ("Living Room", "living-room"),
        ("  Kid's  bedroom #2 ", "kid-s-bedroom-2"),
        ("Café", "cafe"),
        ("!!!", "room"),
    ])
    func slug(name: String, expected: String) {
        #expect(SpikeScan.slug(name) == expected)
    }

    @Test func fileNamesCarryTheScanID() {
        let scan = Self.scan(room: "Living Room", attempt: 2)
        #expect(scan.scanID == "living-room-2")
        #expect(SpikeScan.File.allCases.map(scan.fileName) == [
            "living-room-2.capturedRoomData.json",
            "living-room-2.capturedRoom.json",
            "living-room-2.meta.json",
        ])
    }

    @Test func metadataRoundTrips() throws {
        let scan = Self.scan(room: "Kitchen", attempt: 3)
        let data = try SpikeScan.encoder().encode(scan)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        #expect(try decoder.decode(SpikeScan.self, from: data) == scan)
    }

    @Test func directoryIsPerScan() {
        let documents = URL(filePath: "/tmp/docs", directoryHint: .isDirectory)
        #expect(SpikeScan.directory(for: "kitchen-1", documents: documents).path(percentEncoded: false)
            == "/tmp/docs/SpikeScans/kitchen-1/")
    }

    @Test func allSavedFilesListsEveryScansFiles() throws {
        let documents = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: documents) }
        for (scanID, files) in [("kitchen-1", SpikeScan.File.allCases), ("hall-1", [.rawData, .metadata])] {
            let directory = SpikeScan.directory(for: scanID, documents: documents)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            for file in files {
                try Data("{}".utf8).write(to: directory.appending(path: "\(scanID).\(file.rawValue)"))
            }
        }
        #expect(SpikeExport.savedScanIDs(documents: documents) == ["hall-1", "kitchen-1"])
        #expect(SpikeExport.allSavedFiles(documents: documents).map(\.lastPathComponent) == [
            "hall-1.capturedRoomData.json", "hall-1.meta.json",
            "kitchen-1.capturedRoomData.json", "kitchen-1.capturedRoom.json", "kitchen-1.meta.json",
        ])
    }

    @Test func planLabelsCountPerKindInArrayOrder() {
        let plan = SpikePlan(footprints: [
            Self.footprint(.wall), Self.footprint(.wall), Self.footprint(.door),
            Self.footprint(.window), Self.footprint(.wall), Self.footprint(.opening),
        ])
        #expect(plan.segments.map(\.label) == ["W1", "W2", "D1", "Win1", "W3", "O1"])
    }

    @Test func planSegmentSpansWidthAlongAxis() {
        let plan = SpikePlan(footprints: [
            .init(kind: .wall, center: CGPoint(x: 1, y: 2), axis: CGPoint(x: 0, y: 2), width: 4),
        ])
        #expect(plan.segments[0].start == CGPoint(x: 1, y: 0))
        #expect(plan.segments[0].end == CGPoint(x: 1, y: 4))
    }

    @Test func planFitsIntoSizeKeepingAspect() {
        let plan = SpikePlan(footprints: [
            .init(kind: .wall, center: CGPoint(x: 0, y: 0), axis: CGPoint(x: 1, y: 0), width: 4),
        ])
        let map = plan.fit(in: CGSize(width: 100, height: 100), inset: 10)
        #expect(map(CGPoint(x: -2, y: 0)).x == 10)
        #expect(map(CGPoint(x: 2, y: 0)).x == 90)
    }

    /// Simulators have no LiDAR: the screen must build without starting RoomPlan.
    @Test func screenBuildsWithoutLiDAR() {
        _ = SpikeScreen(isCaptureSupported: false).body
        _ = ContentView().body
    }

    private static func scan(room: String, attempt: Int) -> SpikeScan {
        SpikeScan(
            room: room,
            attempt: attempt,
            startedAt: Date(timeIntervalSince1970: 1_800_000_000),
            durationSeconds: 92.5,
            osVersion: "Version 26.1 (Build 23B85)",
            deviceModel: "iPhone17,1",
            maxThermalState: 1,
            labels: ["W1": UUID(uuidString: "00000000-0000-0000-0000-000000000001")!.uuidString],
            processingError: nil
        )
    }

    private static func footprint(_ kind: SpikePlan.Kind) -> SpikePlan.Footprint {
        .init(kind: kind, center: .zero, axis: CGPoint(x: 1, y: 0), width: 1)
    }
}
#endif
