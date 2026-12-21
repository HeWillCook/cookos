import AppKit
import SwiftUI

enum Ultra {
    static let bg       = Color(red: 0.063, green: 0.067, blue: 0.153) // #101127
    static let surface  = Color(red: 0.106, green: 0.125, blue: 0.251) // #1b2040
    static let raised   = Color(red: 0.188, green: 0.212, blue: 0.353) // #30365a
    static let border   = Color(red: 0.349, green: 0.392, blue: 0.608) // #59649b
    static let ink      = Color(red: 0.890, green: 0.902, blue: 1.000) // #e3e6ff
    static let muted    = Color(red: 0.580, green: 0.608, blue: 0.741) // #949bbd
    static let lavender = Color(red: 0.635, green: 0.675, blue: 1.000) // #a2acff
    static let cyan     = Color(red: 0.627, green: 0.820, blue: 1.000) // #a0d1ff
    static let ok       = Color(red: 0.561, green: 0.773, blue: 1.000) // #8fc5ff
    static let warn     = Color(red: 0.945, green: 0.808, blue: 0.580) // #f1ce94
    static let alert    = Color(red: 1.000, green: 0.573, blue: 0.459) // #ff9275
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
        VStack(alignment: .leading, spacing: 12) {
            header
            passSection
            workspacesSection
            voiceSection
            actionsSection
            Divider().overlay(Ultra.border.opacity(0.35))
            footerSection
        }
        .padding(14)
        .frame(width: 376)
        .fixedSize(horizontal: false, vertical: true)
        .background(Ultra.bg.opacity(0.97), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Ultra.lavender.opacity(0.45), lineWidth: 1))
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 1) {
                Text("CookOS")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Ultra.ink)
                Text("The Counter · Workspace \(model.snapshot.current)")
                    .font(.system(size: 11))
                    .foregroundStyle(Ultra.muted)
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
                        .foregroundStyle(Ultra.cyan)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(Ultra.bg.opacity(0.6), in: RoundedRectangle(cornerRadius: 4))
                }
                .foregroundStyle(Ultra.ink)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(Ultra.surface, in: RoundedRectangle(cornerRadius: 7))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(Ultra.border.opacity(0.55), lineWidth: 1))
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
                    .foregroundStyle(Ultra.lavender)
                Spacer()
                Text("\(model.pass.tmuxCount) tmux \(model.pass.tmuxCount == 1 ? "session" : "sessions")")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(Ultra.muted)
            }

            HStack(spacing: 8) {
                statPill(
                    title: "SSD",
                    value: model.pass.diskSummary,
                    accent: model.pass.diskUsedPct >= 85 ? Ultra.alert : (model.pass.diskUsedPct >= 75 ? Ultra.warn : Ultra.ok)
                )
                statPill(
                    title: "RAM",
                    value: model.pass.memSummary,
                    accent: Ultra.cyan
                )
            }

            if !model.pass.peers.isEmpty {
                VStack(spacing: 4) {
                    ForEach(model.pass.peers.prefix(4)) { peer in
                        HStack(spacing: 6) {
                            Circle()
                                .fill(peer.online ? Ultra.ok : Ultra.muted.opacity(0.5))
                                .frame(width: 6, height: 6)
                            Text(peer.name)
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundStyle(Ultra.ink)
                                .lineLimit(1)
                            Spacer()
                            Text(peer.state)
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(peer.online ? Ultra.cyan : Ultra.muted)
                        }
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(10)
        .background(Ultra.surface, in: RoundedRectangle(cornerRadius: 9))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(Ultra.border.opacity(0.4), lineWidth: 1))
    }

    private func statPill(title: String, value: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(accent)
            Text(value)
                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                .foregroundStyle(Ultra.ink)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(Ultra.bg.opacity(0.55), in: RoundedRectangle(cornerRadius: 6))
    }

    private var workspacesSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("WORKSPACES")
                .font(.system(size: 10, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(Ultra.lavender)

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
                                    .foregroundStyle(isCurrent ? Ultra.bg : Ultra.lavender)
                                    .frame(width: 17, height: 17)
                                    .background(
                                        isCurrent ? Ultra.lavender : Ultra.raised.opacity(0.8),
                                        in: RoundedRectangle(cornerRadius: 4)
                                    )
                                Text(names[n - 1])
                                    .font(.system(size: 10.5, weight: isCurrent ? .semibold : .medium))
                                    .foregroundStyle(isCurrent ? Ultra.ink : Ultra.ink.opacity(0.86))
                                    .lineLimit(1)
                            }
                            Text(apps.isEmpty ? "Empty" : apps.joined(separator: ", "))
                                .font(.system(size: 9.5))
                                .foregroundStyle(apps.isEmpty ? Ultra.muted.opacity(0.6) : Ultra.muted)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(7)
                        .background(
                            isCurrent ? Ultra.raised : Ultra.surface.opacity(0.85),
                            in: RoundedRectangle(cornerRadius: 7)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 7)
                                .stroke(isCurrent ? Ultra.lavender : Ultra.border.opacity(0.32), lineWidth: isCurrent ? 1.3 : 1)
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
                    .foregroundStyle(Ultra.lavender)
                Spacer()
                Button { model.onToggleVoiceFormat?() } label: {
                    Text(model.voiceFormat.label)
                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Ultra.cyan)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Ultra.bg.opacity(0.65), in: RoundedRectangle(cornerRadius: 4))
                }
                .buttonStyle(.plain)
                .help("Toggle WAV / M4A format")

                Button { model.onToggleVoiceClipboardMode?() } label: {
                    Text(model.voiceClipboardMode.label)
                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Ultra.ink)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Ultra.bg.opacity(0.65), in: RoundedRectangle(cornerRadius: 4))
                }
                .buttonStyle(.plain)
                .help("Copy as Audio File (for T3 Code) or File Path (for CLI)")

                Button { model.onOpenVoiceFolder?() } label: {
                    Image(systemName: "folder")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Ultra.muted)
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
                            .foregroundStyle(model.voiceRecording ? Ultra.alert : Ultra.cyan)
                        Text(model.voiceRecording ? "Stop & Copy" : "Record Voice Note")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Ultra.ink)
                        Spacer()
                        Text("Hyper V")
                            .font(.system(size: 9.5, design: .monospaced))
                            .foregroundStyle(Ultra.cyan)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Ultra.bg.opacity(0.6), in: RoundedRectangle(cornerRadius: 4))
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 7)
                    .background(model.voiceRecording ? Ultra.raised : Ultra.surface, in: RoundedRectangle(cornerRadius: 7))
                    .overlay(
                        RoundedRectangle(cornerRadius: 7)
                            .stroke(model.voiceRecording ? Ultra.alert.opacity(0.7) : Ultra.border.opacity(0.4), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }

            if let latest = model.recentVoiceClips.first {
                Button { model.onCopyVoiceClip?(latest) } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "doc.on.clipboard")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(Ultra.muted)
                        Text(latest.filename)
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(Ultra.muted)
                            .lineLimit(1)
                        Spacer()
                        Text(latest.durationText)
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(Ultra.lavender)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4.5)
                    .background(Ultra.bg.opacity(0.45), in: RoundedRectangle(cornerRadius: 6))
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
                .foregroundStyle(Ultra.lavender)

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
                    .foregroundStyle(Ultra.cyan)
                Text(title)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(Ultra.ink)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(Ultra.surface, in: RoundedRectangle(cornerRadius: 7))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(Ultra.border.opacity(0.4), lineWidth: 1))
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
                    .foregroundStyle(Ultra.alert)
            }
            .buttonStyle(.plain)
        }
    }

    private func toggleChip(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(active ? Ultra.bg : Ultra.muted)
                .padding(.horizontal, 7)
                .padding(.vertical, 3.5)
                .background(active ? Ultra.lavender : Ultra.surface, in: RoundedRectangle(cornerRadius: 5))
        }
        .buttonStyle(.plain)
    }
}
