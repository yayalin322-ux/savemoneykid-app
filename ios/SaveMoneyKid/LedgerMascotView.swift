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

/// Overlays the card border, but reserves space above it and never takes focus or touches.
@MainActor
private struct PiggyPerchedField: ViewModifier {
    let visible: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var startedAt = Date.now
    @State private var finished = false
    private let edge = 68.0

    private var animate: Bool {
        !finished && !reduceMotion && UserPreferences.load().reduceAnimations != true && scenePhase == .active
    }

    func body(content: Content) -> some View {
        content.padding(.top, edge)
            .overlay(alignment: .topTrailing) {
                if visible {
                    TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !animate)) { timeline in
                        let frame = PiggyPerchMotion.frame(seconds: timeline.date.timeIntervalSince(startedAt), animated: animate)
                        PiggyPerchArtwork(frame: frame, edge: edge)
                    }
                    .frame(width: 80, height: 75)
                    .padding(.trailing, 12)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
            }
            .task {
                guard !finished else { return }
                startedAt = .now
                do { try await Task.sleep(for: PiggyPerchMotion.hold) } catch { return }
                finished = true
            }
            .onChange(of: visible) { _, visible in
                // Clearing a search restores the still pose, without restarting the entrance.
                if !visible { finished = true }
            }
    }
}

extension View {
    @MainActor
    func piggyFieldPerch(visible: Bool = true) -> some View {
        modifier(PiggyPerchedField(visible: visible))
    }
}

@MainActor
private struct PiggyPerchArtwork: View {
    let frame: PiggyPerchMotion.Frame
    let edge: Double
    private let center = 39.0
    private var headY: Double { edge - 24 - frame.lift }
    private var ink: Color { Color(uiColor: .adaptive(light: 0x482B27, dark: 0x916459)) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Canvas { context, _ in
                oval(in: context, x: center - 36, y: edge - 3, w: 72, h: 8, fill: SMKColor.muted)
                let top = headY + 11
                oval(in: context, x: center - 27, y: top, w: 56, h: edge + 3 - top,
                     fill: Color(hex: 0xF9D0B8), stroke: 1.8)
                var tail = Path()
                tail.move(to: CGPoint(x: center + 20, y: headY + 19))
                tail.addLine(to: CGPoint(x: center + 35, y: headY + 15))
                tail.addLine(to: CGPoint(x: center + 37, y: headY + 11 - frame.pawLift / 3))
                tail.addLine(to: CGPoint(x: center + 33, y: headY + 8 - frame.pawLift / 3))
                context.stroke(tail, with: .color(ink), style: StrokeStyle(lineWidth: 2.1, lineCap: .round, lineJoin: .round))
            }
            Image("PiggyMascotFace").renderingMode(.original).resizable().scaledToFit()
                .frame(width: 55, height: 45).position(x: center, y: headY)
            Image("PiggyMascotCoin").renderingMode(.original).resizable().scaledToFit()
                .frame(width: 13, height: 13).position(x: center, y: headY - 27)
            Canvas { context, _ in
                let y = edge - 6 - frame.lift * 0.4
                let paw = Color(hex: 0xE89483)
                oval(in: context, x: center - 21, y: y, w: 14, h: 11, fill: paw, stroke: 1.7)
                oval(in: context, x: center + 8, y: y - frame.pawLift, w: 15, h: 11, fill: paw, stroke: 1.7)
            }
        }
    }

    private func oval(in context: GraphicsContext, x: Double, y: Double, w: Double, h: Double,
                      fill: Color, stroke: Double = 0) {
        let shape = Path(ellipseIn: CGRect(x: x, y: y, width: w, height: h))
        context.fill(shape, with: .color(fill))
        if stroke > 0 { context.stroke(shape, with: .color(ink), lineWidth: stroke) }
    }
}
