#if DEBUG || SPIKE
import RoomPlan
import SwiftUI

/// Accuracy spike (task 1.1): scan one room with `RoomCaptureView`, then share
/// `capturedRoomData.json`, `capturedRoom.json` and the scan's metadata.
/// Debug and Spike builds only; removed in task 2.4.
struct SpikeScreen: View {
    /// Injected so the unsupported state can be previewed and tested; defaults to RoomPlan's own check.
    var isCaptureSupported = RoomCaptureSession.isSupported

    @State private var room = ""
    @State private var attempt = 1
    @State private var controller: SpikeCaptureController?
    @State private var latest: SpikeExport.Saved?
    @State private var failure: String?
    @State private var savedScanIDs: [String] = []
    @State private var allSavedFiles: [URL] = []

    var body: some View {
        Form {
            if isCaptureSupported {
                setup
                if let failure {
                    Section { Text(failure).foregroundStyle(.red) }
                }
                if let latest {
                    SpikeScanSections(saved: latest)
                    Section {
                        Button("Next Attempt", systemImage: "arrow.forward") {
                            attempt += 1
                            self.latest = nil
                        }
                    }
                }
                if !savedScanIDs.isEmpty {
                    Section {
                        ForEach(savedScanIDs, id: \.self) { scanID in
                            NavigationLink(scanID) { SpikeScanScreen(scanID: scanID) }
                        }
                        ShareLink(items: allSavedFiles) {
                            Label("Share All Scans", systemImage: "square.and.arrow.up.on.square")
                        }
                    } header: {
                        Text("Saved Scans")
                    } footer: {
                        Text("Shares every saved scan's files at once, for AirDrop or Save to Files.")
                    }
                }
            } else {
                ContentUnavailableView(
                    "LiDAR Required",
                    systemImage: "camera.metering.unknown",
                    description: Text("RoomPlan can't scan on this device.")
                )
            }
        }
        .navigationTitle("Accuracy Spike")
        .onAppear(perform: refreshSaved)
        .fullScreenCover(item: $controller) { controller in
            CaptureCover(controller: controller) { finished in
                export(finished)
            } onCancel: {
                self.controller = nil
            }
        }
    }

    private var setup: some View {
        Section {
            TextField("Room", text: $room)
                .textInputAutocapitalization(.words)
            Stepper("Attempt \(attempt)", value: $attempt, in: 1...9)
            Button("Scan \(SpikeScan.slug(room))-\(attempt)", systemImage: "camera.viewfinder") {
                latest = nil
                failure = nil
                controller = SpikeCaptureController()
            }
            .disabled(room.trimmingCharacters(in: .whitespaces).isEmpty)
        } footer: {
            Text("Scanning the same room and attempt again replaces that scan's files.")
        }
    }

    private func export(_ finished: SpikeCaptureController) {
        controller = nil
        guard let rawData = finished.rawData, let startedAt = finished.startedAt else {
            failure = "RoomPlan returned no data. \(finished.processingError ?? "")"
            return
        }
        let processed = finished.room
        let scan = SpikeScan(
            room: room.trimmingCharacters(in: .whitespaces),
            attempt: attempt,
            startedAt: startedAt,
            durationSeconds: finished.durationSeconds,
            osVersion: SpikeScan.currentOSVersion,
            deviceModel: SpikeScan.currentDeviceModel,
            maxThermalState: finished.maxThermalState.rawValue,
            labels: processed.map(SpikeExport.labels(of:)) ?? [:],
            processingError: finished.processingError
        )
        do {
            _ = try SpikeExport.write(scan: scan, rawData: rawData, room: processed)
            latest = try SpikeExport.load(scanID: scan.scanID)
        } catch {
            failure = "Saving \(scan.scanID) failed: \(error.localizedDescription)"
        }
        refreshSaved()
    }

    private func refreshSaved() {
        savedScanIDs = SpikeExport.savedScanIDs()
        allSavedFiles = SpikeExport.allSavedFiles()
    }
}

/// One saved scan, opened from the Saved Scans list.
private struct SpikeScanScreen: View {
    let scanID: String

    var body: some View {
        Form {
            switch Result(catching: { try SpikeExport.load(scanID: scanID) }) {
            case .success(let saved):
                SpikeScanSections(saved: saved)
            case .failure(let error):
                Text(error.localizedDescription).foregroundStyle(.red)
            }
        }
        .navigationTitle(scanID)
    }
}

/// A scan's summary, share button and labelled plan.
private struct SpikeScanSections: View {
    let saved: SpikeExport.Saved

    var body: some View {
        Section(saved.scan.scanID) {
            LabeledContent("Duration", value: Duration.seconds(saved.scan.durationSeconds), format: .time(pattern: .minuteSecond))
            LabeledContent("Max thermal state", value: "\(saved.scan.maxThermalState)")
            if let error = saved.scan.processingError {
                Text(error).foregroundStyle(.red)
            }
            ShareLink(items: saved.files) {
                Label("Share \(saved.files.count) Files", systemImage: "square.and.arrow.up")
            }
        }
        if let plan = saved.plan {
            Section {
                SpikePlanView(plan: plan)
            } header: {
                Text("Plan")
            } footer: {
                Text("W wall, D door, Win window, O opening. Write each label in the CSV next to its tape readings.")
            }
        }
    }
}

/// Full-screen RoomPlan capture with Cancel and Done.
private struct CaptureCover: View {
    let controller: SpikeCaptureController
    let onFinished: (SpikeCaptureController) -> Void
    let onCancel: () -> Void

    var body: some View {
        SpikeCaptureView(controller: controller)
            .ignoresSafeArea()
            .overlay(alignment: .top) {
                HStack {
                    Button("Cancel", role: .cancel) {
                        controller.cancel()
                        onCancel()
                    }
                    Spacer()
                    switch controller.phase {
                    case .ready, .capturing:
                        Button("Done") { controller.finish() }
                            .buttonStyle(.borderedProminent)
                            .disabled(controller.phase != .capturing)
                    case .processing:
                        if controller.rawData != nil {
                            Button("Keep Raw Data Only") { controller.finishWithRawDataOnly() }
                        }
                        ProgressView()
                    case .finished:
                        EmptyView()
                    }
                }
                .buttonStyle(.bordered)
                .padding()
            }
            .onChange(of: controller.phase) { _, phase in
                if phase == .finished {
                    onFinished(controller)
                }
            }
    }
}

/// Lets `fullScreenCover(item:)` present one cover per capture session.
extension SpikeCaptureController: Identifiable {}

#Preview("Unsupported") {
    NavigationStack {
        SpikeScreen(isCaptureSupported: false)
    }
}

#Preview("Supported") {
    NavigationStack {
        SpikeScreen(isCaptureSupported: true)
    }
}
#endif
