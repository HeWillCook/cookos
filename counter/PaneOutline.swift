import AppKit

// Single-display Counter profile, with Ghostty's hidden title bar and bottom tmux status.
final class PaneOutline {
    private let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                backing: .buffered, defer: false)
    private var generation = 0
    private let worker = DispatchQueue(label: "local.cookos.pane")
    private let tmux: URL
    private var lastPlace: Place?

    /// The surroundings of the outline. It glides only between panes of the same place.
    struct Place: Equatable {
        let window: CGRect
        let grid: [CGFloat]
        let tmuxWindow: String
    }
    var enabled = !UserDefaults.standard.bool(forKey: "disableOutline") {
        didSet {
            UserDefaults.standard.set(!enabled, forKey: "disableOutline")
            refresh()
        }
    }

    init(tmux: URL) {
        self.tmux = tmux
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .ignoresCycle, .fullScreenAuxiliary, .transient]
        panel.animationBehavior = .none
        panel.hidesOnDeactivate = false
        panel.contentView?.wantsLayer = true
        let layer = panel.contentView?.layer
        layer?.cornerRadius = 5
        layer?.borderColor = NSColor(srgbRed: 0.310, green: 0.553, blue: 1.000, alpha: 0.92).cgColor // Electric Cobalt #4F8DFF
        layer?.borderWidth = 1.5
        CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),
            Unmanaged.passUnretained(self).toOpaque(), { _, pointer, _, _, _ in
                guard let pointer else { return }
                Unmanaged<PaneOutline>.fromOpaque(pointer).takeUnretainedValue().refresh()
            }, "local.cookos.pane" as CFString, nil, .deliverImmediately)
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification,
            object: nil, queue: .main) { [weak self] _ in self?.refresh() }
        refresh()
    }

    private static func client(_ executable: URL) -> (values: [CGFloat], tmuxWindow: String)? {
        let p = Process()
        p.executableURL = executable
        let fields = ["client_cell_width", "client_cell_height", "client_width", "client_height",
                      "pane_left", "pane_top", "pane_width", "pane_height"]
        // A popup covers the split grid just like a zoomed pane. Suppress the
        // floating panel even when Ghostty regains focus mid-popup.
        p.arguments = ["list-clients", "-F", "#{client_termname} #{client_flags} #{window_panes} #{?@cook_popup,1,#{window_zoomed_flag}} " +
            fields.map { "#{"+$0+"}" }.joined(separator: " ") + " #{window_id}"]
        p.standardOutput = Pipe()
        p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil, let data = try? read(p) else { return nil }
        let lines = String(decoding: data, as: UTF8.self).components(separatedBy: "\n")
        let clients = lines.map { $0.components(separatedBy: " ") }.filter { fields in
            fields.count == 13 && fields[0] == "xterm-ghostty" && fields[1].contains("focused")
        }
        guard clients.count == 1, let c = clients.first, c[2] != "1", c[3] == "0" else { return nil }
        return (c[4..<12].compactMap { Double($0).map { CGFloat($0) } }, c[12])
    }

    // tmux reports cells in backing pixels. AppKit uses points from the bottom left.
    static func frame(_ v: [CGFloat], in window: CGRect, scale: CGFloat) -> CGRect? {
        guard v.count == 8 else { return nil }
        let cw = v[0]/scale, ch = v[1]/scale
        let spareX = window.width - 36 - cw*v[2], spareY = window.height - 28 - ch*v[3]
        guard cw > 0, ch > 0, (-1...cw).contains(spareX), (-1...ch).contains(spareY) else { return nil }
        let left = window.minX + 18 + v[4]*cw
        let top = window.maxY - 14 - v[5]*ch
        let right = left + v[6]*cw, bottom = top - v[7]*ch
        let x = left - (v[4] == 0 ? 6 : cw/2 + 0.75)
        let y = bottom - (v[5]+v[7] == v[3]-1 ? 1.5 : ch/2 + 0.75)
        let endX = right + (v[4]+v[6] == v[2] ? 6 : cw/2 + 0.75)
        let endY = top + (v[5] == 0 ? 6 : ch/2 + 0.75)
        return CGRect(x:x, y:y, width:endX-x, height:endY-y)
    }

    func refresh() {
        generation += 1
        let ticket = generation
        guard enabled, NSWorkspace.shared.frontmostApplication?.bundleIdentifier == "com.mitchellh.ghostty" else {
            hide()
            return
        }
        worker.asyncAfter(deadline: .now() + 0.025) { [weak self, tmux] in
            let client = Self.client(tmux)
            DispatchQueue.main.async { [weak self] in
                guard let self, self.generation == ticket else { return }
                guard let client, let screen = NSScreen.screens.first,
                      let app = NSWorkspace.shared.frontmostApplication, app.bundleIdentifier == "com.mitchellh.ghostty",
                      let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String:Any]],
                      let info = windows.first(where: { $0["kCGWindowOwnerPID"] as? Int32 == app.processIdentifier && $0["kCGWindowLayer"] as? Int == 0 }),
                      let bounds = info["kCGWindowBounds"] as? NSDictionary,
                      var window = CGRect(dictionaryRepresentation: bounds) else { self.hide(); return }
                window.origin.y = screen.frame.maxY - window.maxY
                guard let rect = Self.frame(client.values, in: window, scale: screen.backingScaleFactor) else {
                    self.hide(); return
                }
                self.move(to: rect, in: Place(window: window, grid: Array(client.values[..<4]), tmuxWindow: client.tmuxWindow))
            }
        }
    }

    private func hide() {
        lastPlace = nil
        panel.orderOut(nil)
    }

    /// Glides between panes in 120 ms. Anything else, such as another tmux window or a
    /// resize, places the outline at once so it never points at the wrong pane.
    func move(to rect: CGRect, in place: Place) {
        let glide = panel.isVisible && lastPlace == place
            && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        lastPlace = place
        NSAnimationContext.runAnimationGroup { context in
            context.duration = glide ? 0.12 : 0
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.3, 0, 0.1, 1)
            panel.animator().setFrame(rect, display: true)
        }
        panel.orderFrontRegardless()
    }
}
