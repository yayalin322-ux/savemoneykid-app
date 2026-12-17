import SwiftUI

/// Only positions of the original logo artwork and vector limbs change. No video or alternate face.
@MainActor
struct LedgerMascotView: View {
    let motion: PiggyMotion
    var animationAllowed = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var startedAt = Date.now
    @State private var finished = false

    private var still: Bool { reduceMotion || !animationAllowed || scenePhase != .active }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: still || finished)) { timeline in
            let elapsed = finished ? PiggyMotion.successMotionEnd : timeline.date.timeIntervalSince(startedAt)
            let frame = motion.frame(seconds: elapsed, reduceMotion: still)
            ZStack(alignment: .topLeading) {
                Canvas { context, _ in drawBody(in: context, frame: frame) }
                Image("PiggyMascotFace").renderingMode(.original).resizable().scaledToFit()
                    .frame(width: 84, height: 68).position(x: 68 + frame.headX, y: 67 + frame.headY)
                if frame.coinVisible {
                    Image("PiggyMascotCoin").renderingMode(.original).resizable()
                        .frame(width: 24 * frame.coinWidth, height: 24)
                        .position(x: 68 + frame.headX, y: motion == .success ? frame.coinY : frame.coinY + frame.headY)
                }
            }.frame(width: 136, height: 116)
        }
        .accessibilityHidden(true)
        .task(id: motion) {
            startedAt = .now
            finished = false
            guard motion == .success else { return }
            do { try await Task.sleep(for: .milliseconds(1180)) } catch { return }
            finished = true
        }
    }

    private func drawBody(in context: GraphicsContext, frame: PiggyMotion.Frame) {
        let ink = Color(uiColor: .adaptive(light: 0x482B27, dark: 0x916459))
        let pink = Color(hex: 0xF9D0B8)
        let feet = Color(hex: 0xE89483)
        let x = 68 + frame.headX
        let y = 67 + frame.headY

        func oval(_ x: Double, _ y: Double, _ width: Double, _ height: Double,
                  color: Color, line: Double = 0) {
            let p = Path(ellipseIn: CGRect(x: x - width / 2, y: y - height / 2, width: width, height: height))
            context.fill(p, with: .color(color))
            if line > 0 { context.stroke(p, with: .color(ink), lineWidth: line) }
        }
        func line(_ points: [CGPoint], color: Color, width: Double) {
            guard let first = points.first else { return }
            var path = Path(); path.move(to: first)
            for point in points.dropFirst() { path.addLine(to: point) }
            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
        }

        oval(x, 106, motion == .seated ? 106 : 91, 8, color: SMKColor.muted)
        switch motion {
        case .success:
            for side in [-1.0, 1.0] { oval(x + side * 20, y + 30, 20, 11, color: feet, line: 2.2) }
        case .seated:
            oval(x, y + 25, 57, 34, color: pink, line: 2.5)
            line([CGPoint(x: x + 27, y: y + 25), CGPoint(x: x + 41, y: y + 19),
                  CGPoint(x: x + 45, y: y + 11 + frame.step)], color: ink, width: 2.6)
            for side in [-1.0, 1.0] {
                oval(x + side * (23 + frame.stride), 103 + side * frame.step, 23, 12, color: feet, line: 2.4)
            }
        case .running:
            oval(x - 4, y + 19, 59, 28, color: pink, line: 2.5)
            line([CGPoint(x: x - 30, y: y + 20), CGPoint(x: x - 40, y: y + 15),
                  CGPoint(x: x - 44, y: y + 10)], color: ink, width: 2.5)
            for side in [-1.0, 1.0] {
                let hip = x + side * 15
                let foot = y + 38 - max(0, frame.step * side)
                line([CGPoint(x: hip, y: y + 22), CGPoint(x: hip + side * frame.stride * 0.5, y: y + 30),
                      CGPoint(x: hip + side * frame.stride, y: foot)], color: ink, width: 4.5)
            }
            if !still {
                for j in 0..<3 {
                    let trailX = x - 52 - Double(j) * 3
                    let trailY = 61 + Double(j) * 8
                    line([CGPoint(x: trailX - 5, y: trailY), CGPoint(x: trailX + 4, y: trailY)],
                         color: SMKColor.coral.opacity(0.35), width: 1.6)
                }
            }
        }
    }
}
