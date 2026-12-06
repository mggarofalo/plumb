#if DEBUG || SPIKE
import Foundation
import RoomPlan

/// What one finished capture session produced, held in memory until it is saved under a room name.
/// Sendable so encoding and writing can run off the main thread. Debug and Spike builds only; removed in task 2.4.
nonisolated struct SpikeCapture: Sendable {
    var rawData: CapturedRoomData
    /// Encoding attempts made in RoomPlan's delegate callback, and their result.
    var rawEncoding: SpikeRawData
    var room: CapturedRoom?
    var startedAt: Date
    var durationSeconds: Double
    var maxThermalState: Int
    var processingError: String?
    var viewSetupSeconds: Double?
    var sessionStartSeconds: Double?

    /// The metadata for saving this capture as `room`'s attempt `attempt`, with plan labels from `labels`.
    func scan(room name: String, attempt: Int, labels: [String: String]) -> SpikeScan {
        SpikeScan(
            room: name,
            attempt: attempt,
            startedAt: startedAt,
            durationSeconds: durationSeconds,
            osVersion: SpikeScan.currentOSVersion,
            deviceModel: SpikeScan.currentDeviceModel,
            maxThermalState: maxThermalState,
            labels: labels,
            processingError: processingError,
            viewSetupSeconds: viewSetupSeconds,
            sessionStartSeconds: sessionStartSeconds
        )
    }
}
#endif
