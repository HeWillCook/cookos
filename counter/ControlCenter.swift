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

struct ForgeStripe: View {
    var body: some View {
        GeometryReader { geo in
            HStack(spacing: 0) {
                Forge.scarlet.frame(width: geo.size.width * 0.24)
                Forge.steel.frame(width: geo.size.width * 0.34)
                Forge.cobalt.frame(width: geo.size.width * 0.18)
                Forge.cyan.frame(width: geo.size.width * 0.13)
                Forge.violet.frame(width: geo.size.width * 0.11)
            }
        }
        .frame(height: 3)
    }
}

struct ForgeMark: View {
    var size: CGFloat = 24
    var body: some View {
        Canvas { ctx, s in
            let sc = s.width / 64.0
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * sc, y: y * sc) }
            func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> Path {
                Path(roundedRect: CGRect(x: x * sc, y: y * sc, width: w * sc, height: h * sc), cornerRadius: r * sc)
            }
            ctx.fill(rect(0, 0, 64, 64, 14), with: .color(Forge.surface))

            // Chef toque dome
            var dome = Path()
            dome.addEllipse(in: CGRect(x: 10 * sc, y: 15.5 * sc, width: 17 * sc, height: 17 * sc))
            dome.addEllipse(in: CGRect(x: 22 * sc, y: 11 * sc, width: 20 * sc, height: 20 * sc))
            dome.addEllipse(in: CGRect(x: 37 * sc, y: 15.5 * sc, width: 17 * sc, height: 17 * sc))
            dome.addRect(CGRect(x: 13 * sc, y: 24 * sc, width: 38 * sc, height: 16.2 * sc))
            ctx.fill(dome, with: .color(Forge.ink))

            // Crown pleat notches
            var pleats = Path()
            pleats.move(to: pt(23.2, 15.2)); pleats.addLine(to: pt(24.2, 20.0))
            pleats.move(to: pt(40.8, 15.2)); pleats.addLine(to: pt(39.8, 20.0))
            ctx.stroke(pleats, with: .color(Forge.surface), style: StrokeStyle(lineWidth: 2.1 * sc, lineCap: .round))

            // Sharp W cutout
            var wPath = Path()
            wPath.move(to: pt(17.2, 24.0))
            wPath.addLine(to: pt(20.6, 35.8))
            wPath.addLine(to: pt(24.7, 27.3))
            wPath.addLine(to: pt(28.8, 35.8))
            wPath.addLine(to: pt(32.2, 24.0))
            ctx.stroke(wPath, with: .color(Forge.surface), style: StrokeStyle(lineWidth: 3.3 * sc, lineCap: .square, lineJoin: .bevel))

            // Sharp C cutout
            var cPath = Path()
            cPath.addArc(center: pt(42.5, 30.1), radius: 5.8 * sc, startAngle: .degrees(44), endAngle: .degrees(316), clockwise: false)
            ctx.stroke(cPath, with: .color(Forge.surface), style: StrokeStyle(lineWidth: 3.3 * sc, lineCap: .butt))

            // Layered Steel seam + Split Scarlet & Cobalt cuff
            ctx.fill(rect(13, 42.8, 38, 2.4, 1.0), with: .color(Forge.steel))
            ctx.fill(rect(13, 47.2, 27, 5.4, 1.2), with: .color(Forge.scarlet))
            ctx.fill(rect(42.5, 47.2, 8.5, 5.4, 1.2), with: .color(Forge.cobalt))
        }
        .frame(width: size, height: size)
        .overlay(RoundedRectangle(cornerRadius: size * 0.22).stroke(Forge.border, lineWidth: 0.75))
    }
}

struct PeerStatus: Identifiable {
    let id: String
    let name: String
    let os: String
    let state: String
    var online: Bool { state != "offline" }
}

struct PassTelemetry {
    var diskSummary = "Checking…"
    var diskUsedPct: Double = 0
    var memSummary = "Checking…"
    var peers: [PeerStatus] = []
    var tmuxCount = 0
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
                        let size = cols[1], avail = cols[3], cap = cols[4]
                        next.diskSummary = "\(avail) free of \(size) (\(cap))"
                        next.diskUsedPct = Double(cap.replacingOccurrences(of: "%", with: "")) ?? 0
                    }
                }
            }

            if let mp = Self.shell("/usr/bin/memory_pressure", ["-Q"]),
               let line = mp.split(separator: "\n").first(where: { $0.contains("free percentage") }),
               let pct = line.split(separator: ":").last {
                next.memSummary = pct.trimmingCharacters(in: .whitespaces) + " free"
            }

            let tsPath = FileManager.default.isExecutableFile(atPath: "/usr/local/bin/tailscale")
                ? "/usr/local/bin/tailscale"
                : "/opt/homebrew/bin/tailscale"
            if FileManager.default.isExecutableFile(atPath: tsPath),
               let ts = Self.shell(tsPath, ["status"]) {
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
                    next.peers.append(PeerStatus(id: host, name: host, os: os, state: state))
                }
            }

            let tmuxPath = FileManager.default.isExecutableFile(atPath: "/opt/homebrew/bin/tmux")
                ? "/opt/homebrew/bin/tmux"
                : "/usr/local/bin/tmux"
            if FileManager.default.isExecutableFile(atPath: tmuxPath),
               let sessions = Self.shell(tmuxPath, ["list-sessions", "-F", "#{session_name}"]) {
                next.tmuxCount = sessions.split(separator: "\n").count
            }

            DispatchQueue.main.async { [weak self] in
                self?.pass = next
                self?.onLayoutChange?()
            }
        }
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

    private let gridColumns = [
        GridItem(.flexible(), spacing: 6),
        GridItem(.flexible(), spacing: 6),
        GridItem(.flexible(), spacing: 6)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForgeStripe()
            VStack(alignment: .leading, spacing: 12) {
                header
                passSection
                workspacesSection
                voiceSection
                actionsSection
                Divider().overlay(Forge.border.opacity(0.6))
                footerSection
            }
            .padding(14)
        }
        .frame(width: 376)
        .fixedSize(horizontal: false, vertical: true)
        .background(Forge.bg.opacity(0.97), in: RoundedRectangle(cornerRadius: 12))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Forge.border, lineWidth: 1))
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 9) {
            ForgeMark(size: 26)
            VStack(alignment: .leading, spacing: 1) {
                Text("CookOS")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Forge.ink)
                Text("The Counter · Workspace \(model.snapshot.current)")
                    .font(.system(size: 11))
                    .foregroundStyle(Forge.muted)
            }
            Spacer()
            Button {
                model.onClosePopover?()
                model.onShowHUD?()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "keyboard")
                        .font(.system(size: 10, weight: .semibold))
                    Text("Keys")
                        .font(.system(size: 11, weight: .semibold))
                    Text("Hyper /")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(Forge.cyan)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(Forge.bg.opacity(0.75), in: RoundedRectangle(cornerRadius: 4))
                }
                .foregroundStyle(Forge.ink)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(Forge.surface, in: RoundedRectangle(cornerRadius: 7))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(Forge.border, lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
    }

    private var passSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("THE PASS")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(Forge.steel)
                Spacer()
                Text("\(model.pass.tmuxCount) tmux \(model.pass.tmuxCount == 1 ? "session" : "sessions")")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(Forge.muted)
            }

            HStack(spacing: 8) {
                statPill(
                    title: "SSD",
                    value: model.pass.diskSummary,
                    accent: model.pass.diskUsedPct >= 85 ? Forge.scarlet : (model.pass.diskUsedPct >= 75 ? Forge.brass : Forge.cobalt)
                )
                statPill(
                    title: "RAM",
                    value: model.pass.memSummary,
                    accent: Forge.cyan
                )
            }

            if !model.pass.peers.isEmpty {
                VStack(spacing: 4) {
                    ForEach(model.pass.peers.prefix(4)) { peer in
                        HStack(spacing: 6) {
                            Circle()
                                .fill(peer.online ? Forge.cyan : Forge.muted.opacity(0.45))
                                .frame(width: 6, height: 6)
                            Text(peer.name)
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundStyle(Forge.ink)
                                .lineLimit(1)
                            Spacer()
                            Text(peer.state)
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(peer.online ? Forge.cobalt : Forge.muted)
                        }
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(10)
        .background(Forge.surface, in: RoundedRectangle(cornerRadius: 9))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(Forge.border, lineWidth: 1))
    }

    private func statPill(title: String, value: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(accent)
            Text(value)
                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                .foregroundStyle(Forge.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(Forge.bg.opacity(0.75), in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Forge.border.opacity(0.7), lineWidth: 1))
    }

    private var workspacesSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("WORKSPACES")
                .font(.system(size: 10, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(Forge.steel)

            LazyVGrid(columns: gridColumns, spacing: 6) {
                ForEach(1...9, id: \.self) { n in
                    let isCurrent = n == model.snapshot.current
                    let apps = model.snapshot.apps[n]?.sorted() ?? []
                    Button {
                        model.onSelectWorkspace?(n)
                        model.onClosePopover?()
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 4) {
                                Text("\(n)")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundStyle(isCurrent ? Color.white : Forge.steel)
                                    .frame(width: 17, height: 17)
                                    .background(
                                        isCurrent ? Forge.scarlet : Forge.raised,
                                        in: RoundedRectangle(cornerRadius: 4)
                                    )
                                Text(names[n - 1])
                                    .font(.system(size: 10.5, weight: isCurrent ? .semibold : .medium))
                                    .foregroundStyle(isCurrent ? Forge.ink : Forge.ink.opacity(0.86))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }
                            Text(apps.isEmpty ? "Empty" : apps.joined(separator: ", "))
                                .font(.system(size: 9.5))
                                .foregroundStyle(apps.isEmpty ? Forge.muted.opacity(0.6) : Forge.muted)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(7)
                        .background(
                            isCurrent ? Forge.scarlet.opacity(0.14) : Forge.surface,
                            in: RoundedRectangle(cornerRadius: 7)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 7)
                                .stroke(isCurrent ? Forge.scarlet : Forge.border, lineWidth: isCurrent ? 1.25 : 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var voiceSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("VOICE")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(Forge.steel)
                Spacer()
                Button { model.onToggleVoiceFormat?() } label: {
                    Text(model.voiceFormat.label)
                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Forge.cyan)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Forge.bg.opacity(0.75), in: RoundedRectangle(cornerRadius: 4))
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(Forge.border, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .help("Toggle WAV / M4A format")

                Button { model.onToggleVoiceClipboardMode?() } label: {
                    Text(model.voiceClipboardMode.label)
                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Forge.ink)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Forge.bg.opacity(0.75), in: RoundedRectangle(cornerRadius: 4))
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(Forge.border, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .help("Copy as Audio File (for T3 Code) or File Path (for CLI)")

                Button { model.onOpenVoiceFolder?() } label: {
                    Image(systemName: "folder")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Forge.muted)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 2)
                }
                .buttonStyle(.plain)
                .help("Open Voice2File folder")
            }

            HStack(spacing: 6) {
                Button { model.onToggleVoice?() } label: {
                    HStack(spacing: 6) {
                        Image(systemName: model.voiceRecording ? "stop.circle.fill" : "mic.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(model.voiceRecording ? Forge.scarlet : Forge.cobalt)
                        Text(model.voiceRecording ? "Stop & Copy" : "Record Voice Note")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Forge.ink)
                        Spacer()
                        Text("Hyper V")
                            .font(.system(size: 9.5, design: .monospaced))
                            .foregroundStyle(Forge.cyan)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Forge.bg.opacity(0.75), in: RoundedRectangle(cornerRadius: 4))
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 7)
                    .background(model.voiceRecording ? Forge.scarlet.opacity(0.14) : Forge.surface, in: RoundedRectangle(cornerRadius: 7))
                    .overlay(
                        RoundedRectangle(cornerRadius: 7)
                            .stroke(model.voiceRecording ? Forge.scarlet : Forge.border, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }

            if let latest = model.recentVoiceClips.first {
                Button { model.onCopyVoiceClip?(latest) } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "doc.on.clipboard")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(Forge.muted)
                        Text(latest.filename)
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(Forge.muted)
                            .lineLimit(1)
                        Spacer()
                        Text(latest.durationText)
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(Forge.steel)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4.5)
                    .background(Forge.bg.opacity(0.65), in: RoundedRectangle(cornerRadius: 6))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Forge.border.opacity(0.7), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .help("Click to copy latest recording again")
            }
        }
    }

    private var actionsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("QUICK LAUNCH")
                .font(.system(size: 10, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(Forge.steel)

            HStack(spacing: 6) {
                actionButton("Projects", icon: "terminal") { model.runRaycastScript("cook-project.sh") }
                actionButton("Files", icon: "folder") { model.runRaycastScript("cook-files.sh") }
                actionButton("Git", icon: "arrow.triangle.branch") { model.runRaycastScript("cook-git.sh") }
                actionButton(model.pass.hasDiskMap ? "Disk Map" : "Storage", icon: "internaldrive") { model.openDiskMap() }
            }
        }
    }

    private func actionButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Forge.cobalt)
                Text(title)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(Forge.ink)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(Forge.surface, in: RoundedRectangle(cornerRadius: 7))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(Forge.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var footerSection: some View {
        HStack(spacing: 8) {
            toggleChip("Compact", active: model.compact) { model.onToggleCompact?() }
            toggleChip("Mono", active: model.monochrome) { model.onToggleMonochrome?() }
            if model.hasOutline {
                toggleChip("Outline", active: model.outlineEnabled) { model.onToggleOutline?() }
            }
            Spacer()
            Button {
                model.onQuit?()
            } label: {
                Text("Quit")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(Forge.scarlet)
            }
            .buttonStyle(.plain)
        }
    }

    private func toggleChip(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(active ? Forge.bg : Forge.muted)
                .padding(.horizontal, 7)
                .padding(.vertical, 3.5)
                .background(active ? Forge.cobalt : Forge.surface, in: RoundedRectangle(cornerRadius: 5))
                .overlay(RoundedRectangle(cornerRadius: 5).stroke(active ? Color.clear : Forge.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}
