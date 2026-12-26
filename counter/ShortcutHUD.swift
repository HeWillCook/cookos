import AppKit
import SwiftUI

// MARK: Shortcuts

/// What a key does while a layer is held: a word for the keycap and a full sentence.
struct Shortcut {
    let short: String
    let full: String
    init(_ short: String, _ full: String) {
        self.short = short
        self.full = full
    }
}

struct KeyLayer: Identifiable {
    let id: String
    let held: Set<String>
    let about: String
    let keys: [String: Shortcut]
}

private func numbered(_ range: ClosedRange<Int>, _ make: (Int) -> Shortcut) -> [String: Shortcut] {
    Dictionary(uniqueKeysWithValues: range.map { (String($0), make($0)) })
}

// Keep these in step with counter/aerospace.toml, tmux/, terminal/nvim and terminal/yazi.
let keyLayers: [KeyLayer] = [
    KeyLayer(id: "Caps Lock", held: ["caps"],
             about: "Works anywhere. Hold Caps Lock, then press a lit key. Tap it alone for Escape.",
             keys: numbered(1...9) { n in
                 Shortcut(["Dev", "Web", "Terminal", "Notes", "School", "Comms", "Research", "Media", "Misc"][n - 1],
                          "Go to workspace \(n), \(names[n - 1])")
             }.merging([
                 "space": Shortcut("last workspace", "Go back to the previous workspace"),
                 "tab": Shortcut("next window", "Focus the next window in this workspace"),
                 "h": Shortcut("left", "Focus the window to the left"),
                 "j": Shortcut("down", "Focus the window below"),
                 "k": Shortcut("up", "Focus the window above"),
                 "l": Shortcut("right", "Focus the window to the right"),
                 "f": Shortcut("expand", "Expand this window, or put it back"),
                 "a": Shortcut("stack", "Switch this workspace between tiles and a stack"),
                 "v": Shortcut("voice", "Record a voice note. Tap Escape to finish and copy it"),
                 "/": Shortcut("this", "Open or close this keyboard"),
             ]) { a, _ in a }),
    KeyLayer(id: "Caps Lock + Shift", held: ["caps", "lshift", "rshift"],
             about: "Works anywhere. The same keys as Caps Lock, but they move the window instead.",
             keys: numbered(1...9) { n in
                 Shortcut("to \(n)", "Move this window to workspace \(n), \(names[n - 1])")
             }.merging([
                 "h": Shortcut("move left", "Move this window left"),
                 "j": Shortcut("move down", "Move this window down"),
                 "k": Shortcut("move up", "Move this window up"),
                 "l": Shortcut("move right", "Move this window right"),
             ]) { a, _ in a }),
    KeyLayer(id: "Option", held: ["lopt", "ropt"],
             about: "For tmux, inside Ghostty. Option + Space opens Raycast anywhere.",
             keys: numbered(1...9) { n in
                 Shortcut("win \(n)", "Go to tmux window \(n)")
             }.merging([
                 "p": Shortcut("project", "Open Project & Pantry TUI (^E nvim · ^S Stove · ^X kill · ^N new · ^A Pantry)"),
                 "s": Shortcut("Stove", "Sync this project to Stove and open a clean window there"),
                 "g": Shortcut("Lazygit", "Review this repository in Lazygit"),
                 "t": Shortcut("new", "Open a new tmux window here"),
                 "d": Shortcut("split", "Split side by side. Add Shift to split top and bottom"),
                 "f": Shortcut("zoom", "Zoom this pane, or put it back"),
                 "c": Shortcut("folder", "Jump to a folder, at the shell prompt"),
                 "left": Shortcut("prev", "Previous tmux window"),
                 "right": Shortcut("next", "Next tmux window"),
                 "space": Shortcut("Raycast", "Open Raycast. Type cook to see every CookOS action"),
             ]) { a, _ in a }),
    KeyLayer(id: "Control", held: ["ctrl"],
             about: "For panes and the shell, inside Ghostty.",
             keys: [
                 "h": Shortcut("left", "Focus the pane to the left"),
                 "j": Shortcut("down", "Focus the pane below"),
                 "k": Shortcut("up", "Focus the pane above"),
                 "l": Shortcut("right", "Focus the pane to the right"),
                 "r": Shortcut("history", "Search your command history"),
                 "t": Shortcut("file", "Find a file and insert its path"),
                 "/": Shortcut("preview", "Show or hide the preview while searching files"),
                 "a": Shortcut("then…", "The tmux prefix. Press it, let go, then press one more key"),
             ]),
    KeyLayer(id: "tmux: Control A", held: ["ctrl", "a"],
             about: "For tmux. Press Control + A, let go, then press a lit key.",
             keys: numbered(1...9) { n in
                 Shortcut("win \(n)", "Go to tmux window \(n)")
             }.merging([
                 "c": Shortcut("new", "Open a new tmux window here"),
                 "\\": Shortcut("split", "Split side by side, using Shift + \\"),
                 "-": Shortcut("split", "Split top and bottom"),
                 "h": Shortcut("left", "Focus the pane to the left. Add Shift to resize"),
                 "j": Shortcut("down", "Focus the pane below. Add Shift to resize"),
                 "k": Shortcut("up", "Focus the pane above. Add Shift to resize"),
                 "l": Shortcut("right", "Focus the pane to the right. Add Shift to resize"),
                 "z": Shortcut("zoom", "Zoom this pane, or put it back"),
                 "x": Shortcut("close", "Close this pane, after asking"),
                 "n": Shortcut("next", "Next tmux window"),
                 "p": Shortcut("prev", "Previous tmux window"),
                 "w": Shortcut("windows", "Pick from every window"),
                 "s": Shortcut("sessions", "Pick from every session"),
                 "d": Shortcut("detach", "Leave tmux running and step out"),
                 "r": Shortcut("reload", "Reload the tmux settings"),
                 ",": Shortcut("rename", "Rename this window"),
                 "return": Shortcut("copy mode", "Scroll and copy. Press V to select and Y to copy"),
             ]) { a, _ in a }),
    KeyLayer(id: "Neovim: Space", held: ["space"],
             about: "For Neovim, in normal mode. Press Space, let go, then press a lit key.",
             keys: numbered(1...4) { n in
                 Shortcut("pin \(n)", "Go to pinned file \(n)")
             }.merging([
                 "j": Shortcut("tree", "Show this file in the file tree"),
                 "a": Shortcut("pin", "Pin this file"),
                 "e": Shortcut("pins", "Edit your pinned files"),
                 "b": Shortcut("break", "Add or remove a breakpoint"),
                 "s": Shortcut("search…", "Then F files, G text, W this word, D problems"),
                 "g": Shortcut("git…", "Then S changed files, P preview a change, D full diff"),
                 "c": Shortcut("code…", "Then F format, R rename, A fix, B build C#"),
                 "d": Shortcut("debug…", "Then C start, I into, O over, U panels, Q stop"),
                 "space": Shortcut("open files", "Press Space twice to pick from the open files"),
             ]) { a, _ in a }),
    KeyLayer(id: "Yazi: C", held: ["c"],
             about: "For Yazi, the file browser. Press C, let go, then press a lit key.",
             keys: [
                 "c": Shortcut("path", "Press C twice to copy the file’s path"),
                 "y": Shortcut("files", "Copy the files, ready to paste in Finder or a chat"),
                 "i": Shortcut("image", "Copy the picture itself"),
                 "p": Shortcut("paste", "Paste files or a picture from the Mac into this folder"),
             ]),
]

// MARK: The keyboard

/// One key of a US MacBook Air. Widths are in key units; every row adds up to 14.5.
struct Keycap: Identifiable {
    enum Legend {
        case letter(String)
        case pair(String, String)
        case word(String, symbol: String?, trailing: Bool)
        case icon(String, String)
        case blank
    }
    let id: String
    let code: UInt16?
    let width: CGFloat
    let legend: Legend
}

private let keyRows: [[Keycap]] = {
    func letters(_ keys: [(String, UInt16)]) -> [Keycap] {
        keys.map { Keycap(id: $0.0, code: $0.1, width: 1, legend: .letter($0.0.uppercased())) }
    }
    func pairs(_ keys: [(String, String, UInt16)]) -> [Keycap] {
        keys.map { Keycap(id: $0.0, code: $0.2, width: 1, legend: .pair($0.1, $0.0)) }
    }
    func word(_ id: String, _ code: UInt16, _ width: CGFloat, _ text: String,
              symbol: String? = nil, trailing: Bool = false) -> Keycap {
        Keycap(id: id, code: code, width: width, legend: .word(text, symbol: symbol, trailing: trailing))
    }
    let functions: [(String, UInt16)] = [
        ("sun.min", 122), ("sun.max", 120), ("rectangle.3.group", 99), ("magnifyingglass", 118),
        ("mic", 96), ("moon", 97), ("backward", 98), ("playpause", 100), ("forward", 101),
        ("speaker", 109), ("speaker.wave.1", 103), ("speaker.wave.3", 111),
    ]
    return [
        [word("esc", 53, 1.5, "esc")]
            + functions.enumerated().map { i, f in
                Keycap(id: "f\(i + 1)", code: f.1, width: 1, legend: .icon(f.0, "F\(i + 1)"))
            }
            + [Keycap(id: "touch", code: nil, width: 1, legend: .blank)],
        pairs([("`", "~", 50), ("1", "!", 18), ("2", "@", 19), ("3", "#", 20), ("4", "$", 21), ("5", "%", 23),
               ("6", "^", 22), ("7", "&", 26), ("8", "*", 28), ("9", "(", 25), ("0", ")", 29), ("-", "_", 27), ("=", "+", 24)])
            + [word("delete", 51, 1.5, "delete", trailing: true)],
        [word("tab", 48, 1.5, "tab")]
            + letters([("q", 12), ("w", 13), ("e", 14), ("r", 15), ("t", 17), ("y", 16), ("u", 32), ("i", 34), ("o", 31), ("p", 35)])
            + pairs([("[", "{", 33), ("]", "}", 30), ("\\", "|", 42)]),
        [word("caps", 57, 1.75, "caps lock")]
            + letters([("a", 0), ("s", 1), ("d", 2), ("f", 3), ("g", 5), ("h", 4), ("j", 38), ("k", 40), ("l", 37)])
            + pairs([(";", ":", 41), ("'", "\"", 39)])
            + [word("return", 36, 1.75, "return", trailing: true)],
        [word("lshift", 56, 2.25, "shift")]
            + letters([("z", 6), ("x", 7), ("c", 8), ("v", 9), ("b", 11), ("n", 45), ("m", 46)])
            + pairs([(",", "<", 43), (".", ">", 47), ("/", "?", 44)])
            + [word("rshift", 60, 2.25, "shift", trailing: true)],
        [word("fn", 63, 1, "fn", symbol: "globe"), word("ctrl", 59, 1, "control", symbol: "control"),
         word("lopt", 58, 1, "option", symbol: "option"), word("lcmd", 55, 1.25, "command", symbol: "command"),
         Keycap(id: "space", code: 49, width: 5, legend: .blank),
         word("rcmd", 54, 1.25, "command", symbol: "command", trailing: true),
         word("ropt", 61, 1, "option", symbol: "option", trailing: true)],
    ]
}()

private let arrowKeys = [
    Keycap(id: "left", code: 123, width: 1, legend: .icon("arrowtriangle.left.fill", "")),
    Keycap(id: "up", code: 126, width: 1, legend: .icon("arrowtriangle.up.fill", "")),
    Keycap(id: "down", code: 125, width: 1, legend: .icon("arrowtriangle.down.fill", "")),
    Keycap(id: "right", code: 124, width: 1, legend: .icon("arrowtriangle.right.fill", "")),
]

let keyIDs: [UInt16: String] = Dictionary(
    uniqueKeysWithValues: (keyRows.flatMap { $0 } + arrowKeys).compactMap { key in key.code.map { ($0, key.id) } }
)

final class ShortcutHUDModel: ObservableObject {
    @Published var layer = 0
    @Published var hovered: String?
    @Published var pressed: String?
}

struct ShortcutHUDView: View {
    @ObservedObject var model: ShortcutHUDModel
    let onDismiss: () -> Void

    private let unit: CGFloat = 60
    private let gap: CGFloat = 5
    private var layer: KeyLayer { keyLayers[model.layer] }

    private let typed: [(String, String)] = [
        ("z name", "jump to a folder"), ("zi", "pick a folder"), ("y", "browse files"),
        ("cook", "every CookOS command"), ("cook status", "check this Mac"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 4) {
                ForEach(Array(keyLayers.enumerated()), id: \.element.id) { index, item in tab(index, item) }
                Spacer()
                Button(action: onDismiss) {
                    Text("Close").font(.system(size: 12, weight: .medium)).foregroundStyle(Forge.muted)
                        .padding(.vertical, 6).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            explanation
            keyboard
            footer
        }
        .padding(22)
        .fixedSize()
        .background(Forge.bg.opacity(0.98), in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Forge.border, lineWidth: 1))
        .compositingGroup()
        .shadow(color: Color.black.opacity(0.5), radius: 26, y: 12)
        .padding(40)
        .preferredColorScheme(.dark)
    }

    private func tab(_ index: Int, _ item: KeyLayer) -> some View {
        let on = index == model.layer
        return Button { model.layer = index } label: {
            Text(item.id)
                .font(.system(size: 12.5, weight: on ? .semibold : .medium))
                .foregroundStyle(on ? Forge.ink : Forge.muted)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(on ? Forge.raised : Color.clear, in: RoundedRectangle(cornerRadius: 7))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// Describes the key under the pointer or finger, or the layer when there is none.
    private var explanation: some View {
        let key = model.pressed ?? model.hovered
        let shortcut = key.flatMap { layer.keys[$0] }
        return Text(shortcut?.full ?? layer.about)
            .font(.system(size: 15, weight: shortcut == nil ? .regular : .semibold))
            .foregroundStyle(shortcut == nil ? Forge.steel : Forge.ink)
            .lineLimit(1)
            .frame(height: 20, alignment: .leading)
    }

    private var keyboard: some View {
        VStack(alignment: .leading, spacing: gap) {
            ForEach(0..<keyRows.count, id: \.self) { row in
                HStack(spacing: gap) {
                    ForEach(keyRows[row]) { cap($0, width: span($0.width), height: unit - gap) }
                    if row == keyRows.count - 1 { arrows }
                }
            }
        }
        .padding(12)
        .background(Color(red: 0.125, green: 0.141, blue: 0.167), in: RoundedRectangle(cornerRadius: 13))
    }

    private var arrows: some View {
        let half = (unit - gap - 2) / 2
        return HStack(alignment: .bottom, spacing: gap) {
            cap(arrowKeys[0], width: span(1), height: half)
            VStack(spacing: 2) {
                cap(arrowKeys[1], width: span(1), height: half)
                cap(arrowKeys[2], width: span(1), height: half)
            }
            cap(arrowKeys[3], width: span(1), height: half)
        }
        .frame(height: unit - gap, alignment: .bottom)
    }

    private func span(_ units: CGFloat) -> CGFloat { units * unit - gap }

    private func cap(_ key: Keycap, width: CGFloat, height: CGFloat) -> some View {
        let shortcut = layer.keys[key.id]
        let held = layer.held.contains(key.id)
        let active = model.pressed == key.id || (model.hovered == key.id && shortcut != nil)
        let fill = held ? Forge.scarlet
            : shortcut != nil ? Color(red: 0.149, green: 0.208, blue: 0.31)
            : Color(red: 0.047, green: 0.055, blue: 0.067)
        let ink = held ? Forge.bg : shortcut != nil ? Color.white : Color(red: 0.42, green: 0.463, blue: 0.525)
        var edge = HorizontalAlignment.center
        if case .word(_, _, let trailing) = key.legend { edge = trailing ? .trailing : .leading }
        return VStack(alignment: edge, spacing: 2) {
            legend(key, lit: shortcut != nil || held, labeled: shortcut != nil, short: height < 40)
            if let shortcut, height >= 40 {
                Text(shortcut.short)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(held ? Forge.bg : Color(red: 0.784, green: 0.863, blue: 1))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .padding(.bottom, edge == .center ? 0 : 6)
            }
        }
        .foregroundStyle(ink)
        .padding(.horizontal, 5)
        .frame(width: width, height: height)
        .background(fill, in: RoundedRectangle(cornerRadius: 7))
        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(active ? Forge.steel : Color.clear, lineWidth: 1.5))
        .scaleEffect(model.pressed == key.id ? 0.95 : 1)
        .animation(.easeOut(duration: 0.12), value: model.layer)
        .animation(.easeOut(duration: 0.08), value: model.pressed)
        .onHover { inside in
            if inside { model.hovered = key.id } else if model.hovered == key.id { model.hovered = nil }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(shortcut.map { "\(key.id), \($0.full)" } ?? key.id)
        .accessibilityHidden(shortcut == nil)
    }

    @ViewBuilder private func legend(_ key: Keycap, lit: Bool, labeled: Bool, short: Bool) -> some View {
        switch key.legend {
        case .letter(let text):
            Text(text).font(.system(size: 16, weight: lit ? .semibold : .regular))
        case .pair(let upper, let lower):
            if lit {
                Text(lower).font(.system(size: 16, weight: .semibold))
            } else {
                VStack(spacing: 1) {
                    Text(upper).font(.system(size: 12))
                    Text(lower).font(.system(size: 14))
                }
            }
        case .word(let text, let symbol, let trailing):
            VStack(alignment: trailing ? .trailing : .leading, spacing: 0) {
                if let symbol {
                    Image(systemName: symbol).font(.system(size: 11, weight: .medium))
                        .frame(maxWidth: .infinity, alignment: trailing ? .leading : .trailing)
                }
                Spacer(minLength: 0)
                Text(text).font(.system(size: 11, weight: lit ? .semibold : .regular)).lineLimit(1).fixedSize()
                    .frame(maxWidth: .infinity, alignment: trailing ? .trailing : .leading)
            }
            .padding(.top, 6)
            .padding(.bottom, labeled ? 0 : 6)
        case .icon(let symbol, let text):
            VStack(spacing: 5) {
                Image(systemName: symbol).font(.system(size: short ? 8 : 12)).frame(height: short ? 8 : 14)
                if !text.isEmpty { Text(text).font(.system(size: 9)) }
            }
        case .blank:
            EmptyView()
        }
    }

    private var footer: some View {
        HStack(spacing: 18) {
            Text("In the shell, type").foregroundStyle(Forge.muted)
            ForEach(typed, id: \.0) { command, what in
                HStack(spacing: 6) {
                    Text(command).font(.system(size: 12, weight: .medium, design: .monospaced)).foregroundStyle(Forge.ink)
                    Text(what).foregroundStyle(Forge.muted)
                }
            }
        }
        .font(.system(size: 12))
        .lineLimit(1)
    }
}

// MARK: The window

private final class HUDPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

final class ShortcutHUD {
    private let panel: HUDPanel
    private let model = ShortcutHUDModel()
    private var clickMonitor: Any?
    private var keyMonitor: Any?
    private var lastFlags: NSEvent.ModifierFlags = []
    private var pendingLayer: DispatchWorkItem?

    init() {
        panel = HUDPanel(
            contentRect: NSRect(x: 0, y: 0, width: 1000, height: 620),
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

        let host = NSHostingController(rootView: ShortcutHUDView(model: model) { [weak self] in self?.hide() })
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
        model.layer = 0
        model.pressed = nil
        model.hovered = nil
        lastFlags = NSEvent.modifierFlags.intersection(Self.modifiers)
        panel.contentViewController?.view.layoutSubtreeIfNeeded()
        if let fitting = panel.contentViewController?.view.fittingSize, fitting.width > 0, fitting.height > 0 {
            panel.setContentSize(fitting)
        }
        if let screen = NSScreen.main ?? NSScreen.screens.first {
            let f = screen.visibleFrame
            let size = panel.frame.size
            panel.setFrameOrigin(NSPoint(x: f.midX - size.width / 2, y: f.midY - size.height / 2))
        }
        // Takes the keyboard without becoming the front app, so closing returns you to your work.
        panel.makeKeyAndOrderFront(nil)
        if clickMonitor == nil {
            clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
                self?.hide()
            }
        }
        if keyMonitor == nil {
            keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp, .flagsChanged]) { [weak self] event in
                guard let self, self.panel.isKeyWindow else { return event }
                self.handle(event)
                return nil
            }
        }
    }

    func hide() {
        pendingLayer?.cancel()
        panel.orderOut(nil)
        for monitor in [clickMonitor, keyMonitor].compactMap({ $0 }) { NSEvent.removeMonitor(monitor) }
        clickMonitor = nil
        keyMonitor = nil
    }

    static let modifiers: NSEvent.ModifierFlags = [.control, .option, .command, .shift]

    /// The layer a set of held modifiers asks for. Raycast turns Caps Lock into Control + Option + Command.
    static func layer(for flags: NSEvent.ModifierFlags) -> String? {
        switch flags.intersection(modifiers) {
        case [.control, .option, .command]: return "Caps Lock"
        case [.control, .option, .command, .shift]: return "Caps Lock + Shift"
        case [.option], [.option, .shift]: return "Option"
        case [.control]: return "Control"
        default: return nil
        }
    }

    private func pick(_ id: String) {
        if let index = keyLayers.firstIndex(where: { $0.id == id }) { model.layer = index }
    }

    func handle(_ event: NSEvent) {
        switch event.type {
        case .flagsChanged:
            let flags = event.modifierFlags.intersection(Self.modifiers)
            let added = !flags.subtracting(lastFlags).isEmpty
            lastFlags = flags
            pendingLayer?.cancel()
            // Follow keys going down, not up, so the layer stays readable after letting go.
            // The short wait lets Caps Lock's three modifiers arrive together.
            guard added, let id = Self.layer(for: flags) else { return }
            let work = DispatchWorkItem { [weak self] in self?.pick(id) }
            pendingLayer = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06, execute: work)
        case .keyDown:
            if event.keyCode == 53 { return hide() }
            guard !event.isARepeat, let key = keyIDs[event.keyCode] else { return }
            let flags = event.modifierFlags.intersection(Self.modifiers)
            let current = keyLayers[model.layer].id
            if flags == [.control], key == "a" {
                pendingLayer?.cancel()
                pick("tmux: Control A")
            } else if flags.isEmpty, key == "space", current != "Neovim: Space" {
                pick("Neovim: Space")
            }
            model.pressed = key
        case .keyUp:
            if model.pressed == keyIDs[event.keyCode] { model.pressed = nil }
        default:
            break
        }
    }
}
