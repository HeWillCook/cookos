import AppKit
import SwiftUI

/// The Forge palette after dark: the same hues, lit from inside.
enum Night {
    static let sky     = Color(red: 0.016, green: 0.018, blue: 0.055)
    static let glass   = Color(red: 0.030, green: 0.034, blue: 0.088)
    static let ink     = Color(red: 0.965, green: 0.972, blue: 1.000)
    static let soft    = Color(red: 0.690, green: 0.730, blue: 0.870)
    static let scarlet = Color(red: 1.000, green: 0.255, blue: 0.190)
    static let orange  = Color(red: 1.000, green: 0.520, blue: 0.130)
    static let yellow  = Color(red: 1.000, green: 0.850, blue: 0.350)
    static let cobalt  = Color(red: 0.270, green: 0.500, blue: 1.000)
    static let cyan    = Color(red: 0.300, green: 0.880, blue: 1.000)
    static let mint    = Color(red: 0.180, green: 0.930, blue: 0.640)
    static let lime    = Color(red: 0.740, green: 0.980, blue: 0.430)
    static let violet  = Color(red: 0.610, green: 0.400, blue: 1.000)
    static let pink    = Color(red: 1.000, green: 0.370, blue: 0.690)
}

/// The two colors a station is lit in.
struct Tube: Equatable {
    let from, to: Color

    static let grill   = Tube(from: Night.scarlet, to: Night.yellow)
    static let kitchen = Tube(from: Night.cobalt, to: Night.cyan)
    static let counter = Tube(from: Night.mint, to: Night.lime)
    static let sous    = Tube(from: Night.violet, to: Night.pink)
    static let warn    = Tube(from: Night.orange, to: Night.yellow)
    static let alarm   = Tube(from: Night.scarlet, to: Night.orange)

    var across: LinearGradient { LinearGradient(colors: [from, to], startPoint: .leading, endPoint: .trailing) }
}

private struct Lit: EnvironmentKey { static let defaultValue = Tube.kitchen }
extension EnvironmentValues { var tube: Tube { get { self[Lit.self] } set { self[Lit.self] = newValue } } }

/// The lettering of the COOK OS sign, or the system's own where that font is missing.
func sign(_ size: CGFloat) -> Font {
    NSFont(name: "HackNF-BoldItalic", size: size) == nil ? .system(size: size, weight: .bold, design: .monospaced).italic()
                                                         : .custom("HackNF-BoldItalic", fixedSize: size)
}

/// Lettering bent from a glass tube. Dark when nothing powers it.
struct NeonText: View {
    let text: String
    let color: Color
    var size: CGFloat = 26
    var on = true

    var body: some View {
        Text(text).font(sign(size))
            .foregroundStyle(on ? AnyShapeStyle(Color.white.mix(color, 0.22)) : AnyShapeStyle(Color(red: 0.573, green: 0.584, blue: 0.671)))
            .shadow(color: color.opacity(on ? 0.95 : 0), radius: 3)
            .shadow(color: color.opacity(on ? 0.75 : 0), radius: 11)
            .animation(.easeInOut(duration: 0.8), value: on)
    }
}

extension Color {
    func mix(_ other: Color, _ part: Double) -> Color {
        let a = NSColor(self).usingColorSpace(.sRGB) ?? .white, b = NSColor(other).usingColorSpace(.sRGB) ?? .white
        return Color(nsColor: a.blended(withFraction: part, of: b) ?? a)
    }
}

/// Dark glass in a steel frame, lit along its top edge and at the corners while the machine is on.
struct Panel: ViewModifier {
    let tube: Tube
    let on: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10)
        let light = LinearGradient(colors: [tube.from, tube.to], startPoint: .leading, endPoint: .trailing)
        content
            .background { shape.fill(LinearGradient(colors: [Night.glass.opacity(0.92), Night.sky.opacity(0.95)], startPoint: .top, endPoint: .bottom)) }
            .clipShape(shape)
            .background {
                // Its light on the floor around it.
                if on { shape.stroke(light, lineWidth: 6).mask { Corners() }.blur(radius: 14) }
            }
            .overlay { shape.strokeBorder(Night.soft.opacity(0.24), lineWidth: 1) }
            .overlay {
                if on {
                    ZStack {
                        shape.strokeBorder(light, lineWidth: 3)
                        shape.inset(by: 1).strokeBorder(Color.white.opacity(0.7), lineWidth: 0.8)
                    }
                    .mask { Corners() }
                }
            }
    }

    /// The top edge, and a short way around each corner.
    private struct Corners: View {
        var body: some View {
            VStack(spacing: 0) {
                Rectangle().frame(height: 12)
                HStack { side(.top); Spacer(minLength: 0); side(.top) }
                Spacer(minLength: 0)
                HStack { side(.bottom); Spacer(minLength: 0); side(.bottom) }
                HStack { foot(.leading); Spacer(minLength: 0); foot(.trailing) }
            }
            .padding(-8)
        }
        private func side(_ from: UnitPoint) -> some View {
            LinearGradient(colors: [.black, .clear], startPoint: from, endPoint: from == .top ? .bottom : .top).frame(width: 18, height: 44)
        }
        private func foot(_ from: UnitPoint) -> some View {
            LinearGradient(colors: [.black, .clear], startPoint: from, endPoint: from == .leading ? .trailing : .leading).frame(width: 60, height: 18)
        }
    }
}

/// A gas burner seen from above. More of its flames are lit as the number goes up.
struct Burner: View {
    let name, value: String
    var note: String?
    let part: Double
    var warn = 2.0
    var alarm = 2.0
    @Environment(\.tube) private var tube

    private var lit: Tube { part >= alarm ? .alarm : part >= warn ? .warn : tube }
    private let sweep = 0.78

    var body: some View {
        VStack(spacing: 5) {
            ZStack {
                ring(1).stroke(Night.soft.opacity(0.17), style: flames)
                let hot = ring((min(1, max(0, part)) * 32).rounded() / 32)
                    .stroke(AngularGradient(colors: [lit.from, lit.to], center: .center, startAngle: .zero, endAngle: .degrees(360 * sweep)), style: flames)
                hot.blur(radius: 6).opacity(0.9)
                hot
            }
            .rotationEffect(.degrees(90 + 360 * (1 - sweep) / 2))
            .padding(5)
            .overlay { Text(value).font(.system(size: 14, weight: .bold)).foregroundStyle(Night.ink).monospacedDigit().minimumScaleFactor(0.8).padding(.horizontal, 9) }
            .overlay(alignment: .bottom) {
                if part >= warn { Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 10)).foregroundStyle(lit.to) }
            }
            .frame(width: 66, height: 66)
            VStack(spacing: 1) {
                Text(name).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Night.ink)
                Text(note ?? " ").font(.system(size: 12)).foregroundStyle(Night.soft).monospacedDigit()
            }
            .minimumScaleFactor(0.96)
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func ring(_ part: Double) -> some Shape { Circle().trim(from: 0, to: sweep * part) }
    private var flames: StrokeStyle { StrokeStyle(lineWidth: 7, dash: [2.6, 2.4]) }
}

struct Burners<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View { HStack(alignment: .top, spacing: 3) { content }.padding(.horizontal, -8) }
}

struct NeonButton: ButtonStyle {
    let color: Color
    /// On top of a picture or a ticket it needs its own ground.
    var solid = false
    var tight = false

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: tight ? 9 : 15)
        configuration.label
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(Night.ink)
            .padding(.horizontal, tight ? 8 : 13).padding(.vertical, 7)
            .background(color.opacity(configuration.isPressed ? 0.45 : 0.22), in: shape)
            .background(solid ? Night.sky.opacity(0.92) : .clear, in: shape)
            .overlay(shape.strokeBorder(color, lineWidth: 1.5))
            .shadow(color: color.opacity(0.6), radius: 7)
            .contentShape(shape)
    }
}

extension View {
    /// The hand that says this can be clicked, for things that do not look like a button.
    func pointing() -> some View {
        onContinuousHover { phase in
            if case .active = phase { NSCursor.pointingHand.set() } else { NSCursor.arrow.set() }
        }
    }
}

/// The counter's edge: black glass with one lit reading for each machine, always on the first screen. A click goes there.
struct Fascia: View {
    @EnvironmentObject var model: PassModel
    let width: CGFloat
    let go: (String) -> Void

    static let height: CGFloat = 52
    static let glass = Color(red: 0.012, green: 0.012, blue: 0.022)
    @State private var over: String?
    static func rows(_ width: CGFloat) -> CGFloat { width < 640 ? 2 : 1 }

    var body: some View {
        let cells = [grill, kitchen, counter, sous]
        VStack(spacing: 0) {
            if Self.rows(width) == 2 { row(Array(cells[..<2])); row(Array(cells[2...])) } else { row(cells) }
        }
        .padding(.horizontal, 24)
        .background {
            ZStack {
                Self.glass
                LinearGradient(colors: [.white.opacity(0.13), .clear], startPoint: .top, endPoint: .init(x: 0.5, y: 0.45))
                Dots()
            }
        }
        .overlay(alignment: .bottom) { Rectangle().fill(Night.soft.opacity(0.3)).frame(height: 1) }
    }

    private struct Cell { let id, name, value: String; let color: Color; let on, warn: Bool }

    private func row(_ cells: [Cell]) -> some View {
        HStack(spacing: 0) {
            ForEach(cells, id: \.id) { cell in
                if cell.id != cells[0].id { Rectangle().fill(Night.soft.opacity(0.4)).frame(width: 1, height: 26) }
                Button { go(cell.id) } label: {
                    HStack(spacing: 9) {
                        if cell.warn { Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 12)).foregroundStyle(Night.yellow) }
                        else { Circle().fill(cell.on ? cell.color : Night.soft.opacity(0.35)).frame(width: 8, height: 8).shadow(color: cell.on ? cell.color : .clear, radius: 5) }
                        VStack(alignment: .leading, spacing: 1) {
                            Text(cell.name).font(.system(size: 12.5, weight: .medium)).foregroundStyle(Night.soft)
                            Text(cell.value).font(led).foregroundStyle(cell.on || cell.warn ? AnyShapeStyle((cell.warn ? Night.yellow : cell.color).mix(.white, 0.35)) : AnyShapeStyle(Night.soft))
                                .shadow(color: cell.warn ? Night.orange : cell.on ? cell.color : .clear, radius: 7)
                        }
                        Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold))
                            .foregroundStyle(over == cell.id ? Night.ink : Night.soft.opacity(0.7))
                    }
                    .lineLimit(1).minimumScaleFactor(0.75)
                    .padding(.horizontal, 6)
                    .frame(maxWidth: .infinity, minHeight: Self.height)
                    .background(LinearGradient(colors: [.clear, cell.color.opacity(over == cell.id ? 0.28 : 0)], startPoint: .top, endPoint: .bottom))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .onHover { over = $0 ? cell.id : over == cell.id ? nil : over }
                .pointing()
                .help("Go to this station")
            }
        }
    }

    private var led: Font { NSFont(name: "HackNF-Bold", size: 14) == nil ? .system(size: 14, weight: .bold, design: .monospaced) : .custom("HackNF-Bold", fixedSize: 14) }

    /// The grid of lamps behind the lettering.
    private struct Dots: View {
        var body: some View {
            Canvas { draw, size in
                var dots = Path()
                for x in stride(from: 1.5, to: size.width, by: 4) { for y in stride(from: 2.0, to: size.height - 2, by: 4) { dots.addRect(CGRect(x: x, y: y, width: 1, height: 1)) } }
                draw.fill(dots, with: .color(.white.opacity(0.055)))
            }
            .drawingGroup()
        }
    }

    private var grill: Cell {
        let on = model.grill?.state == "on"
        // For half a minute, the strip calls out the job that just ended.
        if let last = model.jobs?.first(where: { !$0.active && $0.stage != "stopped" && Date().timeIntervalSince1970 - ($0.ended ?? 0) < 30 }) {
            return Cell(id: "grill", name: "Grill, \(last.name)", value: last.stage == "done" ? "Order up!" : "Job failed", color: Night.mint, on: true, warn: last.stage != "done")
        }
        let value = model.grill.map { on ? $0.gpu.map { "\(Say.percent($0.busy)) busy" } ?? "On" : $0.state == "off" ? "Off" : "No answer" } ?? "…"
        return Cell(id: "grill", name: on ? "Grill GPU" : "Grill", value: value, color: Night.orange, on: on, warn: (model.grill?.gpu?.heat ?? 0) >= 83 || model.grill?.state == "silent")
    }
    private var kitchen: Cell {
        let guests = model.kitchen?.guests ?? [], up = guests.filter { $0.state == "running" }.count
        let state = model.kitchen?.state
        let value = state == "on" ? "\(up) of \(guests.count) on" : state == nil ? "…" : state == "unset" ? "Not set up" : "Off"
        return Cell(id: "kitchen", name: "Kitchen" + (state == "on" ? ", VMs" : ""), value: value, color: Night.cyan, on: state == "on", warn: state == "on" ? up < guests.count : state == "off" || state == "silent")
    }
    private var counter: Cell {
        let used = model.counter?.disk.used_percent
        return Cell(id: "counter", name: "Counter, disk", value: used.map { "\(Int($0))% full" } ?? "…", color: Night.mint, on: used != nil, warn: (used ?? 0) >= 75)
    }
    private var sous: Cell {
        let top = model.sous?.limits?.max { $0.percent < $1.percent }
        return Cell(id: "sous", name: "Sous" + (top.map { ", \($0.who) \($0.window.lowercased())" } ?? ""), value: top.map { "\(Int($0.percent.rounded()))% used" } ?? (model.sous == nil ? "…" : "Unknown"), color: Night.pink, on: top != nil, warn: (top?.percent ?? 0) >= 80)
    }
}

/// A rubber stamp for how a ticket ended. It comes down hard when that has only just happened.
struct Stamp: View {
    let job: Job
    @State private var down: Bool
    @Environment(\.accessibilityReduceMotion) private var still

    init(job: Job) {
        self.job = job
        _down = State(initialValue: Date().timeIntervalSince1970 - (job.ended ?? 0) > 8)
    }

    var body: some View {
        let (word, ink): (String, Color) = job.stage == "done" ? ("SERVED", Paper.good) : job.stage == "stopped" ? ("86'D", Paper.faint) : ("BURNT", Paper.fault)
        Text(word).font(.system(size: 13, weight: .black)).kerning(1.6)
            .foregroundStyle(ink)
            .padding(.horizontal, 7).padding(.vertical, 2)
            .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(ink, lineWidth: 2))
            .opacity(down || still ? 0.82 : 0)
            .scaleEffect(down || still ? 1 : 2.4)
            .rotationEffect(.degrees(-6))
            .onAppear { withAnimation(.spring(duration: 0.38, bounce: 0.35).delay(0.25)) { down = true } }
            .accessibilityHidden(true)
    }
}
