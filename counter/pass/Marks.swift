import AppKit
import SwiftUI

// Who and what. A symbol and its color say whose something is or what kind of thing it is.
// How it is stays with the words and the bars beside them, in the colors of Ink.

/// The colors of symbols and graphs. Checked against the black of the glass, also for color blindness. No two that stand side by side look alike.
enum Hue {
    static let blue = Color(hex: 0x338CED), teal = Color(hex: 0x00A888), pink = Color(hex: 0xE24D8B), violet = Color(hex: 0x9887EF)
    static let ember = Color(hex: 0xE76624), orchid = Color(hex: 0xC0508F), cyan = Color(hex: 0x00A4C4), lime = Color(hex: 0x7F9C14), copper = Color(hex: 0xB07A3A), slate = Color(hex: 0x8A95AB)
}

/// Model makers in graphs, in the order they stack. These stay apart on black, also for color blindness.
enum Makers {
    static let all = ["claude", "openai", "gemini", "deepseek", "other"]
    static func color(_ maker: String) -> Color {
        ["claude": Color(hex: 0xD9693F), "openai": Color(hex: 0x008F72), "gemini": Color(hex: 0x4C9BF5), "deepseek": Color(hex: 0xC453A4)][maker] ?? Hue.slate
    }
    static func name(_ maker: String) -> String { ["claude": "Claude", "openai": "OpenAI", "gemini": "Gemini", "deepseek": "DeepSeek"][maker] ?? "Other" }
}

/// The parts of the page have the palette of CookOS itself, from brand/IDENTITY.md. Counter and Kitchen have their own badge colors from there.
enum Brand {
    static let scarlet = Color(hex: 0xE84438), steel = Color(hex: 0x9BB4CE), cobalt = Color(hex: 0x4F8DFF), frost = Color(hex: 0x68C7E8), violet = Color(hex: 0x9B8AFF)
}

/// A symbol with its color: a logo or a sidebar icon from marks/, or one of Apple's.
struct Sign: Equatable {
    var file: String?
    var symbol = ""
    let color: Color
    /// What it stands for, for the pointer and for VoiceOver.
    var name = ""

    private static var kept: [String: NSImage?] = [:]

    static func load(_ file: String) -> NSImage? {
        if let image = kept[file] { return image }
        let image = Bundle.main.resourceURL.flatMap { NSImage(contentsOf: $0.appendingPathComponent("marks/\(file).svg")) }
        image?.isTemplate = true
        kept[file] = .some(image)
        return image
    }

    /// Whose model it is.
    static func maker(_ name: String?) -> Sign {
        switch name {
        case "claude": Sign(file: "claude", color: Color(hex: 0xD97757), name: "Claude")
        case "openai": Sign(file: "openai", color: Color(hex: 0x10A37F), name: "OpenAI")
        case "gemini": Sign(file: "gemini", color: Color(hex: 0x5B8DEF), name: "Gemini")
        case "deepseek": Sign(file: "deepseek", color: Color(hex: 0xC453A4), name: "DeepSeek")     // Its own blue is too close to Gemini's.
        case "opencode": Sign(file: "opencode", color: Hue.violet, name: "OpenCode")
        default: Sign(symbol: "sparkle", color: Hue.slate)
        }
    }

    /// Whose limit it is, by the name the usage dashboard has for it.
    static func plan(_ who: String) -> Sign {
        let who = who.lowercased()
        return maker(who.contains("claude") ? "claude" : who.contains("codex") || who.contains("gpt") ? "openai" : who.contains("gemini") || who.contains("antigravity") ? "gemini" : who.contains("opencode") ? "opencode" : nil)
    }

    /// The colors a sidebar group can have in T3 Code.
    private static let shades: [String: UInt32] = [
        "red": 0xF87171, "orange": 0xFB923C, "amber": 0xFBBF24, "yellow": 0xFACC15, "lime": 0xA3E635, "green": 0x4ADE80, "emerald": 0x34D399, "teal": 0x2DD4BF, "cyan": 0x22D3EE,
        "sky": 0x38BDF8, "blue": 0x60A5FA, "indigo": 0x818CF8, "violet": 0xA78BFA, "purple": 0xC084FC, "fuchsia": 0xE879F9, "pink": 0xF472B6, "rose": 0xFB7185]

    static func group(_ group: ThreadGroup) -> Sign {
        Sign(file: load(group.icon) == nil ? "folder" : group.icon, color: shades[group.color].map { Color(hex: $0) } ?? Hue.slate, name: group.name)
    }

    /// What kind of work a job is.
    static func kind(_ job: Job) -> Sign { job.sort.sign }

    /// What a matter is about.
    @MainActor static func matter(_ matter: Matter, _ model: PassModel) -> Sign {
        switch matter.go {
        case .agent(let id): return maker(model.all?.every.first { $0.id == id }?.maker)
        case .job(let id): return model.jobs?.first { $0.id == id }.map(kind) ?? Job.Sort.script.sign
        default: break
        }
        if matter.id.hasPrefix("limit ") { return plan(matter.id) }
        if matter.id.hasPrefix("tailnet ") || matter.id.hasPrefix("device ") { return Place.tailnet.sign }
        if case .pull = matter.go { return pull }
        if let symbol = ["battery": "battery.25percent", "memory": "memorychip", "disk": "internaldrive"][matter.id] { return Sign(symbol: symbol, color: Brand.steel, name: "Counter") }
        if matter.id.hasPrefix("grill") { return Sign(symbol: matter.id == "grill disk" ? "internaldrive" : "thermometer.high", color: Hue.ember, name: "Grill") }
        if matter.id.hasPrefix("trouble") { return Sign(symbol: "antenna.radiowaves.left.and.right.slash", color: Hue.slate) }
        if matter.id == "refused" { return Sign(symbol: "hand.raised", color: Hue.slate) }
        return Place.kitchen.sign
    }

    /// GitHub's own colors: green is open, gray is a draft, purple is merged.
    static let pull = Sign(symbol: "arrow.triangle.pull", color: Color(hex: 0x3FB950), name: "Open pull request")
    static let draft = Sign(symbol: "arrow.triangle.pull", color: Color(hex: 0x8B949E), name: "Draft")
    static let merged = Sign(symbol: "arrow.triangle.merge", color: Color(hex: 0xA371F7), name: "Merged")
}

/// The sidebar group of a thread in T3 Code.
struct ThreadGroup: Decodable, Equatable { let name, icon, color: String }

extension Place {
    var sign: Sign {
        switch self {
        case .needs: Sign(symbol: "house.fill", color: Brand.scarlet)
        case .agents: Sign(symbol: "bubble.left.and.text.bubble.right.fill", color: Brand.cobalt)
        case .pulls: Sign(symbol: "arrow.triangle.pull", color: Color(hex: 0x3FB950))
        case .grill: Sign(symbol: "cpu.fill", color: Hue.ember)
        case .kitchen: Sign(symbol: "server.rack", color: Brand.steel)
        case .counter: Sign(symbol: "laptopcomputer", color: Brand.scarlet)
        case .tailnet: Sign(symbol: "point.3.connected.trianglepath.dotted", color: Brand.frost)
        case .sous: Sign(symbol: "gauge.with.dots.needle.67percent", color: Brand.violet)
        }
    }
}

extension Job {
    /// The kinds of work that look different here. What it made says more than the program that made it.
    enum Sort: CaseIterable {
        case film, picture, shape, video, training, sound, script

        var sign: Sign {
            switch self {
            case .film: Sign(symbol: "film.stack", color: Hue.pink, name: "Rendered frames")
            case .picture: Sign(symbol: "photo", color: Hue.blue, name: "Pictures")
            case .shape: Sign(symbol: "cube.transparent", color: Hue.teal, name: "3D model")
            case .video: Sign(symbol: "play.rectangle", color: Hue.violet, name: "Video")
            case .training: Sign(symbol: "brain", color: Hue.lime, name: "Training")
            case .sound: Sign(symbol: "waveform", color: Hue.cyan, name: "Sound")
            case .script: Sign(symbol: "terminal", color: Hue.slate, name: "Script")
            }
        }
        /// "22 renders"
        func many(_ count: Int) -> String {
            let one = ["render", "picture job", "3D model", "video", "training run", "sound", "script"][Self.allCases.firstIndex(of: self)!]
            return "\(count) \(one)\(count == 1 ? "" : "s")"
        }
    }

    var sort: Sort {
        if curve != nil || loss != nil { return .training }
        switch ((made?.components(separatedBy: " and ")[0] ?? result ?? "") as NSString).pathExtension.lowercased() {
        case "safetensors", "pt", "pth", "onnx", "gguf", "ckpt": return .training
        case "glb", "gltf", "obj", "fbx", "usdz", "stl", "blend": return .shape
        case "wav", "mp3", "m4a", "flac": return .sound
        case "mp4", "mov", "webm", "mkv", "gif": return .video
        case "png", "jpg", "jpeg", "webp", "tif", "tiff": return kind == "render" ? .film : .picture
        default: return kind == "render" ? .film : kind == "video" ? .video : made?.contains("picture") == true ? .picture : .script
        }
    }
}

/// A symbol by itself, in a line of text.
struct Glyph: View {
    let sign: Sign
    var size: CGFloat = 13

    var body: some View {
        Group {
            if let file = sign.file, let image = Sign.load(file) {
                Image(nsImage: image).resizable().renderingMode(.template).interpolation(.high).aspectRatio(contentMode: .fit)
            } else {
                Image(systemName: sign.symbol).font(.system(size: size * 0.92, weight: .semibold))
            }
        }
        .foregroundStyle(sign.file == "gemini" ? AnyShapeStyle(LinearGradient(colors: [Color(hex: 0x4C8DF6), Color(hex: 0x9B72E8), Color(hex: 0xE0708A)], startPoint: .bottomLeading, endPoint: .topTrailing)) : AnyShapeStyle(sign.color))
        .frame(width: size, height: size)
        .help(sign.name)
        .accessibilityLabel(sign.name).accessibilityHidden(sign.name.isEmpty)
    }
}

/// A symbol as a small lit key, at the start of a row or beside a name.
struct Key: View {
    let sign: Sign
    var size: CGFloat = 28
    /// What it stands for works right now.
    var lit = false

    var body: some View {
        Glyph(sign: sign, size: size * 0.58)
            .frame(width: size, height: size)
            .background(LinearGradient(colors: [sign.color.opacity(lit ? 0.55 : 0.30), sign.color.opacity(lit ? 0.24 : 0.13)], startPoint: .top, endPoint: .bottom))
            .clipShape(RoundedRectangle(cornerRadius: 3))
            .overlay { RoundedRectangle(cornerRadius: 3).strokeBorder(sign.color.opacity(lit ? 1 : 0.55), lineWidth: 1) }
            .shadow(color: sign.color.opacity(lit ? 0.6 : 0), radius: 5)
    }
}

/// Which sidebar group a thread is in.
struct Belongs: View {
    let group: ThreadGroup?
    var body: some View {
        if let group { HStack(spacing: 4) { Glyph(sign: .group(group), size: 12); Text(group.name).font(Face.small).foregroundStyle(Ink.soft) }.accessibilityElement(children: .combine) }
    }
}

/// The agent a job came from: its model, its group and its name.
struct Sender: View {
    let job: Job
    var lead = "Sent by"
    var body: some View {
        if job.by != nil || job.machine != nil {
            HStack(spacing: 5) {
                if let by = job.by {
                    Text(lead)
                    if let maker = job.maker { Glyph(sign: .maker(maker), size: 13) }
                    Text(by).foregroundStyle(Ink.ink)
                    if let group = job.group { Glyph(sign: .group(group), size: 12) }
                }
                if job.machine != nil { Host(machine: job.machine) }
            }
        }
    }
}
