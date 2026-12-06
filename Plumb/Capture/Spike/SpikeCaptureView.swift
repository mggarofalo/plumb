#if DEBUG || SPIKE
import RoomPlan
import SwiftUI

/// Hosts RoomPlan's `RoomCaptureView` for the accuracy spike. Debug and Spike builds only; removed in task 2.4.
struct SpikeCaptureView: UIViewRepresentable {
    let controller: SpikeCaptureController

    func makeUIView(context: Context) -> RoomCaptureView {
        controller.makeView()
    }

    func updateUIView(_ uiView: RoomCaptureView, context: Context) {}
}
#endif
