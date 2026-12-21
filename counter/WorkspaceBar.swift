import AppKit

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
    let current: Int
    var apps = [Int: Set<String>]()
    init() throws {
        let focused = try read(command("list-workspaces", "--focused"))
        guard let n = Int(String(decoding: focused, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)),
              (1...9).contains(n) else { throw CocoaError(.fileReadCorruptFile) }
        current = n
        let data = try read(command("list-windows", "--all", "--format", "%{workspace} %{app-name}", "--json"))
        for row in try JSONDecoder().decode([[String:String]].self, from: data) {
            if let id = Int(row["workspace"] ?? ""), let app = row["app-name"] {
                apps[id, default: []].insert(app)
            }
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

final class WorkspaceBar: NSObject, NSMenuDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let menu = NSMenu()
    let outline: PaneOutline?
    let events: Process
    var snapshot: Snapshot
    var compact = UserDefaults.standard.bool(forKey: "compact")
    var monochrome = UserDefaults.standard.bool(forKey: "monochrome")
    var pending: DispatchWorkItem?

    init(initial: Snapshot) throws {
        outline = CommandLine.arguments.count > 2 ? PaneOutline(tmux: URL(fileURLWithPath: CommandLine.arguments[2])) : nil
        snapshot = initial
        events = try command("subscribe", "focused-workspace-changed", "focus-changed", "window-detected", "binding-triggered")
        super.init()
        UserDefaults.standard.register(defaults: ["NSStatusItem Preferred Position Workspaces": 355])
        item.autosaveName = "Workspaces"
        menu.delegate = self
        item.menu = menu
        render()
        let stream = (events.standardOutput as! Pipe).fileHandleForReading
        stream.readabilityHandler = { [weak self] file in
            if file.availableData.isEmpty {
                file.readabilityHandler = nil
                DispatchQueue.main.async { NSApp.terminate(nil) }
            } else {
                DispatchQueue.main.async { self?.scheduleRefresh() }
            }
        }
    }

    func scheduleRefresh() {
        pending?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let value = try? Snapshot() else { return }
            DispatchQueue.main.async { self?.snapshot = value; self?.render() }
        }
        pending = work
        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 0.12, execute: work)
    }

    // Keep each number in a fixed slot so the bar stays still as focus moves.
    func indicator() -> NSImage {
        let state = snapshot
        let slots = compact ? [state.current] : Array(1...9)
        let font = NSFont.systemFont(ofSize: 12, weight: .medium)
        let labels = names.map { NSAttributedString(string: $0, attributes: [
            .font: font, .foregroundColor: NSColor(srgbRed: 0.8, green: 0.84, blue: 0.96, alpha: 1)
        ]) }
        let label = labels[state.current - 1]
        let offset: CGFloat = compact ? 0 : ceil(labels.map { $0.size().width }.max() ?? 0) + 12
        let size = NSSize(width: offset + CGFloat(20 + 14 * (slots.count - 1)), height: 20)
        return NSImage(size: size, flipped: false) { _ in
            if offset > 0 {
                label.draw(at: NSPoint(x: 0, y: (20 - label.size().height)/2))
            }
            for (index, n) in slots.enumerated() {
                let x = offset + CGFloat(10 + 14 * index)
                let selected = n == state.current
                if selected {
                    NSColor(srgbRed: 0.706, green: 0.745, blue: 0.996, alpha: 1).setFill()
                    NSBezierPath(roundedRect: NSRect(x: x-8, y: 1, width: 16, height: 18),
                                 xRadius: 5, yRadius: 5).fill()
                } else if state.apps[n] == nil {
                    NSColor.white.withAlphaComponent(0.52).setFill()
                    NSBezierPath(ovalIn: NSRect(x: x-1.5, y: 8.5, width: 3, height: 3)).fill()
                    continue
                }
                let font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: selected ? .bold : .medium)
                let ink = selected ? NSColor(srgbRed: 0.118, green: 0.118, blue: 0.18, alpha: 1)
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
            item.length = image.size.width
            item.button?.title = ""
            item.button?.image = image
        }
        item.button?.toolTip = snapshot.detail(snapshot.current)
        item.button?.setAccessibilityLabel("CookOS workspaces. " + snapshot.detail(snapshot.current))
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        for n in 1...9 {
            let row = menu.addItem(withTitle: snapshot.detail(n), action: #selector(selectWorkspace(_:)), keyEquivalent: "")
            row.target = self
            row.tag = n
            row.state = n == snapshot.current ? .on : .off
        }
        menu.addItem(.separator())
        let toggle = menu.addItem(withTitle: "Show Current Only", action: #selector(toggleCompact), keyEquivalent: "")
        toggle.target = self
        toggle.state = compact ? .on : .off
        let style = menu.addItem(withTitle: "Monochrome", action: #selector(toggleStyle), keyEquivalent: "")
        style.target = self
        style.state = monochrome ? .on : .off
        if let outline {
            let ring = menu.addItem(withTitle: "Outline Active Pane", action: #selector(toggleOutline), keyEquivalent: "")
            ring.target = self
            ring.state = outline.enabled ? .on : .off
        }
        let quit = menu.addItem(withTitle: "Quit Workspace Bar", action: #selector(stop), keyEquivalent: "")
        quit.target = self
    }

    @objc func selectWorkspace(_ row: NSMenuItem) {
        _ = try? command("workspace", String(row.tag))
    }
    @objc func toggleCompact() {
        compact.toggle()
        UserDefaults.standard.set(compact, forKey: "compact")
        render()
    }
    @objc func toggleStyle() {
        monochrome.toggle()
        UserDefaults.standard.set(monochrome, forKey: "monochrome")
        render()
    }
    @objc func toggleOutline() {
        outline?.enabled.toggle()
    }
    @objc func stop() {
        if events.isRunning { events.terminate() }
        NSApp.terminate(nil)
    }
}

@main
enum WorkspaceBarApp {
    static func main() throws {
        let initial = try Snapshot()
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
