import AppKit
import SwiftUI

enum Forge {
    static let bg      = Color(red: 0.063, green: 0.071, blue: 0.082) // #101215 Soot
    static let surface = Color(red: 0.094, green: 0.106, blue: 0.125) // #181B20 Carbon
    static let raised  = Color(red: 0.137, green: 0.157, blue: 0.188) // #232830 Raised
    static let border  = Color(red: 0.176, green: 0.204, blue: 0.243) // #2D343E Line
    static let ink     = Color(red: 0.945, green: 0.953, blue: 0.961) // #F1F3F5 Chalk
    static let muted   = Color(red: 0.553, green: 0.592, blue: 0.651) // #8D97A6 Ash
    static let scarlet = Color(red: 0.910, green: 0.267, blue: 0.220) // #E84438 Swiss Scarlet
    static let steel   = Color(red: 0.608, green: 0.706, blue: 0.808) // #9BB4CE Cool Steel
    static let cobalt  = Color(red: 0.310, green: 0.553, blue: 1.000) // #4F8DFF Electric Cobalt
    static let cyan    = Color(red: 0.408, green: 0.780, blue: 0.910) // #68C7E8 Frost Cyan
    static let violet  = Color(red: 0.608, green: 0.541, blue: 1.000) // #9B8AFF Muted Violet
    static let brass   = Color(red: 0.941, green: 0.722, blue: 0.290) // #F0B84A Brass
    static let patina  = Color(red: 0.373, green: 0.761, blue: 0.584) // #5FC295 Patina
}

struct PeerStatus: Identifiable {
    let id: String
    let name: String
    let os: String
    let state: String
    let sometimesOn: Bool
    var online: Bool { state != "offline" }
}

struct PassTelemetry {
    var diskUsedPct: Double = 0
    var diskFree = ""
    var memFree = ""
    var peers: [PeerStatus] = []
    var hasDiskMap = FileManager.default.fileExists(atPath: "/Applications/GrandPerspective.app")
}

final class ControlCenterModel: ObservableObject {
    @Published var snapshot: Snapshot
    @Published var pass = PassTelemetry()
    @Published var compact: Bool
    @Published var monochrome: Bool
    @Published var outlineEnabled: Bool
    @Published var voiceRecording = false
    @Published var voiceFormat: VoiceFormat = .wav
    @Published var voiceClipboardMode: VoiceClipboardMode = .audioFile
    @Published var recentVoiceClips: [VoiceClip] = []
    let hasOutline: Bool
    let cookRoot: URL

    var onSelectWorkspace: ((Int) -> Void)?
    var onToggleCompact: (() -> Void)?
    var onToggleMonochrome: (() -> Void)?
    var onToggleOutline: (() -> Void)?
    var onShowHUD: (() -> Void)?
    var onToggleVoice: (() -> Void)?
    var onCopyVoiceClip: ((VoiceClip) -> Void)?
    var onToggleVoiceFormat: (() -> Void)?
    var onToggleVoiceClipboardMode: (() -> Void)?
    var onOpenVoiceFolder: (() -> Void)?
    var onClosePopover: (() -> Void)?
    var onLayoutChange: (() -> Void)?
    var onQuit: (() -> Void)?

    init(snapshot: Snapshot, compact: Bool, monochrome: Bool, outlineEnabled: Bool, hasOutline: Bool, cookRoot: URL) {
        self.snapshot = snapshot
        self.compact = compact
        self.monochrome = monochrome
        self.outlineEnabled = outlineEnabled
        self.hasOutline = hasOutline
        self.cookRoot = cookRoot
    }

    func refreshPass() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            var next = PassTelemetry()
            next.hasDiskMap = FileManager.default.fileExists(atPath: "/Applications/GrandPerspective.app")

            if let df = Self.shell("/bin/df", ["-H", "/System/Volumes/Data"]) {
                let rows = df.split(separator: "\n")
                if rows.count >= 2 {
                    let cols = rows[1].split(whereSeparator: { $0.isWhitespace })
                    if cols.count >= 5 {
                        let avail = cols[3], cap = cols[4]
                        next.diskFree = avail.replacingOccurrences(of: "G", with: " GB").replacingOccurrences(of: "T", with: " TB")
                        next.diskUsedPct = Double(cap.replacingOccurrences(of: "%", with: "")) ?? 0
                    }
                }
            }

            if let mp = Self.shell("/usr/bin/memory_pressure", ["-Q"]),
               let line = mp.split(separator: "\n").first(where: { $0.contains("free percentage") }),
               let pct = line.split(separator: ":").last {
                next.memFree = pct.trimmingCharacters(in: .whitespaces)
            }

            let tsPath = FileManager.default.isExecutableFile(atPath: "/usr/local/bin/tailscale")
                ? "/usr/local/bin/tailscale"
                : "/opt/homebrew/bin/tailscale"
            if FileManager.default.isExecutableFile(atPath: tsPath),
               let ts = Self.shell(tsPath, ["status"]) {
                let sometimes = Self.sometimesOn()
                for raw in ts.split(separator: "\n") {
                    let cols = raw.split(whereSeparator: { $0.isWhitespace })
                    guard cols.count >= 4, cols[0].contains(".") || cols[0].contains(":") else { continue }
                    let host = String(cols[1])
                    let os = String(cols[3])
                    let rest = cols.dropFirst(4).joined(separator: " ")
                    let state: String
                    if rest == "-" { state = "this host" }
                    else if rest.hasPrefix("offline") { state = "offline" }
                    else if rest.hasPrefix("active") { state = "active" }
                    else if rest.hasPrefix("idle") { state = "idle" }
                    else { state = "online" }
                    next.peers.append(PeerStatus(id: host, name: host, os: os, state: state,
                                                 sometimesOn: sometimes.contains(host.lowercased())))
                }
            }

            DispatchQueue.main.async { [weak self] in
                self?.pass = next
                self?.onLayoutChange?()
            }
        }
    }

    /// Machines that may be off. `cook wake` keeps this list.
    private static func sometimesOn() -> Set<String> {
        let file = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".config/cookos/sometimes")
        guard let text = try? String(contentsOf: file, encoding: .utf8) else { return [] }
        return Set(text.split(separator: "\n").compactMap { line -> String? in
            let words = line.prefix { $0 != "#" }.split(whereSeparator: { $0.isWhitespace })
            return words.count == 2 ? words[0].lowercased() : nil
        })
    }

    func runRaycastScript(_ name: String) {
        let script = cookRoot.appendingPathComponent("counter/raycast/\(name)")
        onClosePopover?()
        DispatchQueue.global(qos: .userInitiated).async {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/bin/sh")
            p.arguments = [script.path]
            p.standardOutput = FileHandle.nullDevice
            p.standardError = FileHandle.nullDevice
            try? p.run()
        }
    }

    func openDiskMap() {
        onClosePopover?()
        if FileManager.default.fileExists(atPath: "/Applications/GrandPerspective.app") {
            NSWorkspace.shared.openApplication(
                at: URL(fileURLWithPath: "/Applications/GrandPerspective.app"),
                configuration: NSWorkspace.OpenConfiguration()
            )
        } else {
            runRaycastScript("cook-storage.sh")
        }
    }

    private static func shell(_ path: String, _ args: [String]) -> String? {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return nil }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        guard p.terminationStatus == 0 else { return nil }
        return String(decoding: data, as: UTF8.self)
    }
}

struct ControlCenterView: View {
    @ObservedObject var model: ControlCenterModel
    @State var showOptions = false
    @State private var hovered: Int?

    private let tile = CGSize(width: 112, height: 70)

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            workspaces
            health
            voice
            links
            if showOptions { options }
        }
        .padding(16)
        .frame(width: 388)
        .fixedSize(horizontal: false, vertical: true)
        .background(Forge.bg.opacity(0.98), in: RoundedRectangle(cornerRadius: 14))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Forge.border, lineWidth: 1))
        .preferredColorScheme(.dark)
        .onChange(of: showOptions) { model.onLayoutChange?() }
    }

    private var workspaces: some View {
        VStack(spacing: 11) {
            ForEach(0..<3, id: \.self) { row in
                HStack(spacing: 10) {
                    ForEach(1...3, id: \.self) { column in workspace(row * 3 + column) }
                }
            }
        }
    }

    private func workspace(_ n: Int) -> some View {
        let current = n == model.snapshot.current
        let plan = model.snapshot.plans[n] ?? FloorPlan()
        return Button {
            model.onSelectWorkspace?(n)
            model.onClosePopover?()
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                FloorPlanView(plan: plan, current: current, size: tile)
                    .brightness(hovered == n ? 0.06 : 0)
                HStack(spacing: 5) {
                    Text("\(n)")
                        .monospacedDigit()
                        .foregroundStyle(current ? Forge.ink : Forge.steel)
                    Text(names[n - 1])
                        .foregroundStyle(current || hovered == n ? Forge.ink : Forge.muted)
                }
                .font(.system(size: 11.5, weight: current ? .semibold : .regular))
                .lineLimit(1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { inside in
            if inside { hovered = n } else if hovered == n { hovered = nil }
        }
        .help(plan.isEmpty ? "Empty" : (model.snapshot.apps[n]?.sorted().joined(separator: ", ") ?? ""))
        .accessibilityLabel("Workspace " + model.snapshot.detail(n))
    }

    /// One sentence. Color appears only when something needs attention.
    private var health: some View {
        let pass = model.pass
        let away = pass.peers.filter { !$0.online && !$0.sometimesOn }
        var line = Text("")
        if pass.diskFree.isEmpty {
            line = Text("Checking this Mac…")
        } else {
            let disk = Text("Disk \(pass.diskFree) free")
            line = pass.diskUsedPct >= 85 ? disk.foregroundColor(Forge.scarlet)
                : pass.diskUsedPct >= 75 ? disk.foregroundColor(Forge.brass) : disk
            if !pass.memFree.isEmpty { line = Text("\(line), memory \(pass.memFree) free") }
            if away.count == 1 { line = Text("\(line), \(away[0].name) offline") }
            if away.count > 1 { line = Text("\(line), \(away.count) machines offline") }
        }
        return line
            .font(.system(size: 12))
            .foregroundColor(Forge.muted)
            .lineLimit(1)
            .truncationMode(.tail)
            .help(away.isEmpty ? "" : "Offline: " + away.map(\.name).joined(separator: ", "))
    }

    private var voice: some View {
        VStack(spacing: 6) {
            Button { model.onToggleVoice?() } label: {
                HStack(spacing: 8) {
                    Image(systemName: model.voiceRecording ? "stop.fill" : "mic.fill")
                        .foregroundStyle(model.voiceRecording ? Color.white : Forge.steel)
                    Text(model.voiceRecording ? "Stop and copy" : "Record voice note")
                        .fontWeight(.semibold)
                        .foregroundStyle(model.voiceRecording ? Color.white : Forge.ink)
                    Spacer()
                    Text("Caps Lock V")
                        .font(.system(size: 11))
                        .foregroundStyle(model.voiceRecording ? Color.white : Forge.steel)
                }
                .font(.system(size: 12.5))
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(model.voiceRecording ? Color(red: 0.788, green: 0.216, blue: 0.173) : Forge.raised,
                            in: RoundedRectangle(cornerRadius: 8))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if let latest = model.recentVoiceClips.first, !model.voiceRecording {
                Button { model.onCopyVoiceClip?(latest) } label: {
                    HStack {
                        Text("Copy last note again")
                        Spacer()
                        Text(latest.durationText).monospacedDigit()
                    }
                    .font(.system(size: 11.5))
                    .foregroundStyle(Forge.muted)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 2)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(latest.filename)
            }
        }
    }

    private var links: some View {
        HStack {
            link("Projects") { model.runRaycastScript("cook-project.sh") }
            Spacer()
            link("Files") { model.runRaycastScript("cook-files.sh") }
            Spacer()
            link("Git") { model.runRaycastScript("cook-git.sh") }
            Spacer()
            link(model.pass.hasDiskMap ? "Disk map" : "Storage") { model.openDiskMap() }
            Spacer()
            link("Shortcuts") {
                model.onClosePopover?()
                model.onShowHUD?()
            }
            Spacer()
            link("Options", on: showOptions) { showOptions.toggle() }
        }
    }

    private func link(_ title: String, on: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: on ? .semibold : .medium))
                .foregroundStyle(on ? Forge.ink : Forge.steel)
                .padding(.vertical, 2)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var options: some View {
        VStack(alignment: .leading, spacing: 9) {
            Rectangle().fill(Forge.border).frame(height: 1)
            option("Menu bar shows only the current workspace", on: model.compact) { model.onToggleCompact?() }
            option("Menu bar in one color", on: model.monochrome) { model.onToggleMonochrome?() }
            if model.hasOutline {
                option("Outline the active terminal pane", on: model.outlineEnabled) { model.onToggleOutline?() }
            }
            choice("Voice notes save as", model.voiceFormat.label) { model.onToggleVoiceFormat?() }
                .help("Switch between WAV and M4A")
            choice("Voice notes copy the", model.voiceClipboardMode.label) { model.onToggleVoiceClipboardMode?() }
                .help("File for T3 Code, or its path for the terminal")
            HStack {
                link("Open recordings") { model.onOpenVoiceFolder?() }
                Spacer()
                Button { model.onQuit?() } label: {
                    Text("Quit")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Forge.scarlet)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func option(_ title: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).foregroundStyle(Forge.ink)
                Spacer()
                Capsule()
                    .fill(on ? Forge.cobalt : Forge.raised)
                    .frame(width: 28, height: 16)
                    .overlay(alignment: on ? .trailing : .leading) {
                        Circle().fill(Color.white).padding(2)
                    }
            }
            .font(.system(size: 12))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(on ? "On" : "Off")
    }

    private func choice(_ title: String, _ value: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).foregroundStyle(Forge.ink)
                Spacer()
                Text(value).fontWeight(.medium).foregroundStyle(Forge.steel)
            }
            .font(.system(size: 12))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
