#if DEBUG || SPIKE
import RoomPlan
import SwiftUI

/// Accuracy spike (task 1.1): scan one room with `RoomCaptureView`, then share
/// `capturedRoomData.json`, `capturedRoom.json` and the scan's metadata.
/// Debug and Spike builds only; removed in task 2.4.
struct SpikeScreen: View {
    /// Injected so the unsupported state can be previewed and tested; defaults to RoomPlan's own check.
    var isCaptureSupported = RoomCaptureSession.isSupported

    /// What happened to the last capture.
    enum Outcome {
        /// Finished but not saved yet: it needs a room name.
        case unsaved(SpikeCapture)
        case saving
        case saved(SpikeExport.Saved)
        /// Saving failed; the capture is kept so saving can be retried.
        case failed(String, SpikeCapture?)
    }

    @State private var room = ""
    @State private var attempt = 1
    @State private var controller: SpikeCaptureController?
    @State private var outcome: Outcome?
    @State private var savedScanIDs: [String] = []
    @State private var allSavedFiles: [URL] = []
    @FocusState private var isNameFocused: Bool

    private var roomName: String? { SpikeScan.roomName(from: room) }

    private var scanID: String? {
        roomName.map { SpikeScan.scanID(room: $0, attempt: attempt) }
    }

    /// Starting another scan would discard an unsaved one, and saving writes into the scan's folder.
    private var canStartScan: Bool {
        switch outcome {
        case .unsaved, .saving: false
        case .saved, .failed, nil: true
        }
    }

    var body: some View {
        Form {
            if isCaptureSupported {
                setup
                outcomeSections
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
                captured(finished)
            } onCancel: {
                self.controller = nil
            }
        }
    }

    private var setup: some View {
        Section {
            TextField("Room name", text: $room, prompt: Text("Room name, such as Kitchen"))
                .textInputAutocapitalization(.words)
                .focused($isNameFocused)
            Stepper("Attempt \(attempt)", value: $attempt, in: 1...9)
            Button("Start Scan", systemImage: "camera.viewfinder") {
                outcome = nil
                controller = SpikeCaptureController()
            }
            .disabled(!canStartScan)
        } footer: {
            if let scanID {
                Text("Saves as \(scanID). Scanning the same room and attempt again replaces that scan's files.")
            } else {
                Text("You can name the room after scanning. A name is needed to save.")
            }
        }
    }

    @ViewBuilder private var outcomeSections: some View {
        switch outcome {
        case nil:
            EmptyView()
        case .unsaved(let capture):
            Section {
                Button("Save \(scanID ?? "Scan")", systemImage: "square.and.arrow.down") { save(capture) }
                    .disabled(roomName == nil)
                Button("Discard Scan", systemImage: "trash", role: .destructive) { outcome = nil }
            } header: {
                Text("Unsaved Scan")
            } footer: {
                if roomName == nil {
                    Text("Type a room name above to save this scan.").foregroundStyle(.red)
                }
            }
        case .saving:
            Section {
                LabeledContent("Saving \(scanID ?? "scan")") { ProgressView() }
            }
        case .saved(let saved):
            SpikeScanSections(saved: saved)
            Section {
                Button("Next Attempt", systemImage: "arrow.forward") {
                    attempt += 1
                    outcome = nil
                }
            }
        case .failed(let message, let capture):
            Section {
                Text(message).foregroundStyle(.red).textSelection(.enabled)
                if let capture {
                    Button("Try Saving Again", systemImage: "arrow.clockwise") { save(capture) }
                        .disabled(roomName == nil)
                }
            }
        }
    }

    private func captured(_ finished: SpikeCaptureController) {
        controller = nil
        guard let capture = finished.capture else {
            outcome = .failed("RoomPlan returned no data. \(finished.processingError ?? "")", nil)
            return
        }
        if roomName == nil {
            outcome = .unsaved(capture)
            isNameFocused = true
        } else {
            save(capture)
        }
    }

    private func save(_ capture: SpikeCapture) {
        guard let roomName else {
            outcome = .unsaved(capture)
            return
        }
        outcome = .saving
        let attempt = attempt
        Task {
            do {
                outcome = .saved(try await SpikeExport.save(capture, room: roomName, attempt: attempt))
            } catch {
                outcome = .failed(SpikeExport.describe(error), capture)
            }
            refreshSaved()
        }
    }

    private func refreshSaved() {
        savedScanIDs = SpikeExport.savedScanIDs()
        allSavedFiles = SpikeExport.allSavedFiles()
    }
}

/// One saved scan, opened from the Saved Scans list. Loads off the main thread: the processed room can be large.
private struct SpikeScanScreen: View {
    let scanID: String
    @State private var loaded: Result<SpikeExport.Saved, any Error>?

    var body: some View {
        Form {
            switch loaded {
            case nil:
                ProgressView()
            case .success(let saved):
                SpikeScanSections(saved: saved)
            case .failure(let error):
                Text(SpikeExport.describe(error)).foregroundStyle(.red).textSelection(.enabled)
            }
        }
        .navigationTitle(scanID)
        .task(id: scanID) {
            loaded = await Self.load(scanID)
        }
    }

    @concurrent
    private static func load(_ scanID: String) async -> Result<SpikeExport.Saved, any Error> {
        Result { try SpikeExport.load(scanID: scanID) }
    }
}

/// A scan's summary, share button and labelled plan.
private struct SpikeScanSections: View {
    let saved: SpikeExport.Saved

    var body: some View {
        Section(saved.scan.scanID) {
            LabeledContent("Duration", value: Duration.seconds(saved.scan.durationSeconds), format: .time(pattern: .minuteSecond))
            LabeledContent("Max thermal state", value: "\(saved.scan.maxThermalState)")
            if let setup = saved.scan.viewSetupSeconds, let start = saved.scan.sessionStartSeconds {
                LabeledContent("Scanner start (view + session)") {
                    Text("\(setup, format: .number.precision(.fractionLength(2))) s + \(start, format: .number.precision(.fractionLength(2))) s")
                }
            }
            if let error = saved.scan.processingError {
                Text(error).foregroundStyle(.red)
            }
            if saved.isRawDataMissing {
                Label("Saved (raw data missing)", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
            }
            ForEach(saved.log, id: \.self) { line in
                Text(line).font(.footnote).foregroundStyle(.secondary).textSelection(.enabled)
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

/// Full-screen RoomPlan capture with Cancel and Done. Keeps the screen awake while it is up,
/// so the scan doesn't pause when the display would dim.
private struct CaptureCover: View {
    let controller: SpikeCaptureController
    let onFinished: (SpikeCaptureController) -> Void
    let onCancel: () -> Void

    /// Starting RoomPlan blocks the main thread (see `SpikeCaptureController.makeView()`), so the
    /// cover first appears with a progress indicator and only then creates the capture view.
    @State private var isCaptureViewAdded = false

    var body: some View {
        ZStack {
            Color.black
            if isCaptureViewAdded {
                SpikeCaptureView(controller: controller)
            }
            if controller.phase == .ready {
                ProgressView("Starting scanner…")
                    .tint(.white)
                    .foregroundStyle(.white)
            }
        }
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
        .task {
            // Let the cover's presentation finish drawing before RoomPlan takes the main thread.
            try? await Task.sleep(for: .milliseconds(400))
            isCaptureViewAdded = true
        }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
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
