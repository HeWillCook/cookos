import AppKit
import SwiftUI

private final class HUDPanel: NSPanel {
    var onEscape: (() -> Void)?
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { onEscape?() }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // Escape
            onEscape?()
        } else {
            super.keyDown(with: event)
        }
    }
}

struct KeyRow: Identifiable {
    let id = UUID()
    let keys: String
    let desc: String
}

struct KeyGroup: Identifiable {
    let id = UUID()
    let title: String
    let subtitle: String
    let rows: [KeyRow]
}

struct ShortcutHUDView: View {
    let onDismiss: () -> Void

    private let groups: [KeyGroup] = [
        KeyGroup(title: "Workspaces", subtitle: "Hold Caps Lock (Hyper)", rows: [
            KeyRow(keys: "1 – 9", desc: "Jump to workspace"),
            KeyRow(keys: "Shift + 1–9", desc: "Move window there"),
            KeyRow(keys: "Space", desc: "Previous workspace"),
            KeyRow(keys: "H / J / K / L", desc: "Focus direction"),
            KeyRow(keys: "F / A", desc: "Expand / tile or stack"),
            KeyRow(keys: "V", desc: "Voice note (Esc to copy)"),
            KeyRow(keys: "/", desc: "Toggle this cheat sheet"),
        ]),
        KeyGroup(title: "Terminal · tmux", subtitle: "Inside Ghostty", rows: [
            KeyRow(keys: "Option + 1–9", desc: "Jump to tmux window 1–9"),
            KeyRow(keys: "Option + P", desc: "Switch project session"),
            KeyRow(keys: "Option + G", desc: "Lazygit repository review"),
            KeyRow(keys: "Option + T", desc: "New tmux window"),
            KeyRow(keys: "Option + D / F", desc: "Split pane / zoom pane"),
            KeyRow(keys: "Ctrl + H/J/K/L", desc: "Move between panes"),
        ]),
        KeyGroup(title: "Shell & Files", subtitle: "zsh + Yazi", rows: [
            KeyRow(keys: "Ctrl + R", desc: "Search command history"),
            KeyRow(keys: "Ctrl + T", desc: "Insert file path"),
            KeyRow(keys: "Option + C", desc: "Jump into folder"),
            KeyRow(keys: "z / zi", desc: "Zoxide frequent jump"),
            KeyRow(keys: "y", desc: "Open Yazi file browser"),
            KeyRow(keys: "c c / c i / c p", desc: "Yazi copy path / image / paste"),
        ]),
        KeyGroup(title: "Neovim & Raycast", subtitle: "Space = Neovim · Option+Space = Raycast", rows: [
            KeyRow(keys: "Space j", desc: "Reveal file tree"),
            KeyRow(keys: "Space sf / sg", desc: "Find files / search text"),
            KeyRow(keys: "Space gs / gp", desc: "Git changes / preview hunk"),
            KeyRow(keys: "Space a / 1–4", desc: "Pin file / jump pin"),
            KeyRow(keys: "cook", desc: "Raycast: all CookOS actions"),
            KeyRow(keys: "cook status", desc: "The Pass health board"),
        ]),
    ]

    private let columns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForgeStripe()
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    ForgeMark(size: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("CookOS · Keyboard Shortcuts")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(Forge.ink)
                        Text("Press Esc or Caps Lock + / to close")
                            .font(.system(size: 11))
                            .foregroundStyle(Forge.muted)
                    }
                    Spacer()
                    Button(action: onDismiss) {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Forge.muted)
                            .frame(width: 24, height: 24)
                            .background(Forge.surface, in: Circle())
                    }
                    .buttonStyle(.plain)
                }

                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(groups) { group in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(group.title.uppercased())
                                    .font(.system(size: 10.5, weight: .bold))
                                    .tracking(0.8)
                                    .foregroundStyle(Forge.steel)
                                Spacer()
                                Text(group.subtitle)
                                    .font(.system(size: 9.5))
                                    .foregroundStyle(Forge.muted)
                            }

                            VStack(spacing: 5) {
                                ForEach(group.rows) { row in
                                    HStack(spacing: 8) {
                                        Text(row.keys)
                                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                            .foregroundStyle(Forge.cyan)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2.5)
                                            .background(Forge.bg.opacity(0.85), in: RoundedRectangle(cornerRadius: 5))
                                            .overlay(RoundedRectangle(cornerRadius: 5).stroke(Forge.border, lineWidth: 1))
                                        Text(row.desc)
                                            .font(.system(size: 11.5))
                                            .foregroundStyle(Forge.ink)
                                        Spacer(minLength: 0)
                                    }
                                }
                            }
                        }
                        .padding(12)
                        .background(Forge.surface.opacity(0.95), in: RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Forge.border, lineWidth: 1))
                    }
                }
            }
            .padding(18)
        }
        .frame(width: 720)
        .fixedSize(horizontal: false, vertical: true)
        .background(Forge.bg.opacity(0.97), in: RoundedRectangle(cornerRadius: 14))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Forge.border, lineWidth: 1.2))
        .shadow(color: Color.black.opacity(0.55), radius: 28, y: 12)
        .preferredColorScheme(.dark)
    }
}

final class ShortcutHUD {
    private let panel: HUDPanel
    private var clickMonitor: Any?

    init() {
        panel = HUDPanel(
            contentRect: NSRect(x: 0, y: 0, width: 720, height: 460),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.hidesOnDeactivate = false
        panel.onEscape = { [weak self] in self?.hide() }

        let host = NSHostingController(rootView: ShortcutHUDView { [weak self] in self?.hide() })
        host.view.wantsLayer = true
        host.view.layer?.backgroundColor = NSColor.clear.cgColor
        panel.contentViewController = host

        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            Unmanaged.passUnretained(self).toOpaque(),
            { _, pointer, _, _, _ in
                guard let pointer else { return }
                DispatchQueue.main.async {
                    Unmanaged<ShortcutHUD>.fromOpaque(pointer).takeUnretainedValue().toggle()
                }
            },
            "local.cookos.hud" as CFString,
            nil,
            .deliverImmediately
        )
    }

    func toggle() {
        if panel.isVisible {
            hide()
        } else {
            show()
        }
    }

    func show() {
        panel.contentViewController?.view.layoutSubtreeIfNeeded()
        if let fitting = panel.contentViewController?.view.fittingSize, fitting.width > 0, fitting.height > 0 {
            panel.setContentSize(fitting)
        }
        if let screen = NSScreen.main ?? NSScreen.screens.first {
            let f = screen.visibleFrame
            let size = panel.frame.size
            let origin = NSPoint(
                x: f.midX - size.width / 2,
                y: f.midY - size.height / 2 + 24
            )
            panel.setFrameOrigin(origin)
        }
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        if clickMonitor == nil {
            clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
                self?.hide()
            }
        }
    }

    func hide() {
        panel.orderOut(nil)
        if let monitor = clickMonitor {
            NSEvent.removeMonitor(monitor)
            clickMonitor = nil
        }
    }
}
