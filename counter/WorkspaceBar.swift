import AppKit
import SwiftUI

let cli = URL(fileURLWithPath: CommandLine.arguments[1])
let names = ["Development", "Web", "Terminal", "Knowledge", "School",
             "Communication", "Research", "Media", "Miscellaneous"]

func command(_ args: String...) throws -> Process {
    let p = Process()
    p.executableURL = cli
    p.arguments = args
    p.standardOutput = Pipe()
    try p.run()
    return p
}

func read(_ p: Process) throws -> Data {
    let data = (p.standardOutput as! Pipe).fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    guard p.terminationStatus == 0 else { throw CocoaError(.fileReadUnknown) }
    return data
}

struct Snapshot {
    private struct WindowRow: Decodable {
        let workspace: String
        let appName: String
        let windowId: Int
        let windowLayout: String
        let rootLayout: String
        let fullscreen: Bool
        let pid: Int32

        enum CodingKeys: String, CodingKey {
            case workspace
            case appName = "app-name"
            case windowId = "window-id"
            case windowLayout = "window-layout"
            case rootLayout = "workspace-root-container-layout"
            case fullscreen = "window-is-fullscreen"
            case pid = "app-pid"
        }
    }

    var current: Int
    var apps = [Int: Set<String>]()
    var tiledWindows = [Int: Set<Int>]()
    var plans = [Int: FloorPlan]()

    /// Pass the previous snapshot so hidden workspaces keep the positions last seen.
    init(after previous: Snapshot? = nil, screen: CGSize) throws {
        let focused = try read(command("list-workspaces", "--focused"))
        guard let n = Int(String(decoding: focused, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)),
              (1...9).contains(n) else { throw CocoaError(.fileReadCorruptFile) }
        current = n
        let data = try read(command("list-windows", "--all", "--format", "%{workspace} %{app-name} %{window-id} %{window-layout} %{workspace-root-container-layout} %{window-is-fullscreen} %{app-pid}", "--json"))
        let frames = FloorPlan.windowFrames()
        var windows = [Int: [PlanWindow]](), roots = [Int: String]()
        for row in try JSONDecoder().decode([WindowRow].self, from: data) {
            if let id = Int(row.workspace) {
                roots[id] = row.rootLayout
                windows[id, default: []].append(PlanWindow(id: row.windowId, pid: row.pid, app: row.appName,
                    layout: row.windowLayout, fullscreen: row.fullscreen, frame: frames[row.windowId]))
                apps[id, default: []].insert(row.appName)
                if row.windowLayout != "floating" {
                    tiledWindows[id, default: []].insert(row.windowId)
                }
            }
        }
        for (id, list) in windows {
            let last = previous?.plans[id].flatMap { $0.stacked ? nil : $0 }?.tiles ?? []
            plans[id] = FloorPlan(windows: list, root: roots[id] ?? "h_tiles", visible: id == n,
                                  remembered: Dictionary(uniqueKeysWithValues: last.map { ($0.id, $0.rect) }),
                                  screen: screen)
        }
    }
    func detail(_ n: Int) -> String {
        let list = apps[n]?.sorted().joined(separator: ", ") ?? "Empty"
        return "\(n)   \(names[n-1])    ·    \(list)"
    }
    var title: String {
        (1...9).map { n in
            if n == current { return String(UnicodeScalar(0x2775 + n)!) }
            return apps[n] == nil ? "·" : String(n)
        }.joined(separator: "")
    }
}

final class DropdownPanel: NSPanel {
    var onEscape: (() -> Void)?
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { onEscape?() }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { onEscape?() } else { super.keyDown(with: event) }
    }
}

final class WorkspaceBar: NSObject {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let panel: DropdownPanel
    let host: NSHostingController<ControlCenterView>
    let hud = ShortcutHUD()
    let voice = VoiceRecorder()
    let model: ControlCenterModel
    let outline: PaneOutline?
    let events: Process
    var snapshot: Snapshot
    var compact = UserDefaults.standard.bool(forKey: "compact")
    var monochrome = UserDefaults.standard.bool(forKey: "monochrome")
    var pending: DispatchWorkItem?
    private var refreshes = 0
    /// Where the red block is drawn, in slots. It trails `snapshot.current` while sliding.
    private var blockSlot: CGFloat = 0
    private var slide: Timer?
    var clickMonitor: Any?

    init(initial: Snapshot) throws {
        outline = CommandLine.arguments.count > 2 ? PaneOutline(tmux: URL(fileURLWithPath: CommandLine.arguments[2])) : nil
        snapshot = initial
        blockSlot = CGFloat(initial.current - 1)
        let rootURL = CommandLine.arguments.count > 3
            ? URL(fileURLWithPath: CommandLine.arguments[3])
            : Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent()
        model = ControlCenterModel(
            snapshot: initial,
            compact: compact,
            monochrome: monochrome,
            outlineEnabled: outline?.enabled ?? false,
            hasOutline: outline != nil,
            cookRoot: rootURL
        )
        panel = DropdownPanel(
            contentRect: NSRect(x: 0, y: 0, width: 388, height: 420),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        host = NSHostingController(rootView: ControlCenterView(model: model))
        events = try command("subscribe", "focused-workspace-changed", "focus-changed", "window-detected", "binding-triggered")
        super.init()
        UserDefaults.standard.register(defaults: ["NSStatusItem Preferred Position Workspaces": 355])
        item.autosaveName = "Workspaces"

        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.hidesOnDeactivate = false
        panel.onEscape = { [weak self] in self?.closePanel() }
        host.sizingOptions = .preferredContentSize
        host.view.wantsLayer = true
        host.view.layer?.backgroundColor = NSColor.clear.cgColor
        panel.contentViewController = host

        model.onSelectWorkspace = { [weak self] n in
            _ = try? command("workspace", String(n))
            self?.scheduleRefresh()
        }
        model.onToggleCompact = { [weak self] in self?.toggleCompact() }
        model.onToggleMonochrome = { [weak self] in self?.toggleStyle() }
        model.onToggleOutline = { [weak self] in self?.toggleOutline() }
        model.onShowHUD = { [weak self] in self?.hud.toggle() }
        model.onToggleVoice = { [weak self] in
            self?.closePanel()
            self?.voice.toggleFromCommand()
        }
        model.onCopyVoiceClip = { [weak self] clip in
            self?.closePanel()
            self?.voice.copyClip(clip)
        }
        model.onToggleVoiceFormat = { [weak self] in
            guard let self else { return }
            self.voice.format = (self.voice.format == .wav) ? .m4a : .wav
        }
        model.onToggleVoiceClipboardMode = { [weak self] in
            guard let self else { return }
            self.voice.clipboardMode = (self.voice.clipboardMode == .audioFile) ? .filePath : .audioFile
        }
        model.onOpenVoiceFolder = { [weak self] in
            self?.closePanel()
            self?.voice.openFolder()
        }
        model.onClosePopover = { [weak self] in self?.closePanel() }
        model.onLayoutChange = { [weak self] in self?.positionPanelIfVisible() }
        model.onQuit = { [weak self] in self?.stop() }

        voice.onStateChange = { [weak self] in
            self?.syncVoiceState()
        }
        syncVoiceState()

        item.button?.target = self
        item.button?.action = #selector(togglePopover(_:))
        item.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])
        render()
        let stream = (events.standardOutput as! Pipe).fileHandleForReading
        stream.readabilityHandler = { [weak self] file in
            let data = file.availableData
            if data.isEmpty {
                file.readabilityHandler = nil
                DispatchQueue.main.async { NSApp.terminate(nil) }
            } else {
                let destination = Self.destination(in: data)
                DispatchQueue.main.async {
                    if let destination { self?.go(to: destination) }
                    self?.scheduleRefresh()
                }
            }
        }
    }

    /// The workspace AeroSpace just switched to. Reading it from the event moves the
    /// block at once, before the slower look at every window.
    static func destination(in data: Data) -> Int? {
        struct Event: Decodable { let _event: String; let workspace: String? }
        var found: Int?
        for line in data.split(separator: UInt8(ascii: "\n")) {
            guard let event = try? JSONDecoder().decode(Event.self, from: Data(line)),
                  event._event == "focused-workspace-changed",
                  let n = Int(event.workspace ?? ""), (1...9).contains(n) else { continue }
            found = n
        }
        return found
    }

    private func go(to workspace: Int) {
        guard workspace != snapshot.current else { return }
        snapshot.current = workspace
        model.snapshot.current = workspace
        slideBlock()
    }

    /// Moves the red block to the current workspace over 150 ms, from wherever it is now.
    private func slideBlock() {
        slide?.invalidate()
        slide = nil
        let start = blockSlot, end = CGFloat(snapshot.current - 1)
        guard start != end, !compact, !monochrome,
              !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            blockSlot = end
            render()
            return
        }
        let began = CACurrentMediaTime()
        let timer = Timer(timeInterval: 1 / 60, repeats: true) { [weak self] timer in
            guard let self else { return timer.invalidate() }
            let t = min((CACurrentMediaTime() - began) / 0.15, 1)
            self.blockSlot = t == 1 ? end : start + (end - start) * CGFloat(1 - pow(1 - t, 3))
            self.render()
            if t == 1 {
                timer.invalidate()
                self.slide = nil
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        slide = timer
        timer.fire()
    }

    /// The space AeroSpace tiles into, below the menu bar.
    static var screen: CGSize { NSScreen.main?.visibleFrame.size ?? .zero }

    func scheduleRefresh() {
        pending?.cancel()
        refreshes += 1
        let ticket = refreshes, previous = snapshot, screen = Self.screen
        let work = DispatchWorkItem { [weak self] in
            guard let value = try? Snapshot(after: previous, screen: screen) else { return }
            DispatchQueue.main.async {
                // A newer event means this reading may already be out of date.
                guard let self, self.refreshes == ticket else { return }
                let tiledChanged = value.tiledWindows != self.snapshot.tiledWindows
                let moved = value.current != self.snapshot.current
                self.snapshot = value
                self.model.snapshot = value
                if moved || self.slide == nil { self.slideBlock() }
                if tiledChanged {
                    self.syncGrid()
                }
            }
        }
        pending = work
        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 0.12, execute: work)
    }

    private func syncGrid() {
        let script = model.cookRoot.appendingPathComponent("bin/cook-grid")
        guard FileManager.default.isExecutableFile(atPath: script.path) else { return }
        DispatchQueue.global(qos: .utility).async {
            let p = Process()
            p.executableURL = script
            p.arguments = ["--auto"]
            var env = ProcessInfo.processInfo.environment
            env["COOK_AEROSPACE_CLI"] = cli.path
            p.environment = env
            p.standardOutput = FileHandle.nullDevice
            p.standardError = FileHandle.nullDevice
            try? p.run()
        }
    }

    func syncVoiceState() {
        model.voiceRecording = voice.isRecording
        model.voiceFormat = voice.format
        model.voiceClipboardMode = voice.clipboardMode
        model.recentVoiceClips = voice.recentClips(limit: 3)
        render()
        positionPanelIfVisible()
    }

    // Keep each number in a fixed slot so the bar stays still as focus moves.
    func indicator() -> NSImage {
        let state = snapshot
        let block = blockSlot
        let recording = voice.isRecording
        let slots = compact ? [state.current] : Array(1...9)
        let font = NSFont.systemFont(ofSize: 12, weight: .medium)
        let labels = names.map { NSAttributedString(string: $0, attributes: [
            .font: font, .foregroundColor: NSColor(srgbRed: 0.608, green: 0.706, blue: 0.808, alpha: 1) // Cool Steel #9BB4CE
        ]) }
        let label = labels[state.current - 1]
        let dotWidth: CGFloat = recording ? 14 : 0
        let offset: CGFloat = dotWidth + (compact ? 0 : ceil(labels.map { $0.size().width }.max() ?? 0) + 12)
        let size = NSSize(width: offset + CGFloat(20 + 14 * (slots.count - 1)), height: 20)
        return NSImage(size: size, flipped: false) { _ in
            if recording {
                NSColor(srgbRed: 0.910, green: 0.267, blue: 0.220, alpha: 1).setFill() // Swiss Scarlet #E84438
                NSBezierPath(ovalIn: NSRect(x: 2, y: 6, width: 8, height: 8)).fill()
            }
            if offset > dotWidth {
                label.draw(at: NSPoint(x: dotWidth, y: (20 - label.size().height)/2))
            }
            let blockX = offset + 10 + (slots.count == 1 ? 0 : 14 * block)
            NSColor(srgbRed: 0.910, green: 0.267, blue: 0.220, alpha: 1).setFill() // Swiss Scarlet #E84438
            NSBezierPath(roundedRect: NSRect(x: blockX - 8, y: 1, width: 16, height: 18),
                         xRadius: 5, yRadius: 5).fill()
            for (index, n) in slots.enumerated() {
                let x = offset + CGFloat(10 + 14 * index)
                let selected = n == state.current
                if !selected && state.apps[n] == nil {
                    NSColor.white.withAlphaComponent(0.48).setFill()
                    NSBezierPath(ovalIn: NSRect(x: x-1.5, y: 8.5, width: 3, height: 3)).fill()
                    continue
                }
                let font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: selected ? .bold : .medium)
                let ink = selected ? NSColor.white
                                   : NSColor.white.withAlphaComponent(0.92)
                let digit = NSAttributedString(string: String(n), attributes: [.font: font, .foregroundColor: ink])
                let bounds = digit.size()
                digit.draw(at: NSPoint(x: x - bounds.width/2, y: (20 - bounds.height)/2))
            }
            return true
        }
    }

    func render() {
        if monochrome {
            item.length = compact ? 16 : 76
            item.button?.image = nil
            item.button?.font = .monospacedSystemFont(ofSize: 12, weight: .medium)
            item.button?.title = compact ? String(UnicodeScalar(0x2775 + snapshot.current)!) : snapshot.title
        } else {
            let image = indicator()
            if item.length != image.size.width { item.length = image.size.width }
            item.button?.title = ""
            item.button?.image = image
        }
        item.button?.toolTip = snapshot.detail(snapshot.current)
        item.button?.setAccessibilityLabel("CookOS workspaces. " + snapshot.detail(snapshot.current))
    }

    @objc func togglePopover(_ sender: Any?) {
        if panel.isVisible {
            closePanel()
            return
        }
        if let fresh = try? Snapshot(after: snapshot, screen: Self.screen) {
            snapshot = fresh
            model.snapshot = fresh
            slideBlock()
        }
        syncVoiceState()
        model.refreshPass()
        positionPanel()
        // Take the keyboard without becoming the front app. An accessory app left in front
        // with no window stops receiving clicks on its own menu bar item.
        panel.makeKeyAndOrderFront(nil)
        if clickMonitor == nil {
            clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
                // The menu bar item closes the panel itself. Closing here too would reopen it.
                guard let self, !self.isOverItem(NSEvent.mouseLocation) else { return }
                self.closePanel()
            }
        }
    }

    private func isOverItem(_ point: NSPoint) -> Bool {
        guard let button = item.button, let window = button.window else { return false }
        return window.convertToScreen(button.convert(button.bounds, to: nil)).contains(point)
    }

    func positionPanelIfVisible() {
        guard panel.isVisible else { return }
        DispatchQueue.main.async { [weak self] in self?.positionPanel() }
    }

    func positionPanel() {
        host.view.layoutSubtreeIfNeeded()
        let size = host.view.fittingSize
        guard size.width > 0, size.height > 0,
              let button = item.button,
              let btnWindow = button.window else { return }
        let btnRect = btnWindow.convertToScreen(button.convert(button.bounds, to: nil))
        let screen = btnWindow.screen ?? NSScreen.main ?? NSScreen.screens.first
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let x = min(max(btnRect.midX - size.width / 2, visible.minX + 8), visible.maxX - size.width - 8)
        let y = min(btnRect.minY, visible.maxY) - size.height - 6
        panel.setFrame(NSRect(x: x, y: y, width: size.width, height: size.height), display: true)
    }

    func closePanel() {
        panel.orderOut(nil)
        if let monitor = clickMonitor {
            NSEvent.removeMonitor(monitor)
            clickMonitor = nil
        }
    }

    func toggleCompact() {
        compact.toggle()
        UserDefaults.standard.set(compact, forKey: "compact")
        model.compact = compact
        slideBlock()
        positionPanelIfVisible()
    }
    func toggleStyle() {
        monochrome.toggle()
        UserDefaults.standard.set(monochrome, forKey: "monochrome")
        model.monochrome = monochrome
        slideBlock()
        positionPanelIfVisible()
    }
    func toggleOutline() {
        outline?.enabled.toggle()
        model.outlineEnabled = outline?.enabled ?? false
    }
    func stop() {
        if events.isRunning { events.terminate() }
        NSApp.terminate(nil)
    }
}

@main
enum WorkspaceBarApp {
    static func main() throws {
        let initial = try Snapshot(screen: WorkspaceBar.screen)
        if CommandLine.arguments.contains("--check") {
            print(initial.title)
            for n in 1...9 { print(initial.detail(n)) }
            exit(0)
        }
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let bar = try WorkspaceBar(initial: initial)
        withExtendedLifetime(bar) { app.run() }
    }
}
