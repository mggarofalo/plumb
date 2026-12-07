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
            "living-room-2.capturedRoomData.plist",
            "living-room-2.capturedRoom.json",
            "living-room-2.meta.json",
            "living-room-2.export-log.txt",
        ])
    }

    @Test func metadataRoundTrips() throws {
        var scan = Self.scan(room: "Kitchen", attempt: 3)
        scan.viewSetupSeconds = 2.25
        scan.sessionStartSeconds = 0.5
        let data = try SpikeScan.encoder().encode(scan)
        #expect(try SpikeScan.decoder().decode(SpikeScan.self, from: data) == scan)
    }

    /// meta.json files exported before the startup timings were added still load.
    @Test func metadataWithoutStartupTimingsDecodes() throws {
        let json = """
        {"attempt":1,"deviceModel":"iPhone17,1","durationSeconds":90,"labels":{},"maxThermalState":0,
         "osVersion":"Version 26.1 (Build 23B85)","room":"Hall","startedAt":"2026-12-01T10:00:00Z"}
        """
        let scan = try SpikeScan.decoder().decode(SpikeScan.self, from: Data(json.utf8))
        #expect(scan.viewSetupSeconds == nil && scan.sessionStartSeconds == nil)
    }

    // MARK: Room name

    @Test(arguments: [
        ("", nil),
        ("   ", nil),
        ("!!!", nil),
        (" Kitchen \n", "Kitchen"),
        ("Café", "Café"),
        ("Room", "Room"),
    ] as [(String, String?)])
    func roomNameNeedsALetterOrDigit(input: String, expected: String?) {
        #expect(SpikeScan.roomName(from: input) == expected)
    }

    // MARK: Encoding non-finite numbers

    /// The on-device save failure's message is what JSONEncoder reports for a NaN by default.
    @Test func defaultEncoderRejectsNaNWithTheDeviceMessage() {
        #expect {
            try JSONEncoder().encode(Sample(transform: Self.nanTransform, value: 1))
        } throws: { error in
            let error = error as NSError
            return error.domain == NSCocoaErrorDomain && error.code == NSCoderInvalidValueError
                && error.localizedDescription == "The data couldn\u{2019}t be written because it isn\u{2019}t in the correct format."
        }
    }

    @Test func nonFiniteNumbersRoundTripAsNamedStrings() throws {
        let sample = Sample(transform: Self.nanTransform, value: -.infinity)
        let data = try SpikeScan.encoder().encode(sample)
        let json = try #require(String(data: data, encoding: .utf8))
        #expect(json.contains("\"NaN\""))
        #expect(json.contains("\"-Infinity\""))
        let decoded = try SpikeScan.decoder().decode(Sample.self, from: data)
        #expect(decoded.transform[3].x.isNaN)
        #expect(decoded.transform[3].y == 2)
        #expect(decoded.value == -.infinity)
    }

    @Test func describeNamesTheFailingValueAndPath() {
        let error = EncodingError.invalidValue(Float.nan, .init(
            codingPath: [Key("walls"), Key(index: 2), Key("transform")],
            debugDescription: "Unable to encode Float.nan directly in JSON."
        ))
        let text = SpikeExport.describe(error)
        #expect(text.contains("Float"))
        #expect(text.contains(".walls[2].transform"))
        #expect(text.contains("Float.nan"))
    }

    // MARK: Writing a scan

    @Test func writeSavesNaNBearingFiles() throws {
        let documents = Self.temporaryDocuments()
        defer { try? FileManager.default.removeItem(at: documents) }
        let scan = Self.scan(room: "Kitchen", attempt: 1)
        let sample = Sample(transform: Self.nanTransform, value: .nan)
        let failures = try SpikeExport.write(
            scan: scan, rawData: Self.encoded(sample), room: sample, documents: documents
        )
        #expect(failures.isEmpty)
        let saved = try SpikeExport.load(scanID: scan.scanID, documents: documents)
        #expect(saved.files.map(\.lastPathComponent) == [
            "kitchen-1.capturedRoomData.json", "kitchen-1.capturedRoom.json", "kitchen-1.meta.json",
            "kitchen-1.export-log.txt",
        ])
        #expect(!saved.isRawDataMissing)
    }

    /// A processed room that can't be encoded must not lose the raw data or metadata,
    /// and its error is kept in the export log in full.
    @Test func writeKeepsRawDataWhenTheRoomFails() throws {
        let documents = Self.temporaryDocuments()
        defer { try? FileManager.default.removeItem(at: documents) }
        let scan = Self.scan(room: "Kitchen", attempt: 1)
        let failures = try SpikeExport.write(
            scan: scan, rawData: Self.encoded(Sample(transform: Self.nanTransform, value: 1)), room: Unencodable(),
            documents: documents
        )
        #expect(failures.map(\.file) == [.room])
        #expect(failures[0].detail.contains("EncodingError.invalidValue"))
        #expect(failures[0].detail.contains(".broken"))

        let saved = try SpikeExport.load(scanID: scan.scanID, documents: documents)
        #expect(saved.files.map(\.lastPathComponent) == [
            "kitchen-1.capturedRoomData.json", "kitchen-1.meta.json", "kitchen-1.export-log.txt",
        ])
        #expect(!saved.isRawDataMissing)
        #expect(saved.log.filter { $0.hasPrefix("kitchen-1.") }.count == 1)
        #expect(saved.log.contains { $0.hasPrefix("kitchen-1.capturedRoom.json: EncodingError.invalidValue") })
        #expect(SpikeExport.allSavedFiles(documents: documents).map(\.lastPathComponent).contains("kitchen-1.export-log.txt"))
    }

    /// Raw data no strategy can encode (as on iOS 27.3) still saves the room and metadata,
    /// marks the scan as missing its raw data and logs every attempt and the reason.
    @Test func rawDataThatCantBeEncodedDoesntFailTheSave() throws {
        let documents = Self.temporaryDocuments()
        defer { try? FileManager.default.removeItem(at: documents) }
        let scan = Self.scan(room: "Kitchen", attempt: 1)
        var rawData = SpikeRawData()
        rawData.encode(Unencodable(), at: .callback)
        rawData.encodeForSaving(Unencodable())
        let room = Sample(transform: Self.nanTransform, value: 1)
        let failures = try SpikeExport.write(scan: scan, rawData: rawData, room: room, documents: documents)
        #expect(failures.map(\.file) == [.rawData])
        #expect(failures[0].detail.contains("Test value that can't be encoded."))

        let saved = try SpikeExport.load(scanID: scan.scanID, documents: documents)
        #expect(saved.isRawDataMissing)
        #expect(saved.files.map(\.lastPathComponent) == [
            "kitchen-1.capturedRoom.json", "kitchen-1.meta.json", "kitchen-1.export-log.txt",
        ])
        let attempts = saved.log.filter { $0.hasPrefix("raw data attempt") }
        #expect(attempts.count == 2 * SpikeRawData.Strategy.allCases.count)
        #expect(attempts.allSatisfy { $0.contains(": failed: EncodingError.invalidValue") })
        #expect(attempts[0].hasPrefix("raw data attempt 1 (callback, JSONEncoder())"))
        #expect(attempts.last?.hasPrefix("raw data attempt 6 (save, PropertyListEncoder(.binary))") == true)
        #expect(saved.log.contains { $0.hasPrefix("kitchen-1.capturedRoomData.json: EncodingError.invalidValue") })
    }

    // MARK: Raw data strategies

    /// A NaN fails plain JSON; the next strategy, the spike encoder, works and is kept.
    @Test func rawDataKeepsTheFirstStrategyThatWorks() throws {
        var rawData = SpikeRawData()
        rawData.encode(Sample(transform: Self.nanTransform, value: .nan), at: .callback)
        let encoded = try #require(rawData.encoded)
        #expect(encoded.strategy == .spikeJSON)
        #expect(encoded.strategy.file == .rawData)
        #expect(rawData.failure == nil)
        #expect(rawData.log.count == 2)
        #expect(rawData.log[0].contains("(callback, JSONEncoder()): failed:"))
        #expect(rawData.log[1].contains("(callback, SpikeScan.encoder()): ok,"))
    }

    /// When the callback encoded it, saving only re-runs that strategy to log whether late encoding works.
    @Test func savingAfterTheCallbackOnlyChecksTheWorkingStrategy() throws {
        var rawData = SpikeRawData()
        let sample = Sample(transform: [], value: 1)
        rawData.encode(sample, at: .callback)
        let data = try #require(rawData.encoded?.data)
        rawData.encodeForSaving(sample)
        #expect(rawData.encoded?.data == data)
        #expect(rawData.log.map { $0.components(separatedBy: ": ")[0] } == [
            "raw data attempt 1 (callback, JSONEncoder())", "raw data attempt 2 (save, JSONEncoder())",
        ])
    }

    @Test func plistRawDataIsSavedAndListed() throws {
        let documents = Self.temporaryDocuments()
        defer { try? FileManager.default.removeItem(at: documents) }
        let scan = Self.scan(room: "Kitchen", attempt: 1)
        var rawData = SpikeRawData()
        rawData.encode(Sample(transform: [], value: 1), at: .save, strategies: [.binaryPlist])
        _ = try SpikeExport.write(scan: scan, rawData: rawData, room: Optional<Sample>.none, documents: documents)
        let saved = try SpikeExport.load(scanID: scan.scanID, documents: documents)
        #expect(!saved.isRawDataMissing)
        #expect(saved.files.map(\.lastPathComponent).first == "kitchen-1.capturedRoomData.plist")
        let data = try Data(contentsOf: saved.files[0])
        #expect(try PropertyListDecoder().decode(Sample.self, from: data).value == 1)
    }

    @Test func directoryIsPerScan() {
        let documents = URL(filePath: "/tmp/docs", directoryHint: .isDirectory)
        #expect(SpikeScan.directory(for: "kitchen-1", documents: documents).path(percentEncoded: false)
            == "/tmp/docs/SpikeScans/kitchen-1/")
    }

    @Test func allSavedFilesListsEveryScansFiles() throws {
        let documents = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: documents) }
        for (scanID, files) in [("kitchen-1", [.rawData, .room, .metadata]), ("hall-1", [.rawData, .metadata])] as [(String, [SpikeScan.File])] {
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

    private struct Sample: Codable {
        /// Matrix columns, as a surface transform's floats reach the encoder.
        var transform: [SIMD4<Float>]
        var value: Double
    }

    /// Always fails to encode, with the same error JSONEncoder throws for a value it can't write.
    private struct Unencodable: Encodable {
        func encode(to encoder: any Encoder) throws {
            throw EncodingError.invalidValue(Float.nan, .init(
                codingPath: encoder.codingPath + [Key("broken")], debugDescription: "Test value that can't be encoded."
            ))
        }
    }

    private struct Key: CodingKey {
        var stringValue: String
        var intValue: Int?
        init(_ string: String) { stringValue = string }
        init(index: Int) { stringValue = "\(index)"; intValue = index }
        init?(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { self.init(index: intValue) }
    }

    private static let nanTransform: [SIMD4<Float>] = [
        [1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, 0], [.nan, 2, 3, 1],
    ]

    private static func encoded(_ value: some Encodable) -> SpikeRawData {
        var rawData = SpikeRawData()
        rawData.encode(value, at: .save, strategies: [.spikeJSON])
        return rawData
    }

    private static func temporaryDocuments() -> URL {
        FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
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
