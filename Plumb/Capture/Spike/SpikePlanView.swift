#if DEBUG || SPIKE
import SwiftUI

/// Draws a `SpikePlan`: walls as lines, openings as coloured bars, each with its label.
/// Debug and Spike builds only; removed in task 2.4.
struct SpikePlanView: View {
    let plan: SpikePlan

    var body: some View {
        Canvas { context, size in
            let map = plan.fit(in: size, inset: 28)
            for segment in plan.segments {
                var path = Path()
                path.move(to: map(segment.start))
                path.addLine(to: map(segment.end))
                let style = Self.style(segment.kind)
                context.stroke(path, with: .color(style.color), style: StrokeStyle(lineWidth: style.width, lineCap: .round))
            }
            for segment in plan.segments {
                let text = Text(segment.label)
                    .font(.caption.bold())
                    .foregroundStyle(Self.style(segment.kind).color)
                let offset: CGFloat = segment.kind == .wall ? -10 : 10
                let point = map(segment.midpoint)
                context.draw(text, at: CGPoint(x: point.x, y: point.y + offset))
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityLabel("Plan with labels \(plan.segments.map(\.label).joined(separator: ", "))")
    }

    private static func style(_ kind: SpikePlan.Kind) -> (color: Color, width: CGFloat) {
        switch kind {
        case .wall: (.primary, 3)
        case .door: (.orange, 7)
        case .window: (.blue, 7)
        case .opening: (.green, 7)
        }
    }
}

#Preview {
    SpikePlanView(plan: SpikePlan(footprints: [
        .init(kind: .wall, center: CGPoint(x: 0, y: -2), axis: CGPoint(x: 1, y: 0), width: 4),
        .init(kind: .wall, center: CGPoint(x: 2, y: 0), axis: CGPoint(x: 0, y: 1), width: 4),
        .init(kind: .wall, center: CGPoint(x: 0, y: 2), axis: CGPoint(x: -1, y: 0), width: 4),
        .init(kind: .wall, center: CGPoint(x: -2, y: 0), axis: CGPoint(x: 0, y: -1), width: 4),
        .init(kind: .door, center: CGPoint(x: 0.8, y: 2), axis: CGPoint(x: 1, y: 0), width: 0.9),
        .init(kind: .window, center: CGPoint(x: 2, y: 0), axis: CGPoint(x: 0, y: 1), width: 1.2),
    ]))
    .padding()
}
#endif
