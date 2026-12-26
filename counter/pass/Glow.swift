import AppKit
import SwiftUI

// How lit each part of the page is. It is dark while nothing goes on there and gets brighter the harder it works.

extension PassModel {
    /// From 0, at rest, to 1, all it can do. Always from a reading, and 0 when that is old.
    func glow(_ place: Place) -> Double {
        let raw: Double
        switch place {
        case .needs:
            let all = matters
            raw = all.contains { $0.rank == .question || $0.rank == .failure } ? 1 : all.contains { $0.rank == .left } ? 0.45 : all.isEmpty ? 0 : 0.25
        case .agents:
            raw = busyAgents == 0 ? 0 : 0.55 + 0.15 * Double(busyAgents - 1)
        case .grill:
            let load = stale("grill") == nil && grill?.state == "on" ? grill?.gpu?.busy ?? 0 : 0
            raw = !running.isEmpty || stranger != nil ? max(0.5, load) : load * 0.5
        case .kitchen:
            raw = stale("kitchen") == nil && kitchen?.state == "on" ? kitchen?.nodes?.map(\.cpu).max() ?? 0 : 0
        case .counter:
            raw = stale("counter") == nil ? counter.map { ($0.loadNow ?? 0) / max(1, $0.cores) } ?? 0 : 0
        case .tailnet:
            raw = 0                                  // It only connects the others.
        case .pulls:
            raw = stale("pulls") == nil && pullList?.pulls?.contains(where: \.yours) == true ? 0.5 : 0
        case .sous:
            raw = busyAgents == 0 ? 0 : 0.5          // The agents that work now use up the limits.
        }
        return min(1, max(0, raw))
    }

    /// A light goes along the edge of a part where something works right now.
    func moving(_ place: Place) -> Bool {
        switch place {
        case .grill: !running.isEmpty || stranger != nil
        case .agents: busyAgents > 0
        case .kitchen: glow(.kitchen) >= 0.5
        case .counter: glow(.counter) >= 0.5
        case .needs, .pulls, .tailnet, .sous: false
        }
    }

    private var busyAgents: Int { (all?.working ?? []).filter(\.active).count }

    func light(on place: Place) -> Lit { Lit(hue: place.hue(glow(place)), glow: glow(place), moving: moving(place), tint: place == .grill ? 0.20 : 0.11) }
}

/// The color of a plate and how lit it is.
struct Lit: Equatable {
    var hue: Color
    var glow = 0.0
    var moving = false
    /// How much of the color the metal has at rest. Orange needs more of it, because the metal itself is blue.
    var tint = 0.11
}

extension Place {
    /// The Grill goes from a dark ember to bright orange. The others keep their color and only get brighter.
    func hue(_ glow: Double) -> Color {
        guard self == .grill else { return sign.color }
        let mix = { (from: Double, to: Double) in (from + (to - from) * glow) / 255 }
        return Color(red: mix(0xD9, 0xFF), green: mix(0x74, 0x76), blue: mix(0x1A, 0x1E))
    }
}

/// The light that goes along a top edge. Core Animation moves it, so the app itself has nothing to do for it.
struct Sweep: NSViewRepresentable {
    let color: Color
    /// Seconds from one end to the other.
    let time: Double

    func makeNSView(context: Context) -> Strip { Strip() }
    func updateNSView(_ view: Strip, context: Context) { view.set(NSColor(color), time) }

    final class Strip: NSView {
        private let light = CAGradientLayer()
        private var time = 0.0, wide: CGFloat = 0

        override init(frame: NSRect) {
            super.init(frame: frame)
            wantsLayer = true
            layer?.masksToBounds = true
            light.startPoint = CGPoint(x: 0, y: 0.5)
            light.endPoint = CGPoint(x: 1, y: 0.5)
            layer?.addSublayer(light)
        }
        required init?(coder: NSCoder) { nil }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        func set(_ color: NSColor, _ time: Double) {
            let bright = color.blended(withFraction: 0.65, of: .white) ?? color
            light.colors = [color.withAlphaComponent(0).cgColor, bright.cgColor, color.withAlphaComponent(0).cgColor]
            if time != self.time { self.time = time; go() }
        }
        override func layout() { super.layout(); if bounds.width != wide { go() } }
        override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); if window != nil { go() } }       // Leaving a window ends an animation.

        private func go() {
            wide = bounds.width
            guard wide > 0, time > 0 else { return }
            let long = min(260, wide * 0.4)
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            light.frame = CGRect(x: -long, y: 0, width: long, height: bounds.height)
            CATransaction.commit()
            let move = CABasicAnimation(keyPath: "position.x")
            move.fromValue = -long / 2
            move.toValue = wide + long / 2
            move.duration = time
            move.repeatCount = .infinity
            move.isRemovedOnCompletion = false
            move.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            light.add(move, forKey: "move")
        }
    }
}
