import AppKit
import SwiftUI

// The parts every plate is made of. The metal, chips and screws are pictures (art/cut.py says how they were made).
// Everything that has to fit the window is drawn here.

enum Ink {
    static let back  = Color(hex: 0x04060C)
    static let ink   = Color(hex: 0xF0F3F8)
    static let soft  = Color(hex: 0xB1BDCE)
    static let line  = Color(hex: 0x1F2632)
    static let track = Color(hex: 0x262D3C)
    static let card  = Color(hex: 0x0D111A)
    static let rim   = Color(hex: 0x2B303A)
    // Each color means one thing, everywhere.
    static let calm  = Color(hex: 0x7EA6FF)     // A reading, or something to click.
    static let work  = Color(hex: 0xFF6A3D)     // Running now.
    static let look  = Color(hex: 0xFFBD45)     // Needs a look.
    static let fail  = Color(hex: 0xFF6F6F)
    static let good  = Color(hex: 0x63D3A0)
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }
}

/// Archivo, one file with every weight and width in it. Numbers always line up.
enum Face {
    static let text  = make(13, 450), strong = make(13, 620), small = make(12, 450), smallStrong = make(12, 600)
    static let title = make(15, 600, 112), name = make(15, 600, 114), card = make(14, 600, 112), big = make(24, 600, 114)
    static let code  = Font.system(size: 12, design: .monospaced)

    private static let file: CTFontDescriptor? = {
        let url = (Bundle.main.resourceURL ?? Bundle.main.bundleURL).appendingPathComponent("fonts/Archivo.ttf")
        return (CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor])?.first
    }()

    static func make(_ size: CGFloat, _ weight: CGFloat, _ width: CGFloat = 100) -> Font {
        guard let file else { return .system(size: size, weight: weight > 550 ? .semibold : .regular).monospacedDigit() }
        let axes: [Int: CGFloat] = [0x77676874: weight, 0x77647468: width]          // wght, wdth
        let numbers = [[kCTFontFeatureTypeIdentifierKey: kNumberSpacingType, kCTFontFeatureSelectorIdentifierKey: kMonospacedNumbersSelector]]
        let more = [kCTFontVariationAttribute: axes, kCTFontFeatureSettingsAttribute: numbers] as CFDictionary
        return Font(CTFontCreateWithFontDescriptor(CTFontDescriptorCreateCopyWithAttributes(file, more), size, nil))
    }
}

struct Art: View {
    let name: String
    private static var kept: [String: NSImage] = [:]

    static func load(_ name: String) -> NSImage {
        if let image = kept[name] { return image }
        let made = Bundle.main.resourceURL.flatMap { NSImage(contentsOf: $0.appendingPathComponent("art/\(name).jpg")) } ?? NSImage()
        kept[name] = made
        return made
    }

    var body: some View { Image(nsImage: Self.load(name)).resizable().interpolation(.high) }
}

// MARK: Plates

/// One sheet of brushed metal with a lit edge, screwed to the rack.
struct Plate<Content: View>: View {
    var left = true, right = true
    /// The window's own buttons sit where the first screw would be.
    var buttons = false
    /// Which part of the sheet it was cut from, so no two plates have the same grain.
    var cut: CGFloat = 0
    /// The color of its part. The metal takes a little of it and the top edge all of it, both more so the harder it works.
    var lit: Lit?
    @Environment(\.accessibilityReduceMotion) private var still
    @ViewBuilder let content: Content

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background {
                GeometryReader { box in
                    let wide = max(1280, box.size.width) * 1.15
                    Art(name: "metal").frame(width: wide, height: max(400, box.size.height)).offset(x: -cut * wide * 0.025)
                }
                .overlay {
                    if let lit {
                        lit.hue.opacity(lit.tint + (0.22 - lit.tint) * lit.glow).blendMode(.color)
                        // The lit edge shines on the metal below it.
                        LinearGradient(colors: [lit.hue.opacity(0.12 * lit.glow), .clear], startPoint: .top, endPoint: .bottom).frame(height: 110).frame(maxHeight: .infinity, alignment: .top)
                    }
                }
                // It changes at once. A fade would draw the whole plate again for every frame, at nearly every reading.
                .clipped()
                .allowsHitTesting(false)    // Clipping hides what hangs over the next plate, but it would still take that plate's clicks.
                .accessibilityHidden(true)
            }
            .overlay {
                ZStack {
                    Rectangle().strokeBorder(Color.black.opacity(0.7), lineWidth: 2)
                    Rectangle().strokeBorder(LinearGradient(colors: [Color(hex: 0x66718A), Color(hex: 0x39435A)], startPoint: .top, endPoint: .bottom), lineWidth: 1)
                    if let lit {
                        Rectangle().fill(lit.hue.opacity(0.55 + 0.45 * lit.glow)).frame(height: 2)
                            .shadow(color: lit.hue.opacity(lit.glow), radius: 5)
                            .overlay { if lit.moving, !still { Sweep(color: lit.hue, time: 5 - 2 * (lit.glow * 4).rounded() / 4) } }
                            .frame(maxHeight: .infinity, alignment: .top)
                    }
                    if left { screws(.leading, 0) }
                    if right { screws(.trailing, 2) }
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
    }

    private func screws(_ side: HorizontalAlignment, _ first: Int) -> some View {
        VStack {
            screw(first).opacity(buttons && first == 0 ? 0 : 1)
            Spacer(minLength: 0)
            screw(first + 1)
        }
        .padding(.vertical, 8).padding(.horizontal, 5)
        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: side, vertical: .center))
    }

    private func screw(_ turn: Int) -> some View {
        Art(name: "screw-\(turn)").frame(width: 10, height: 10).clipShape(Circle()).shadow(color: .black, radius: 1.5, y: 0.5).opacity(0.85)
    }
}

/// A dark pane set into a plate. Everything that moves is behind one of these.
struct Glass: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(LinearGradient(colors: [Color(hex: 0x0C1018), Color(hex: 0x06090F)], startPoint: .top, endPoint: .bottom), ignoresSafeAreaEdges: [])       // Or it grows into the title bar.
            .overlay { Rectangle().strokeBorder(Ink.rim, lineWidth: 1).allowsHitTesting(false) }
            .padding(1)
            .background(.black, ignoresSafeAreaEdges: [])
    }
}

/// A shallow tray in a plate, for what a machine finished last.
struct Slot: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(LinearGradient(colors: [Color(hex: 0x15181F), Color(hex: 0x1D2027)], startPoint: .top, endPoint: .bottom), ignoresSafeAreaEdges: [])       // Or it grows into the title bar.
            .overlay { Rectangle().strokeBorder(Ink.rim, lineWidth: 1).allowsHitTesting(false) }
            .padding(1)
            .background(.black, ignoresSafeAreaEdges: [])
    }
}

extension View {
    func glass() -> some View { modifier(Glass()) }
    func slot() -> some View { modifier(Slot()) }
    /// The hand that says this can be clicked, for things that do not look like a button.
    func pointing() -> some View {
        onContinuousHover { phase in
            if case .active = phase { NSCursor.pointingHand.set() } else { NSCursor.arrow.set() }
        }
    }
}

/// The processor of a real computer. Its frame is lit in the color of what is wrong with it, or else of what it does.
struct Chip: View {
    let name: String
    let color: Color?
    var glow = 0.0

    var body: some View {
        Art(name: name)
            .opacity(color == nil ? 0.65 : 1)
            .padding(2)
            .frame(width: 56, height: 56)
            .background(.black)
            .overlay { Rectangle().strokeBorder(color ?? Ink.rim, lineWidth: 2) }
            .shadow(color: (color ?? .clear).opacity(0.5 + 0.4 * glow), radius: 5 + 9 * glow)
            .accessibilityHidden(true)
    }
}

/// The left end of a plate: which machine it is and how it is.
struct Machine<More: View>: View {
    let name, chip: String
    let about: [String]
    let state: String
    let color: Color?
    /// What is wrong with it. Whether it takes work is another question, so both have their own words.
    var health: [Matter] = []
    var glow = 0.0
    @ViewBuilder let more: More

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 10) {
                Chip(name: chip, color: health.first?.color ?? color, glow: glow)
                VStack(alignment: .leading, spacing: 1) {
                    Text(name).font(Face.name).foregroundStyle(Ink.ink)
                    ForEach(about, id: \.self) { Text($0).font(Face.small).foregroundStyle(Ink.soft).lineLimit(1).minimumScaleFactor(0.9) }
                    VStack(alignment: .leading, spacing: 1) {
                        if !state.isEmpty { Text(state).foregroundStyle(color ?? Ink.soft).lineLimit(2) }
                        if let worst = health.first { Text(worst.short).foregroundStyle(worst.color).lineLimit(2).help("\(worst.title). \(worst.note)") }
                    }
                    .font(Face.strong).fixedSize(horizontal: false, vertical: true).padding(.top, 2)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
            ForEach(health.dropFirst()) { Text($0.short).font(Face.strong).foregroundStyle($0.color).help("\($0.title). \($0.note)") }
            more
        }
    }
}

// MARK: Readings

struct Bar: View {
    let part: Double
    var color = Ink.calm
    var height: CGFloat = 5

    var body: some View {
        GeometryReader { box in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 1.5).fill(Color.white.opacity(0.14))
                RoundedRectangle(cornerRadius: 1.5).fill(color).frame(width: part <= 0 ? 0 : max(2, box.size.width * min(1, part)))
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// Something that changes slowly: its name, its value and how full it is. Yellow only when it needs a look. Red is for what failed.
struct Meter: View {
    let name, value: String
    let part: Double
    var warn = 2.0
    var sign: Sign?

    var body: some View {
        let color = part >= warn ? Ink.look : sign?.color ?? Ink.calm
        VStack(spacing: 2) {
            HStack(spacing: 7) {
                if let sign { Glyph(sign: sign, size: 13).frame(width: 16) }
                Text(name).foregroundStyle(Ink.soft)
                Spacer(minLength: 0)
                Text(value).font(Face.strong).foregroundStyle(part >= warn ? color : Ink.ink)
            }
            .lineLimit(1)
            Bar(part: part, color: color)
        }
        .font(Face.text)
        .accessibilityElement(children: .combine)
    }
}

struct Fact: View {
    let name, value: String
    var color = Ink.ink
    /// Which of the two stays whole when there is no room for both.
    var keeps = Keeps.name
    enum Keeps { case name, value }
    var sign: Sign?

    var body: some View {
        HStack(spacing: 7) {
            if let sign { Glyph(sign: sign, size: 13).frame(width: 16) }
            Text(name).foregroundStyle(Ink.soft).truncationMode(.middle).layoutPriority(keeps == .name ? 1 : 0)
            Spacer(minLength: 0)
            Text(value).foregroundStyle(color).truncationMode(.tail).layoutPriority(keeps == .value ? 1 : 0)
        }
        .font(Face.small)
        .lineLimit(1)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

struct Note: View {
    let text: String
    var body: some View {
        Text(text).font(Face.small).foregroundStyle(Ink.soft).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: Things to click

/// Words that do something.
struct LinkStyle: ButtonStyle {
    var color = Ink.calm
    var font = Face.smallStrong
    @State private var over = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(font).foregroundStyle(color).underline(over)
            .opacity(configuration.isPressed ? 0.6 : 1)
            .contentShape(Rectangle())
            .onHover { over = $0 }
            .pointing()
    }
}

/// A whole row or card that opens something. It lights up a little under the pointer.
struct RowStyle: ButtonStyle {
    @State private var over = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .background(Color.white.opacity(configuration.isPressed ? 0.10 : over ? 0.055 : 0))
            .onHover { over = $0 }
            .pointing()
    }
}

/// The one thing to press on a plate.
struct KeyStyle: ButtonStyle {
    var color = Ink.calm
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(Face.strong).foregroundStyle(enabled ? color : Ink.soft)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(color.opacity(configuration.isPressed ? 0.25 : 0.10))
            .overlay { Rectangle().strokeBorder(enabled ? color : Ink.rim, lineWidth: 1) }
            .contentShape(Rectangle())
            .pointing()
    }
}

struct CopyButton: View {
    let title, text: String
    @State private var copied = false

    var body: some View {
        Button(copied ? "Copied" : title) {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            copied = true
            Task { try? await Task.sleep(for: .seconds(1.5)); copied = false }
        }
        .buttonStyle(LinkStyle())
    }
}

/// Keep current readings visible while leaving the history available on demand.
struct HistoryToggle: View {
    let title: String
    @Binding var expanded: Bool

    var body: some View {
        Button { expanded.toggle() } label: {
            HStack(spacing: 7) {
                Image(systemName: expanded ? "chevron.down" : "chevron.right").frame(width: 12)
                Text(title)
            }
            .padding(.vertical, 5).contentShape(Rectangle())
        }
        .buttonStyle(LinkStyle(font: Face.strong))
        .accessibilityValue(expanded ? "Expanded" : "Collapsed")
    }
}

struct ConsoleKey: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(Face.smallStrong).foregroundStyle(Ink.calm)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(LinearGradient(colors: [Ink.track, Ink.card], startPoint: .top, endPoint: .bottom))
            .overlay { RoundedRectangle(cornerRadius: 4).strokeBorder(Ink.calm.opacity(configuration.isPressed ? 1 : 0.42)) }
            .clipShape(RoundedRectangle(cornerRadius: 4)).contentShape(Rectangle()).pointing()
    }
}

/// A fraction with a readable value, including when the ring is nearly empty.
struct Dial: View {
    let part: Double
    let value: String
    let color: Color

    var body: some View {
        ZStack {
            Circle().stroke(Ink.track, lineWidth: 5)
            Circle().trim(from: 0, to: min(1, max(0, part))).stroke(color, lineWidth: 5).rotationEffect(.degrees(-90))
            Text(value).font(Face.card).foregroundStyle(Ink.ink).lineLimit(1).minimumScaleFactor(0.75)
        }
        .frame(width: 57, height: 57).padding(4)
    }
}
