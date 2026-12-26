import AppKit
import SwiftUI
import UserNotifications

/// The rack: what stays at the top, then what goes on now, what needs the user and the agents, and one plate for each machine. It scrolls, so nothing is left out.
struct PassView: View {
    @EnvironmentObject var model: PassModel
    /// How tall all of it is, so a picture can show the whole page.
    static var tall: CGFloat = 0, bar: CGFloat = 0

    var body: some View {
        GeometryReader { box in
            let width = box.size.width
            ScrollViewReader { page in
                VStack(spacing: 0) {
                    TopBar(width: width)
                        .padding(.horizontal, 8).padding(.top, 6).padding(.bottom, 4)
                        .background { GeometryReader { bar in Color.clear.onAppear { Self.bar = bar.size.height }.onChange(of: bar.size.height) { Self.bar = $1 } } }
                    ScrollView {
                        VStack(spacing: 4) {
                            if !model.running.isEmpty || !model.waiting.isEmpty { NowPlate(width: width) }
                            // Wide, what is looked at most is in two columns, each as tall as what is in it.
                            if width >= 900 {
                                let left = ((width - 20) * 0.43).rounded()
                                HStack(alignment: .top, spacing: 4) {
                                    VStack(spacing: 4) {
                                        NeedsPlate().fixedSize(horizontal: false, vertical: true).id(Place.needs)
                                        SousPlate(width: left).id(Place.sous)
                                        TailnetPlate(width: left).fixedSize(horizontal: false, vertical: true).id(Place.tailnet)
                                    }
                                    .frame(width: left)
                                    VStack(spacing: 4) {
                                        AgentsPlate().fixedSize(horizontal: false, vertical: true).id(Place.agents)
                                        WorkPlate(width: width - 20 - left)
                                    }
                                }
                                .fixedSize(horizontal: false, vertical: true)
                            } else {
                                NeedsPlate().fixedSize(horizontal: false, vertical: true).id(Place.needs)
                                AgentsPlate().fixedSize(horizontal: false, vertical: true).id(Place.agents)
                                WorkPlate(width: width).fixedSize(horizontal: false, vertical: true)
                            }
                            GrillPlate(width: width).fixedSize(horizontal: false, vertical: true).id(Place.grill)
                            KitchenPlate(width: width).fixedSize(horizontal: false, vertical: true).id(Place.kitchen)
                            CounterPlate(width: width).fixedSize(horizontal: false, vertical: true).id(Place.counter)
                            if width < 900 {
                                TailnetPlate(width: width).fixedSize(horizontal: false, vertical: true).id(Place.tailnet)
                                SousPlate(width: width).fixedSize(horizontal: false, vertical: true).id(Place.sous)
                            }
                        }
                        .padding(.horizontal, 8).padding(.bottom, 6)
                        .background { GeometryReader { rack in Color.clear.onAppear { Self.tall = rack.size.height }.onChange(of: rack.size.height) { Self.tall = $1 } } }
                    }
                }
                .onChange(of: model.jump) { _, place in
                    guard let place else { return }
                    withAnimation(still ? nil : .easeOut(duration: 0.25)) { page.scrollTo(place, anchor: .top) }
                    model.jump = nil                // So the same one works twice.
                }
            }
            .sheet(item: $model.open) { what in
                Front(what: what, room: CGSize(width: width - 48, height: box.size.height - 60))
            }
        }
        .font(Face.text)
        .ignoresSafeArea(edges: .top)           // The title bar is clear, so the top plate runs up behind it.
        .background(Ink.back)
        .preferredColorScheme(.dark)
    }

    @Environment(\.accessibilityReduceMotion) private var still
}

/// Whatever is open in front of the rack.
struct Front: View {
    let what: Open
    let room: CGSize

    var body: some View {
        switch what {
        case .job(let id): JobSheet(id: id, room: room)
        case .agents: AllAgents(room: room)
        case .agent(let id): AllAgents(room: room, only: id)
        }
    }
}

/// Closing the window leaves the app running, for the menu bar and the notification at the end of a job.
final class Stay: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard Bundle.main.bundleIdentifier != nil else { return }
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.setNotificationCategories([UNNotificationCategory(identifier: "result", actions: [UNNotificationAction(identifier: "show", title: "Show results")], intentIdentifiers: [])])
    }

    /// A notification leads to its job, or straight to what the job made.
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let id = response.notification.request.identifier, show = response.actionIdentifier == "show"
        await MainActor.run {
            // By now a later job may have written over it. Then its own sheet says so.
            let job = PassModel.shared.jobs?.first { $0.id == id }
            if show, let job, let result = job.result, job.fate == nil { Pass.reveal(result) } else { Pass.front(.job(id)) }
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions { [.banner, .sound] }
}

struct PassApp: App {
    @NSApplicationDelegateAdaptor(Stay.self) private var stay
    @StateObject private var model = PassModel.shared

    var body: some Scene {
        Window("The Pass", id: Pass.window) {
            PassView().environmentObject(model).frame(minWidth: 420, minHeight: 420).onAppear { model.start(); Pass.settle() }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1280, height: 780)
    }
}

/// The running job in the menu bar. Here only while something runs, so the bar stays quiet.
@MainActor
final class Light: NSObject, NSMenuDelegate {
    private var item: NSStatusItem?
    private var jobs: [Job] = []

    func show(_ running: [Job]) {
        jobs = running
        guard let first = running.first else {
            item.map(NSStatusBar.system.removeStatusItem)
            item = nil
            return
        }
        if item == nil {
            item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
            item?.button?.image = NSImage(systemSymbolName: "cpu", accessibilityDescription: "Jobs on the Grill")
            item?.button?.imagePosition = .imageLeading
            item?.button?.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
            let menu = NSMenu()
            menu.delegate = self
            item?.menu = menu
        }
        // Only a job's own progress is a percentage. Moving files or a silent script is a word.
        let says = PassModel.shared.doubt(first) != nil ? "no word" : first.stage == "sending" ? "sending" : first.stage == "returning" ? "returning" : PassModel.shared.stalled(first) != nil ? "stuck?" : first.fraction.map(Say.done) ?? "running"
        if item?.button?.title != " " + says { item?.button?.title = " " + says }
        item?.button?.toolTip = Say.brief(first)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        for job in jobs {
            let row = menu.addItem(withTitle: Say.brief(job), action: #selector(open), keyEquivalent: "")
            row.target = self
            row.representedObject = job.id
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Open The Pass", action: #selector(open), keyEquivalent: "").target = self
    }

    @objc private func open(_ row: NSMenuItem) { Pass.front((row.representedObject as? String).map(Open.job)) }
}

/// The Grill's processor at work, in its lit frame, screwed to a plate.
struct PassIcon: View {
    var body: some View {
        ZStack {
            Art(name: "metal").frame(width: 2600, height: 824)
            RadialGradient(colors: [Ink.work.opacity(0.22), .clear], center: .center, startRadius: 200, endRadius: 480)
            Art(name: "icon").frame(width: 450, height: 450)
                .padding(12).background(.black)
                .overlay { Rectangle().strokeBorder(Ink.work, lineWidth: 14) }
                .shadow(color: Ink.work.opacity(0.8), radius: 26)
            ForEach(0..<4) { i in
                Circle().fill(Color(hex: 0xC9CED8)).frame(width: 60, height: 60)
                    .overlay { ForEach(0..<2) { Rectangle().fill(Color(hex: 0x10131A)).frame(width: 38, height: 9).rotationEffect(.degrees(Double(i) * 23 + Double($0) * 90)) } }
                    .shadow(color: .black, radius: 6, y: 3)
                    .offset(x: i % 2 == 0 ? -300 : 300, y: i < 2 ? -300 : 300)
            }
        }
        .frame(width: 824, height: 824)
        .clipShape(RoundedRectangle(cornerRadius: 185, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 185, style: .continuous).strokeBorder(LinearGradient(colors: [Color(hex: 0x66718A), Color(hex: 0x262D3A)], startPoint: .top, endPoint: .bottom), lineWidth: 6) }
        .padding(100)
    }
}

@main
enum Entry {
    @MainActor static func main() {
        _ = NSApplication.shared            // Drawing a picture needs one too.
        let args = CommandLine.arguments
        if args.count == 3, args[1] == "--icon" {
            write(NSHostingView(rootView: PassIcon()), CGSize(width: 1024, height: 1024), args[2], scale: 1)
        } else if args.count >= 4, args[1] == "--picture" {
            picture(args[2], args[3], width: args.count > 4 ? Double(args[4]) ?? 1280 : 1280, height: args.count > 5 ? Double(args[5]) : nil)
        } else {
            PassApp.main()
        }
    }

    /// Draw the window from saved `cook pass --json` output: ThePass --picture in.json out.png [width] [height, or 0 for all of the page] [agents|agents=words|agents@stove|a job's id|Grill or another part to go to]
    @MainActor private static func picture(_ from: String, _ to: String, width: Double, height: Double?) {
        let model = PassModel.shared
        do {
            let all = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: from))) as? [String: Any] ?? [:]
            for (part, value) in all { try model.take(part, JSONSerialization.data(withJSONObject: value)) }
        } catch {
            FileHandle.standardError.write(Data("\(error)\n".utf8))
            exit(1)
        }
        if CommandLine.arguments.count > 6 {
            let name = CommandLine.arguments[6]
            if let place = Place.allCases.first(where: { $0.name == name }) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { model.jump = place }
                return write(NSHostingView(rootView: PassView().environmentObject(model)), CGSize(width: width, height: height ?? 800), to, scale: 2)
            }
            if name.hasPrefix("agents=") { model.find = String(name.dropFirst(7)) }
            if name.hasPrefix("agents@") { model.host = String(name.dropFirst(7)) }
            let what = name.hasPrefix("agents") ? Open.agents : (model.jobs?.contains { $0.id == name } == true ? .job(name) : .agent(name))
            write(NSHostingView(rootView: Front(what: what, room: CGSize(width: width, height: height ?? 600)).environmentObject(model).preferredColorScheme(.dark)), CGSize(width: width, height: height ?? 600), to, scale: 2)
            return
        }
        let room = height ?? 0
        write(NSHostingView(rootView: PassView().environmentObject(model)), CGSize(width: width, height: room > 0 ? room : 900), to, scale: 2, whole: room <= 0)
    }

    @MainActor private static func write(_ view: NSView, _ size: CGSize, _ path: String, scale: CGFloat, whole: Bool = false) {
        var size = size
        let window = NSWindow(contentRect: CGRect(origin: CGPoint(x: -9000, y: -9000), size: size), styleMask: .borderless,
                              backing: .buffered, defer: false)
        window.backgroundColor = .clear
        window.isOpaque = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = view
        view.frame.size = size
        view.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(1))        // A sheet still asks for its list of files.
        if whole {
            size.height = PassView.tall + PassView.bar
            window.setContentSize(size)
            view.frame.size = size
            view.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        }
        guard let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
                                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { exit(1) }
        image.size = size
        view.cacheDisplay(in: view.bounds, to: image)
        do { try image.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path)) } catch { exit(1) }
    }
}
