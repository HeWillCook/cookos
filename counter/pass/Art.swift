import AppKit
import SwiftUI

// The pictures come from Blender. counter/pass/art has the scenes and the finished files.

struct Picture: View {
    let image: NSImage?

    init(_ name: String) { image = Self.load(name) }

    var body: some View {
        if let image { Image(nsImage: image).resizable().scaledToFill() } else { Night.glass }
    }

    /// For a layer, which draws nothing from an NSImage this large in a saved picture.
    @MainActor static func pixels(_ name: String) -> CGImage? { load(name)?.cgImage(forProposedRect: nil, context: nil, hints: nil) }

    @MainActor private static var kept: [String: NSImage] = [:]
    @MainActor static func load(_ name: String) -> NSImage? {
        if let image = kept[name] { return image }
        let file = (Bundle.main.resourceURL ?? Bundle.main.bundleURL).appendingPathComponent("art/\(name).jpg")
        kept[name] = NSImage(contentsOf: file)
        return kept[name]
    }
}

/// Where things are in the kitchen picture, in points. The numbers are the ones in art/scene.py.
enum Wall {
    static let size = CGSize(width: 1760, height: 760)
    static let rail: ClosedRange<CGFloat> = 157...181
    static let edge: CGFloat = 536

    /// The picture keeps its size and a narrow window sees less of it: first the words and the sign, then the pans.
    static func shift(_ width: CGFloat) -> CGFloat { width >= 860 ? 0 : width >= 720 ? width - 860 : -870 }
    /// How far the headline may go before it runs into the sign.
    static func words(_ width: CGFloat) -> CGFloat { width >= 720 ? 432 + shift(width) : width - 48 }
}

/// The kitchen at night. The heat lamps come on while something cooks.
struct Kitchenette: NSViewRepresentable {
    let cooking: Bool
    let width: CGFloat
    /// Only the rail, to draw in front of the tickets it holds.
    var rail = false

    @Environment(\.accessibilityReduceMotion) private var still

    func makeNSView(context: Context) -> Room { Room(rail: rail, still: still) }
    func updateNSView(_ room: Room, context: Context) { room.set(cooking: cooking, still: still, shift: Wall.shift(width)) }

    final class Room: NSView {
        private let rail: Bool
        private var walls: [(idle: CALayer, lit: CALayer)] = []
        private var shift: CGFloat = 0
        private let steam = CAEmitterLayer(), dark = CAGradientLayer()

        init(rail: Bool, still: Bool) {
            self.rail = rail
            super.init(frame: .zero)
            wantsLayer = true
            layer?.masksToBounds = true
            // A window wider than the picture sees it again, turned around like a mirror.
            for turned in [false, true] {
                let pair = (idle: CALayer(), lit: CALayer())
                for (part, name) in [(pair.idle, "pass-idle"), (pair.lit, "pass")] {
                    part.contents = Picture.pixels(name)
                    part.contentsGravity = .resize
                    if turned { part.transform = CATransform3DMakeScale(-1, 1, 1) }
                    layer?.addSublayer(part)
                }
                pair.lit.opacity = 0
                walls.append(pair)
            }
            guard !rail else { return }

            // Steam off the plates while something cooks.
            let puff = CAEmitterCell()
            puff.contents = Dot.image
            puff.birthRate = 5
            puff.lifetime = 5
            puff.lifetimeRange = 1.5
            puff.velocity = 30
            puff.velocityRange = 8
            puff.emissionLongitude = -.pi / 2
            puff.emissionRange = 0.35
            puff.scale = 0.8
            puff.scaleRange = 0.4
            puff.scaleSpeed = 0.55
            puff.alphaSpeed = -0.034
            puff.color = CGColor(red: 1, green: 0.80, blue: 0.62, alpha: 0.17)
            steam.emitterCells = [puff]
            steam.emitterShape = .line
            steam.renderMode = .additive
            steam.birthRate = 0
            layer?.addSublayer(steam)

            // The sign catches on the third try, once, when the window opens.
            dark.type = .radial
            dark.colors = [CGColor(red: 0.01, green: 0.01, blue: 0.04, alpha: 0.94), CGColor(red: 0.01, green: 0.01, blue: 0.04, alpha: 0.8), CGColor(red: 0.01, green: 0.01, blue: 0.04, alpha: 0)]
            dark.locations = [0, 0.6, 1]
            dark.startPoint = CGPoint(x: 0.5, y: 0.5)
            dark.endPoint = CGPoint(x: 1, y: 1)
            dark.opacity = 0
            layer?.addSublayer(dark)
            if !still {
                let flicker = CAKeyframeAnimation(keyPath: "opacity")
                flicker.values = [1, 1, 0.15, 0.95, 0.9, 0.1, 0.7, 0]
                flicker.keyTimes = [0, 0.4, 0.44, 0.5, 0.7, 0.74, 0.82, 1]
                flicker.duration = 1.3
                dark.add(flicker, forKey: "on")
            }
        }

        required init?(coder: NSCoder) { nil }
        override var isFlipped: Bool { true }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func layout() {
            super.layout()
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            for (i, pair) in walls.enumerated() {
                let frame = CGRect(x: shift + CGFloat(i) * Wall.size.width, y: rail ? -Wall.rail.lowerBound : 0,
                                   width: Wall.size.width, height: Wall.size.height)
                pair.idle.frame = frame
                pair.lit.frame = frame
            }
            steam.frame = bounds
            steam.emitterPosition = CGPoint(x: bounds.midX, y: Wall.edge - 38)
            steam.emitterSize = CGSize(width: bounds.width, height: 1)
            dark.frame = CGRect(x: shift + 380, y: -110, width: 560, height: 400)
            CATransaction.commit()
        }

        func set(cooking: Bool, still: Bool, shift: CGFloat) {
            if shift != self.shift { self.shift = shift; needsLayout = true }
            CATransaction.begin()
            CATransaction.setAnimationDuration(1.6)
            for pair in walls { pair.lit.opacity = cooking ? 1 : 0 }
            steam.birthRate = cooking && !still ? 1 : 0
            CATransaction.commit()
        }
    }
}

/// A soft round light, for sparks and steam.
private enum Dot {
    static let image: CGImage? = {
        let size = 32, space = CGColorSpaceCreateDeviceRGB()
        guard let draw = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                   bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let fade = CGGradient(colorsSpace: space, colors: [CGColor(gray: 1, alpha: 1), CGColor(gray: 1, alpha: 0.35), CGColor(gray: 1, alpha: 0)] as CFArray,
                                    locations: [0, 0.3, 1]) else { return nil }
        let middle = CGPoint(x: size / 2, y: size / 2)
        draw.drawRadialGradient(fade, startCenter: middle, startRadius: 0, endCenter: middle, endRadius: CGFloat(size) / 2, options: [])
        return draw.makeImage()
    }()
}

/// The kitchen wall and, below the counter, its reflection in a wet floor.
struct Backdrop: View {
    let cooking: Bool
    let width: CGFloat

    var body: some View {
        ZStack(alignment: .top) {
            Night.sky
            Picture("floor")
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
                .clipped()
                .padding(.top, Wall.edge + 30)
            Kitchenette(cooking: cooking, width: width)
                .frame(height: Wall.size.height)
                .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.78), .init(color: .clear, location: 0.98)],
                                     startPoint: .top, endPoint: .bottom))
        }
        .accessibilityHidden(true)
    }
}

/// The picture at the top of a station. It melts into the glass at its foot.
struct Plate<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        Color.clear
            .frame(height: 138)
            .overlay { content }
            .clipped()
            .mask(LinearGradient(stops: [.init(color: .black, location: 0.5), .init(color: .clear, location: 1)],
                                 startPoint: .top, endPoint: .bottom))
            .accessibilityHidden(true)
    }
}

/// Dark while a machine is off or not set up.
struct Dimmed: ViewModifier {
    let on: Bool
    func body(content: Content) -> some View {
        content.saturation(on ? 1.1 : 0.35).brightness(on ? 0 : -0.1).opacity(on ? 1 : 0.6).animation(.easeInOut(duration: 1.2), value: on)
    }
}

/// The grill glows as hard as its GPU works, breathes a little, and throws sparks.
struct Coals: View {
    let heat: Double
    let on: Bool
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View { Embers(heat: heat, still: still).modifier(Dimmed(on: on)) }
}

/// Core Animation runs all of it by itself. The same thing in SwiftUI kept a core 12% busy.
private struct Embers: NSViewRepresentable {
    let heat: Double
    let still: Bool

    func makeNSView(context: Context) -> Fire { Fire() }
    func updateNSView(_ fire: Fire, context: Context) { fire.burn(heat, still: still) }

    final class Fire: NSView {
        private let cold = CALayer(), hot = CALayer(), sparks = CAEmitterLayer()

        init() {
            super.init(frame: .zero)
            wantsLayer = true
            layer?.masksToBounds = true
            for (part, name) in [(cold, "grill-cold"), (hot, "grill")] {
                part.contents = Picture.pixels(name)
                part.contentsGravity = .resizeAspectFill
                part.masksToBounds = true
                layer?.addSublayer(part)
            }
            hot.opacity = 0

            let spark = CAEmitterCell()
            spark.name = "spark"
            spark.contents = Dot.image
            spark.birthRate = 16
            spark.lifetime = 2.6
            spark.lifetimeRange = 1.2
            spark.velocity = 42
            spark.velocityRange = 26
            spark.emissionLongitude = .pi / 2
            spark.emissionRange = 0.7
            spark.yAcceleration = 10
            spark.scale = 0.16
            spark.scaleRange = 0.1
            spark.scaleSpeed = -0.04
            spark.alphaSpeed = -0.4
            spark.color = CGColor(red: 1, green: 0.55, blue: 0.16, alpha: 1)
            sparks.emitterCells = [spark]
            sparks.emitterShape = .line
            sparks.renderMode = .additive
            sparks.birthRate = 0
            layer?.addSublayer(sparks)
        }

        required init?(coder: NSCoder) { nil }

        override func layout() {
            super.layout()
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            cold.frame = bounds
            hot.frame = bounds
            sparks.frame = bounds
            sparks.emitterPosition = CGPoint(x: bounds.midX, y: bounds.height * 0.45)
            sparks.emitterSize = CGSize(width: bounds.width * 0.42, height: 1)
            CATransaction.commit()
        }

        func burn(_ heat: Double, still: Bool) {
            CATransaction.begin()
            CATransaction.setAnimationDuration(1.2)
            hot.opacity = heat < 0.02 ? 0 : Float(min(1, pow(heat, 0.5)))
            sparks.birthRate = still || heat < 0.15 ? 0 : Float(heat)
            CATransaction.commit()
            if still || heat < 0.15 {
                hot.removeAnimation(forKey: "breath")
            } else if hot.animation(forKey: "breath") == nil {
                let breath = CAKeyframeAnimation(keyPath: "opacity")
                breath.values = [0, -0.16, -0.04, -0.2, -0.08, 0]
                breath.keyTimes = [0, 0.22, 0.41, 0.63, 0.82, 1]
                breath.calculationMode = .cubic
                breath.isAdditive = true
                breath.duration = 4.3
                breath.repeatCount = .infinity
                hot.add(breath, forKey: "breath")
            }
        }
    }
}

/// A VM as the thing in the kitchen it is named after, framed in its own color.
struct Portrait: View {
    let name: String
    let color: Color
    let on: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 7)
        Color.clear
            .frame(width: 46, height: 46)
            .overlay { Picture(name).modifier(Dimmed(on: on)) }
            .clipShape(shape)
            .overlay(shape.strokeBorder(color.opacity(on ? 1 : 0.45), lineWidth: 2))
            .shadow(color: color.opacity(on ? 0.8 : 0), radius: 6)
            .accessibilityHidden(true)
    }
}
