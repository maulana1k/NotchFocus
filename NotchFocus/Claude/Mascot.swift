import AppKit
import SwiftUI

/// The Claude Code mascot in white. The artwork (`Resources/clawd.svg`) belongs to Anthropic
/// and is not covered by this project's license. Without the file a sparkle is drawn.
/// With `animates` it walks, waves and jumps in hard steps, like a retro sprite.
/// Core Animation flips the frames, so it costs almost no CPU.
struct Mascot: NSViewRepresentable {
    enum Move: Hashable {
        /// Walk, wave, jump: working. The others act out one alert each.
        case routine, hop, cheer, wave, raise, shake
    }

    let animates: Bool
    var move = Move.routine

    func makeNSView(context: Context) -> MascotView { MascotView() }
    func updateNSView(_ view: MascotView, context: Context) {
        view.move = move
        view.animates = animates
    }
}

/// Each frame moves parts of the one artwork, in its own 47 x 38 units (origin bottom-left).
private struct Pose {
    var dx: CGFloat = 0
    var dy: CGFloat = 0
    /// How far the first and third legs, and the second and fourth, are pulled up.
    var liftA: CGFloat = 0
    var liftB: CGFloat = 0
    var leftArm: CGFloat = 0
    var rightArm: CGFloat = 0

    static let stand = Pose()

    static func frames(for move: Mascot.Move) -> [Pose] {
        switch move {
        case .routine: routine
        case .hop:  // one small, calm hop
            [Pose(dy: -3, liftA: 3, liftB: 3), Pose(dy: 4), Pose(dy: 4), stand, stand, stand, stand, stand]
        case .cheer:  // celebrating: big jumps side to side, arms up
            [Pose(dy: -4, liftA: 4, liftB: 4), Pose(dx: -3, dy: 6, leftArm: 9, rightArm: 9),
             Pose(dx: -3, dy: 6, liftA: 4, liftB: 4, leftArm: 9), Pose(), Pose(dy: -4, liftA: 4, liftB: 4),
             Pose(dx: 3, dy: 6, leftArm: 9, rightArm: 9), Pose(dx: 3, dy: 6, liftA: 4, liftB: 4, rightArm: 9), Pose()]
        case .wave:  // one arm up, leaning: "hey, a question"
            [Pose(dx: 2, rightArm: 9), Pose(dx: 2), Pose(dx: 2, rightArm: 9), Pose(dx: 2), stand, stand]
        case .raise:  // both arms flapping: "waiting for your OK"
            [Pose(leftArm: 9), Pose(rightArm: 9), Pose(leftArm: 9), Pose(rightArm: 9),
             Pose(leftArm: 9, rightArm: 9), Pose(leftArm: 9, rightArm: 9)]
        case .shake:  // slumped and shaking its head
            [Pose(dx: -3, dy: -3, liftA: 3, liftB: 3, leftArm: -4, rightArm: -4),
             Pose(dx: 3, dy: -3, liftA: 3, liftB: 3, leftArm: -4, rightArm: -4)]
        }
    }

    /// Walk, wave, jump, with a short rest between.
    private static let routine: [Pose] = [
        stand, stand,
        Pose(dx: -2, liftA: 5), Pose(dx: -3), Pose(dx: -2, liftB: 5), Pose(),
        Pose(dx: 2, liftA: 5), Pose(dx: 3), Pose(dx: 2, liftB: 5), Pose(),
        stand,
        Pose(rightArm: 9), Pose(), Pose(rightArm: 9), Pose(),
        Pose(leftArm: 9), Pose(), Pose(leftArm: 9), Pose(),
        stand,
        Pose(dy: -4, liftA: 4, liftB: 4), Pose(dy: 6, leftArm: 9, rightArm: 9),
        Pose(dy: 6, liftA: 4, liftB: 4, leftArm: 9, rightArm: 9), Pose(dy: -4, liftA: 4, liftB: 4)
    ]
}

final class MascotView: NSView {
    private static let art = Bundle.main.url(forResource: "clawd", withExtension: "svg").flatMap(NSImage.init(contentsOf:))
    /// Room above for the jump and at the sides for the walk.
    private static let canvas = CGSize(width: 53, height: 44)
    private static var rendered: [Mascot.Move: [CGImage]] = [:]

    private static func frames(for move: Mascot.Move) -> [CGImage] {
        if let frames = rendered[move] { return frames }
        let frames = Pose.frames(for: move).compactMap { render($0) }
        rendered[move] = frames
        return frames
    }

    private let sprite = CALayer()
    var animates = false { didSet { if animates != oldValue { animate() } } }
    var move = Mascot.Move.routine { didSet { if move != oldValue { animate() } } }

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        sprite.contents = Self.frames(for: move).first
        sprite.contentsGravity = .resizeAspect
        layer?.addSublayer(sprite)
    }

    required init?(coder: NSCoder) { nil }

    override func layout() {
        super.layout()
        sprite.frame = bounds
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        animate()
    }

    private func animate() {
        sprite.removeAnimation(forKey: "routine")
        let frames = Self.frames(for: move)
        sprite.contents = frames.first
        guard animates, !frames.isEmpty else { return }
        let routine = CAKeyframeAnimation(keyPath: "contents")
        routine.values = frames
        routine.calculationMode = .discrete
        routine.duration = Double(frames.count) * 0.16
        routine.repeatCount = .infinity
        routine.isRemovedOnCompletion = false
        sprite.add(routine, forKey: "routine")
    }

    private static func render(_ pose: Pose) -> CGImage? {
        let scale: CGFloat = 4
        guard let context = CGContext(data: nil, width: Int(canvas.width * scale), height: Int(canvas.height * scale),
                                      bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.scaleBy(x: scale, y: scale)
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)

        func draw(_ part: CGRect, dx: CGFloat = 0, dy: CGFloat = 0) {
            guard let art else { return }
            art.draw(in: part.offsetBy(dx: 3 + pose.dx + dx, dy: pose.dy + dy), from: part, operation: .sourceOver, fraction: 1)
        }
        for (index, x) in [5.0, 13.3, 29.9, 38.3].enumerated() {
            draw(CGRect(x: x, y: 0, width: 4.5, height: 9.9), dy: index % 2 == 0 ? pose.liftA : pose.liftB)
        }
        draw(CGRect(x: 5.08, y: 9.9, width: 37.4, height: 28.1))  // body
        draw(CGRect(x: 0, y: 18.9, width: 5.1, height: 9.2), dy: pose.leftArm)
        draw(CGRect(x: 42.4, y: 18.9, width: 4.6, height: 9.2), dy: pose.rightArm)

        if art == nil, let sparkle = NSImage(systemSymbolName: "sparkle", accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 30, weight: .bold)) {
            sparkle.draw(in: CGRect(x: 10 + pose.dx, y: 4 + pose.dy, width: 33, height: 33))
        }

        context.setBlendMode(.sourceAtop)
        context.setFillColor(.white)
        context.fill(CGRect(origin: .zero, size: canvas))
        return context.makeImage()
    }
}
