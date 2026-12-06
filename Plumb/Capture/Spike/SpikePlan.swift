#if DEBUG || SPIKE
import CoreGraphics

/// Top-down plan of a scanned room's walls and openings, labelled so tape readings
/// can be matched to scan surfaces. Shows labels only, never lengths, so the tape
/// readings stay blind to the scan. Debug and Spike builds only; removed in task 2.4.
nonisolated struct SpikePlan: Equatable {
    enum Kind: String, CaseIterable {
        case wall = "W", door = "D", window = "Win", opening = "O"
    }

    struct Segment: Equatable {
        var label: String
        var kind: Kind
        var start: CGPoint
        var end: CGPoint
        var midpoint: CGPoint { CGPoint(x: (start.x + end.x) / 2, y: (start.y + end.y) / 2) }
    }

    /// A surface seen from above: its centre and its local x axis on the floor (x, z) plane, and its width.
    struct Footprint {
        var kind: Kind
        var center: CGPoint
        var axis: CGPoint
        var width: CGFloat
    }

    var segments: [Segment]

    /// Labels each footprint "<kind><n>", counting from 1 per kind in the given order,
    /// which is the order of the surface arrays in `capturedRoom.json`.
    init(footprints: [Footprint]) {
        var counts: [Kind: Int] = [:]
        segments = footprints.map { footprint in
            let n = counts[footprint.kind, default: 0] + 1
            counts[footprint.kind] = n
            let length = (footprint.axis.x * footprint.axis.x + footprint.axis.y * footprint.axis.y).squareRoot()
            let unit = length > 0 ? CGPoint(x: footprint.axis.x / length, y: footprint.axis.y / length) : CGPoint(x: 1, y: 0)
            let half = footprint.width / 2
            return Segment(
                label: "\(footprint.kind.rawValue)\(n)",
                kind: footprint.kind,
                start: CGPoint(x: footprint.center.x - unit.x * half, y: footprint.center.y - unit.y * half),
                end: CGPoint(x: footprint.center.x + unit.x * half, y: footprint.center.y + unit.y * half)
            )
        }
    }

    /// Maps plan coordinates (metres, x right, z down) into `size` with `inset` points of margin, keeping aspect ratio.
    func fit(in size: CGSize, inset: CGFloat) -> (CGPoint) -> CGPoint {
        let points = segments.flatMap { [$0.start, $0.end] }
        guard let minX = points.map(\.x).min(), let maxX = points.map(\.x).max(),
              let minY = points.map(\.y).min(), let maxY = points.map(\.y).max()
        else { return { $0 } }
        let spanX = max(maxX - minX, 0.01)
        let spanY = max(maxY - minY, 0.01)
        let scale = min((size.width - 2 * inset) / spanX, (size.height - 2 * inset) / spanY)
        let offsetX = (size.width - spanX * scale) / 2
        let offsetY = (size.height - spanY * scale) / 2
        return { CGPoint(x: offsetX + ($0.x - minX) * scale, y: offsetY + ($0.y - minY) * scale) }
    }
}
#endif
