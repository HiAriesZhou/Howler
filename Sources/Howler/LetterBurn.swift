import AppKit
import SwiftUI

/// 以纸面为坐标系。每一列只向上燃烧，剩下的纸面不会分裂成孤立的碎片。
struct LetterBurnFront {
    static let duration: TimeInterval = 0.60
    static let paperGone: Double = 0.92
    private static let ignition: Double = 0.94
    private static let travel: Double = 0.59

    /// 0 是纸的上沿，1 是纸的下沿。
    static func remaining(at x: Double, progress: Double) -> Double {
        let distance = abs(x - ignition)
        let delay = distance * (x < ignition ? 0.35 : 0.55)
        let t = min(max((progress - delay) / travel, 0), 1)
        if t == 0 { return 1 }
        if t == 1 { return 0 }
        let grain = 0.021 * sin(26 * x + 0.7) + 0.010 * sin(79 * x + 2) + 0.006 * sin(173 * x)
        let burned = t * (1.13 - 0.13 * t) + grain * 4 * t * (1 - t)
        return 1 - burned
    }

    static func progress(elapsed: TimeInterval) -> Double { min(max(elapsed / duration, 0), 1) }

    static func emberOpacity(progress: Double, born: Double, life: Double) -> Double {
        let age = (progress - born) / life
        guard age >= 0, age < 1, progress < 1 else { return 0 }
        return min(age * 8, 1) * pow(1 - age, 2) * min((1 - progress) * 12, 1)
    }

    let paperMask: Path
    let edge: Path

    init(size: CGSize, progress: Double) {
        let count = min(max(Int(ceil(size.width / 5)), 48), 220)
        let front = (0...count).map { index in
            let x = Double(index) / Double(count)
            return CGPoint(x: x * size.width, y: Self.remaining(at: x, progress: progress) * size.height)
        }
        paperMask = Path { path in
            guard progress < Self.paperGone else { return }
            path.move(to: .zero)
            path.addLine(to: CGPoint(x: size.width, y: 0))
            for point in front.reversed() { path.addLine(to: point) }
            path.closeSubpath()
        }
        edge = Path { path in
            var active = false
            for point in front {
                let isBurning = point.y > 0 && point.y < size.height
                if isBurning {
                    if active { path.addLine(to: point) } else { path.move(to: point) }
                }
                active = isBurning
            }
        }
    }
}

/// 只持有内存快照。火线与纸边在同一纸面坐标系内，不移动窗口或正文。
struct BurningSnapshot: View {
    let image: NSImage
    let margins: EdgeInsets
    let start: TimeInterval

    private var paperSize: CGSize {
        CGSize(width: max(1, image.size.width - margins.leading - margins.trailing),
               height: max(1, image.size.height - margins.top - margins.bottom))
    }

    var body: some View {
        TimelineView(.animation) { _ in
            frame(progress: LetterBurnFront.progress(elapsed: CACurrentMediaTime() - start))
        }
        .padding(margins)
        .frame(width: image.size.width, height: image.size.height)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private func frame(progress: Double) -> some View {
        let front = LetterBurnFront(size: paperSize, progress: progress)
        return ZStack {
            SheetShadow().opacity(max(0, 1 - progress * 3))
            Color.clear
                .overlay(alignment: .topLeading) {
                    Image(nsImage: image).resizable()
                        .frame(width: image.size.width, height: image.size.height)
                        .offset(x: -margins.leading, y: -margins.top)
                }
                .clipShape(DeckledSheet())
                .mask { front.paperMask.fill(.white) }
            Canvas { context, size in
                var onPaper = context
                onPaper.clip(to: DeckledSheet().path(in: CGRect(origin: .zero, size: size)))
                let lip = front.edge.offsetBy(dx: 0, dy: -1.1)
                let lastCorner = min(1, max(0, (LetterBurnFront.paperGone - progress) * 24))
                let heat = min(1, progress * 27) * lastCorner
                onPaper.stroke(lip, with: .color(Color(hex: 0x61301C).opacity(0.72 * heat)),
                               style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                onPaper.stroke(front.edge, with: .color(Color(hex: 0xF09A39).opacity(0.45 * heat)),
                               style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
                onPaper.stroke(front.edge, with: .color(Color(hex: 0xFFD279).opacity(heat)),
                               style: StrokeStyle(lineWidth: 1.25, lineCap: .round, lineJoin: .round))
                drawEmbers(in: context, size: size, progress: progress)
            }
        }
        .frame(width: paperSize.width, height: paperSize.height)
    }

    private func drawEmbers(in context: GraphicsContext, size: CGSize, progress: Double) {
        for index in 0..<16 {
            let n = Double(index)
            let hue: UInt32 = index.isMultiple(of: 3) ? 0xFFDE90 : 0xDD8034
            let born = 0.09 + n * 0.052
            let life = 0.12 + Double(index % 4) * 0.02
            let opacity = LetterBurnFront.emberOpacity(progress: progress, born: born, life: life)
            guard opacity > 0 else { continue }
            let age = (progress - born) / life
            let x = 0.93 - n * 0.051 + 0.033 * sin(n * 2.4)
            let y = LetterBurnFront.remaining(at: x, progress: born)
            let radius = (0.75 + Double(index % 3) * 0.23) * (1 - 0.48 * age)
            let point = CGPoint(x: x * size.width + sin(n * 4) * age * 10,
                                y: y * size.height - age * (13 + Double(index % 5) * 4))
            let dot = CGRect(x: point.x - radius, y: point.y - radius, width: 2 * radius, height: 2 * radius)
            context.fill(Path(ellipseIn: dot), with: .color(Color(hex: hue).opacity(opacity)))
        }
    }
}
