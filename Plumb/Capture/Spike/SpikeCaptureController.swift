#if DEBUG || SPIKE
import Foundation
import Observation
import RoomPlan

/// Drives one `RoomCaptureView` session for the accuracy spike: start, Done, and the
/// raw and processed results. Debug and Spike builds only; removed in task 2.4.
@Observable
final class SpikeCaptureController: NSObject {
    enum Phase: Equatable {
        case ready, capturing, processing, finished
    }

    private(set) var phase: Phase = .ready
    private(set) var startedAt: Date?
    private(set) var stoppedAt: Date?
    private(set) var maxThermalState: ProcessInfo.ThermalState = .nominal
    private(set) var rawData: CapturedRoomData?
    @ObservationIgnored private var rawEncoding = SpikeRawData()
    private(set) var room: CapturedRoom?
    private(set) var processingError: String?
    @ObservationIgnored private var viewSetupSeconds: Double?
    @ObservationIgnored private var sessionStartSeconds: Double?

    @ObservationIgnored private var captureView: RoomCaptureView?
    @ObservationIgnored private var thermalObserver: (any NSObjectProtocol)?

    override init() {
        super.init()
    }

    required init?(coder: NSCoder) {
        nil
    }

    var durationSeconds: Double {
        guard let startedAt else { return 0 }
        return (stoppedAt ?? .now).timeIntervalSince(startedAt)
    }

    /// The finished session's results, once the raw data has arrived.
    var capture: SpikeCapture? {
        guard phase == .finished, let rawData, let startedAt else { return nil }
        return SpikeCapture(
            rawData: rawData,
            rawEncoding: rawEncoding,
            room: room,
            startedAt: startedAt,
            durationSeconds: durationSeconds,
            maxThermalState: maxThermalState.rawValue,
            processingError: processingError,
            viewSetupSeconds: viewSetupSeconds,
            sessionStartSeconds: sessionStartSeconds
        )
    }

    /// `RoomCaptureView` is main-actor only, so creating it and starting its session can't move
    /// off the main thread; both are timed and saved with the scan to show which one blocks.
    func makeView() -> RoomCaptureView {
        let clock = ContinuousClock()
        let setupStart = clock.now
        let view = RoomCaptureView(frame: .zero)
        viewSetupSeconds = setupStart.duration(to: clock.now) / .seconds(1)
        view.delegate = self
        captureView = view
        // Start once the view is in place; SwiftUI adds it to the window after this returns.
        Task { @MainActor in self.start() }
        return view
    }

    private func start() {
        guard phase == .ready, let captureView else { return }
        maxThermalState = ProcessInfo.processInfo.thermalState
        thermalObserver = NotificationCenter.default.addObserver(
            forName: ProcessInfo.thermalStateDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.recordThermalState() }
        }
        let clock = ContinuousClock()
        let runStart = clock.now
        captureView.captureSession.run(configuration: RoomCaptureSession.Configuration())
        sessionStartSeconds = runStart.duration(to: clock.now) / .seconds(1)
        startedAt = .now
        phase = .capturing
    }

    /// The user tapped Done: stop capturing and let RoomPlan process the room.
    func finish() {
        guard phase == .capturing else { return }
        recordThermalState()
        stoppedAt = .now
        captureView?.captureSession.stop()
        phase = .processing
    }

    /// Stops the session without keeping anything.
    func cancel() {
        if phase == .capturing {
            captureView?.captureSession.stop()
        }
        endThermalObservation()
        phase = .ready
    }

    private func recordThermalState() {
        let state = ProcessInfo.processInfo.thermalState
        if state.rawValue > maxThermalState.rawValue {
            maxThermalState = state
        }
    }

    private func endThermalObservation() {
        if let thermalObserver {
            NotificationCenter.default.removeObserver(thermalObserver)
        }
        thermalObserver = nil
    }

    private func received(rawData: CapturedRoomData, encoding: SpikeRawData, error: String?) {
        self.rawData = rawData
        rawEncoding = encoding
        if let error {
            processingError = error
        }
    }

    private func received(room: CapturedRoom, error: String?) {
        if let error {
            processingError = error
        } else {
            self.room = room
        }
        endThermalObservation()
        phase = .finished
    }

    /// Gives up waiting for RoomPlan's processed room; the raw data can still be exported.
    func finishWithRawDataOnly() {
        guard rawData != nil else { return }
        processingError = processingError ?? "Processing was skipped; only raw data was kept."
        endThermalObservation()
        phase = .finished
    }
}

extension SpikeCaptureController: RoomCaptureViewDelegate {
    nonisolated func encode(with coder: NSCoder) {}

    /// Encodes the raw data here, before returning and letting RoomPlan build the room from it:
    /// encoding it later, at save time, failed on device (see `SpikeRawData`).
    nonisolated func captureView(shouldPresent roomDataForProcessing: CapturedRoomData, error: (any Error)?) -> Bool {
        let message = error.map { String(describing: $0) }
        var encoding = SpikeRawData()
        encoding.encode(roomDataForProcessing, at: .callback)
        Task { @MainActor in
            self.received(rawData: roomDataForProcessing, encoding: encoding, error: message)
        }
        return true
    }

    nonisolated func captureView(didPresent processedResult: CapturedRoom, error: (any Error)?) {
        let message = error.map { String(describing: $0) }
        Task { @MainActor in
            self.received(room: processedResult, error: message)
        }
    }
}
#endif
