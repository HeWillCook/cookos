import AppKit
import SwiftUI

struct PassView: View {
    @EnvironmentObject var model: PassModel
    @State private var pulled: String?

    var body: some View {
        GeometryReader { box in
            let width = box.size.width, cooking = !model.running.isEmpty || model.grill?.apps?.isEmpty == false
            ScrollViewReader { reader in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        words(width).frame(height: Wall.rail.lowerBound, alignment: .bottomLeading)
                        TicketRail(jobs: model.jobs, cooking: cooking, width: width) { pulled = $0.id }
                        Fascia(width: width) { place in withAnimation { reader.scrollTo(place, anchor: .top) } }
                        stations(width)
                            .padding(.horizontal, 24)
                            .padding(.top, 42)
                            .padding(.bottom, 32)
                    }
                    .frame(minHeight: box.size.height, alignment: .top)
                    .background(alignment: .top) { Backdrop(cooking: cooking, width: width) }
                }
            }
        }
        .ignoresSafeArea(edges: .top)           // The title bar is clear, so the kitchen runs up behind it.
        .background(Night.sky)
        .preferredColorScheme(.dark)
        .sheet(item: Binding(get: { pulled.map(Pulled.init) }, set: { pulled = $0?.id })) { JobSheet(id: $0.id) }
    }

    private func words(_ width: Double) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(headline).font(.system(size: 25, weight: .bold)).foregroundStyle(Night.ink).lineSpacing(-2)
                .lineLimit(2).minimumScaleFactor(0.75)
            if !troubles.isEmpty {
                (Text(Image(systemName: "exclamationmark.triangle.fill")).font(.system(size: 11)).foregroundStyle(Night.yellow)
                    + Text("  " + troubles.joined(separator: " ")).foregroundStyle(Night.ink.opacity(0.88)))
            } else {
                Text(calm).foregroundStyle(Night.soft)
            }
        }
        .font(.system(size: 13, weight: .medium))
        .lineLimit(3)
        .monospacedDigit()
        .shadow(color: Night.sky.opacity(0.9), radius: 5)
        .frame(maxWidth: Wall.words(width), alignment: .leading)
        .padding(.leading, 24)
        .padding(.bottom, 40)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        // Something dark behind the words: the city in a narrow window, the lit tiles in a wide one.
        .background(alignment: .leading) {
            LinearGradient(stops: [.init(color: Night.sky.opacity(width < 720 ? 0.85 : 0.72), location: 0.7), .init(color: .clear, location: 1)],
                           startPoint: .leading, endPoint: .trailing)
                .frame(maxWidth: width < 720 ? .infinity : Wall.words(width) + 70)
                .mask(LinearGradient(stops: [.init(color: .black, location: 0.72), .init(color: .clear, location: 0.86)], startPoint: .top, endPoint: .bottom))
        }
    }

    /// As many columns as fit. The shorter stations share one when there are fewer than four.
    @ViewBuilder private func stations(_ width: Double) -> some View {
        let gap = 22.0
        if width >= 1180 {
            HStack(alignment: .top, spacing: gap) { GrillStation().id("grill"); KitchenStation().id("kitchen"); CounterStation().id("counter"); SousStation().id("sous") }
        } else if width >= 860 {
            HStack(alignment: .top, spacing: gap) {
                GrillStation().id("grill")
                KitchenStation().id("kitchen")
                VStack(spacing: gap) { CounterStation().id("counter"); SousStation().id("sous") }
            }
        } else if width >= 600 {
            HStack(alignment: .top, spacing: gap) {
                VStack(spacing: gap) { GrillStation().id("grill"); CounterStation().id("counter") }
                VStack(spacing: gap) { KitchenStation().id("kitchen"); SousStation().id("sous") }
            }
        } else {
            VStack(spacing: gap) { GrillStation().id("grill"); KitchenStation().id("kitchen"); CounterStation().id("counter"); SousStation().id("sous") }
        }
    }

    private struct Pulled: Identifiable { let id: String }

    private var headline: String {
        guard model.jobs != nil else { return "Checking the kitchen" }
        let running = model.running
        guard let job = running.first else {
            if let app = model.grill?.apps?.first { return "\(app.capitalized) is cooking on the Grill" }
            return "Nothing is cooking"
        }
        if running.count > 1 { return "\(running.count) jobs are cooking" }
        if let ready = Say.ready(job) { return "\(job.name) will be " + (ready.prefix(1).lowercased() + ready.dropFirst()).replacingOccurrences(of: " ", with: "\u{a0}") }
        return "\(job.name) is cooking"
    }

    private var troubles: [String] {
        var said: [String] = []
        // The strip turns yellow at 75%. Up here it would be the same line every day, so this waits until space is short.
        if let disk = model.counter?.disk, disk.used_percent >= 85 || Say.gigabytes(disk.free) ?? 99 < 25 { said.append("\(Say.roomy(disk.free)) free on this Mac.") }
        if let kitchen = model.kitchen {
            if ["off", "silent"].contains(kitchen.state) { said.append("The Kitchen is not answering.") }
            let down = (kitchen.guests ?? []).filter { $0.state != "running" }.map { $0.name.capitalized }
            if !down.isEmpty { said.append("\(down.joined(separator: " and ")) \(down.count == 1 ? "is" : "are") not running.") }
            if let failed = kitchen.tasks?.first(where: { $0.state == "failed" }) { said.append("\(failed.name) failed.") }
        }
        if let low = model.sous?.limits?.filter({ $0.percent >= 80 }).max(by: { $0.percent < $1.percent }) {
            said.append("\(low.who) has used \(Int(low.percent))% of its \(low.window.lowercased()) limit.")
        }
        if let trouble = model.trouble { said.append("Could not check \(trouble).") }
        return said
    }

    /// What there is to know when nothing is wrong: the Grill, and how the last job ended.
    private var calm: String {
        guard let grill = model.grill, model.counter != nil else { return "" }
        let now = !model.running.isEmpty ? "" : model.stranger != nil ? "It was started outside CookOS." : grill.state == "off" ? "The Grill is off." : grill.gpu?.free == true ? "The Grill is free." : ""
        let last = model.jobs?.filter { !$0.active }.max { ($0.ended ?? 0) < ($1.ended ?? 0) }
        let end = last.flatMap { job in job.ended.map { "\(job.name) \(job.bad ? "failed" : job.stage == "stopped" ? "was stopped" : "was served") \(Say.when($0))." } }
        return [now, end ?? ""].filter { !$0.isEmpty }.joined(separator: " ")
    }
}

/// Closing the window leaves the app running, for the menu bar and the notification at the end of a job.
final class Stay: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}

struct PassApp: App {
    @NSApplicationDelegateAdaptor(Stay.self) private var stay
    @StateObject private var model = PassModel()

    var body: some Scene {
        Window("The Pass", id: Pass.window) {
            PassView().environmentObject(model).frame(minWidth: 420, minHeight: 420).onAppear { model.start() }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1280, height: 900)
    }
}

/// Progress in the menu bar. Here only while something runs, so the bar stays quiet.
@MainActor
final class Flame: NSObject, NSMenuDelegate {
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
            item?.button?.image = NSImage(systemSymbolName: "flame.fill", accessibilityDescription: "Jobs on the Grill")
            item?.button?.imagePosition = .imageLeading
            item?.button?.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
            let menu = NSMenu()
            menu.delegate = self
            item?.menu = menu
        }
        item?.button?.title = first.fraction.map { " " + Say.percent($0) } ?? ""
        item?.button?.toolTip = Say.brief(first)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        for job in jobs { menu.addItem(withTitle: Say.brief(job), action: nil, keyEquivalent: "") }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Open The Pass", action: #selector(open), keyEquivalent: "").target = self
    }

    /// The same as clicking the app in the Dock, which brings back a closed window.
    @objc private func open() { NSWorkspace.shared.open(Bundle.main.bundleURL) }
}

/// A ticket under a heat lamp, between the two halves of the sign.
struct PassIcon: View {
    var body: some View {
        ZStack(alignment: .top) {
            Night.sky
            RadialGradient(colors: [Night.scarlet.opacity(0.85), .clear], center: .init(x: 0.02, y: 0.55), startRadius: 0, endRadius: 520)
            RadialGradient(colors: [Night.cobalt.opacity(0.95), .clear], center: .init(x: 0.98, y: 0.55), startRadius: 0, endRadius: 520)
            RadialGradient(colors: [Night.yellow, Night.orange.opacity(0.75), .clear], center: .init(x: 0.5, y: 0.2), startRadius: 0, endRadius: 400)
            VStack(alignment: .leading, spacing: 44) {
                Capsule().fill(Paper.ink).frame(width: 230, height: 46)
                Capsule().fill(Paper.ink.opacity(0.35)).frame(width: 330, height: 46)
                HStack(spacing: 14) {
                    RoundedRectangle(cornerRadius: 14).fill(Night.scarlet).frame(width: 226, height: 74)
                    RoundedRectangle(cornerRadius: 14).fill(Night.cobalt).frame(width: 90, height: 74)
                }
            }
            .padding(.top, 150)
            .frame(width: 430, height: 520, alignment: .top)
            .background { Torn(tooth: 54).fill(Paper.fresh).shadow(color: Night.orange.opacity(0.9), radius: 50).shadow(color: .black.opacity(0.6), radius: 24, y: 16) }
            .padding(.top, 176)
            HStack(spacing: 26) {
                Capsule().fill(Color.white.mix(Night.scarlet, 0.3)).frame(width: 470, height: 40).shadow(color: Night.scarlet, radius: 14).shadow(color: Night.scarlet, radius: 44)
                Capsule().fill(Color.white.mix(Night.cobalt, 0.3)).frame(width: 190, height: 40).shadow(color: Night.cobalt, radius: 14).shadow(color: Night.cobalt, radius: 44)
            }
            .padding(.top, 166)
        }
        .frame(width: 824, height: 824)
        .clipShape(RoundedRectangle(cornerRadius: 185, style: .continuous))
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
            picture(args[2], args[3], width: args.count > 4 ? Double(args[4]) ?? 1120 : 1120)
        } else {
            PassApp.main()
        }
    }

    /// Draw the window from saved `cook pass --json` output: ThePass --picture in.json out.png [width]
    @MainActor private static func picture(_ from: String, _ to: String, width: Double) {
        let model = PassModel()
        do {
            let all = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: from))) as? [String: Any] ?? [:]
            for (part, value) in all where part != "history" { try model.take(part, JSONSerialization.data(withJSONObject: value)) }
            if let history = all["history"] as? [Double] {
                model.history = history.enumerated().map { Sample(at: Date().addingTimeInterval(Double($0 - history.count + 1) * 5), busy: $1) }
            }
        } catch {
            FileHandle.standardError.write(Data("\(error)\n".utf8))
            exit(1)
        }
        write(NSHostingView(rootView: PassView().environmentObject(model)), CGSize(width: width, height: width < 600 ? 2400 : width < 860 ? 1700 : 1000), to, scale: 2)
    }

    @MainActor private static func write(_ view: NSView, _ size: CGSize, _ path: String, scale: CGFloat) {
        let window = NSWindow(contentRect: CGRect(origin: CGPoint(x: -9000, y: -9000), size: size), styleMask: .borderless,
                              backing: .buffered, defer: false)
        window.backgroundColor = .clear
        window.isOpaque = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = view
        view.frame.size = size
        view.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        guard let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
                                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { exit(1) }
        image.size = size
        view.cacheDisplay(in: view.bounds, to: image)
        do { try image.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path)) } catch { exit(1) }
    }
}
