import AppKit
import SwiftUI

/// Thermal paper under a heat lamp.
enum Paper {
    static let fresh = Color(red: 1.000, green: 0.976, blue: 0.925)
    static let old   = Color(red: 0.918, green: 0.868, blue: 0.800)
    static let ink   = Color(red: 0.075, green: 0.063, blue: 0.110)
    static let faint = Color(red: 0.325, green: 0.290, blue: 0.340)
    static let track = Color.black.opacity(0.14)
    static let good  = Color(red: 0.000, green: 0.390, blue: 0.260)
    static let fault = Color(red: 0.690, green: 0.090, blue: 0.060)
    static let hot   = Color(red: 0.722, green: 0.267, blue: 0.035)
}

/// A strip of paper torn off at the bottom.
struct Torn: Shape {
    var tooth: CGFloat = 8

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let teeth = max(1, (rect.width / tooth).rounded()), step = rect.width / teeth
        path.move(to: rect.origin)
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - step / 2))
        for i in 0..<Int(teeth) {
            let x = rect.maxX - CGFloat(i) * step
            path.addLine(to: CGPoint(x: x - step / 2, y: rect.maxY))
            path.addLine(to: CGPoint(x: x - step, y: rect.maxY - step / 2))
        }
        path.closeSubpath()
        return path
    }
}

/// The paper alone casts the shadow, not the words printed on it. A running ticket glows from the lamp above it.
struct Sheet: View {
    let color: Color
    var lit = false

    var body: some View {
        Torn().fill(color)
            .overlay { if lit { Torn().fill(LinearGradient(colors: [Night.orange.opacity(0.38), .clear], startPoint: .top, endPoint: .init(x: 0.5, y: 0.42))).blendMode(.multiply) } }
            .shadow(color: lit ? Night.orange.opacity(0.75) : .clear, radius: 20)
            .shadow(color: .black.opacity(0.55), radius: 9, y: 7)
    }
}

struct TicketRail: View {
    @EnvironmentObject var model: PassModel
    let jobs: [Job]?
    let cooking: Bool
    let width: CGFloat
    let open: (Job) -> Void
    @State private var offset: CGFloat = 0
    /// The failed ticket that the button went to last.
    @State private var shown: String?

    private let gap: CGFloat = 14
    private let walkIn = "walk-in"

    var body: some View {
        ScrollViewReader { reader in
            VStack(spacing: 0) {
                rail(reader)
                    .frame(minHeight: Wall.edge - Wall.rail.lowerBound, alignment: .top)
                    .overlay(alignment: .bottomTrailing) { if !crowded { burnt(reader) } }
                if crowded { burntRow(reader) }
            }
        }
    }

    private func rail(_ reader: ScrollViewProxy) -> some View {
        ZStack(alignment: .top) {
            if let jobs, !jobs.isEmpty || model.stranger != nil {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: gap) {
                        if let app = model.stranger { WalkIn(app: app, samples: model.history).id(walkIn) }
                        ForEach(jobs) { job in
                            Button { open(job) } label: { Ticket(job: job) }
                                .buttonStyle(Hanging())
                                .help("Open \(job.name)")
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 10)
                    .padding(.bottom, 24)
                    .background { GeometryReader { Color.clear.preference(key: Slid.self, value: -$0.frame(in: .named("rail")).minX) } }
                }
                .coordinateSpace(name: "rail")
                .onPreferenceChange(Slid.self) { offset = $0 }
                .overlay(alignment: .topTrailing) { more(jobs, reader) }
                .overlay(alignment: .topLeading) {
                    if offset > 40 { arrow("chevron.left") { withAnimation { reader.scrollTo(model.stranger == nil ? jobs[0].id : walkIn, anchor: .leading) } } }
                }
            } else {
                Blank(loading: jobs == nil).padding(.top, 10)
            }
            Kitchenette(cooking: cooking, width: width, rail: true)
                .frame(height: Wall.rail.upperBound - Wall.rail.lowerBound)
                .shadow(color: .black.opacity(0.6), radius: 5, y: 5)
                .accessibilityHidden(true)
        }
    }

    private struct Slid: PreferenceKey {
        static let defaultValue: CGFloat = 0
        static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
    }

    /// Failed jobs past the right edge. The button hangs below the tickets, so it never seems to belong to one of them.
    @ViewBuilder private func burnt(_ reader: ScrollViewProxy) -> some View {
        let failed = past(jobs ?? [], offset).filter(\.bad)
        if !failed.isEmpty {
            Button { show(failed, reader) } label: {
                HStack(spacing: 6) {
                    Text(burntName(failed)).lineLimit(1).truncationMode(.middle)
                    Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold))
                }
            }
            .buttonStyle(NeonButton(color: Night.scarlet, solid: true))
            .frame(maxWidth: 220, alignment: .trailing)
            .help(failed.count == 1 ? "Open \(failed[0].name)" : "Show the next ticket that failed")
            .padding(.trailing, 14).padding(.bottom, 20)
        }
    }

    private func burntName(_ failed: [Job]) -> String { failed.count == 1 ? "\(failed[0].name) failed" : "\(failed.count) jobs failed" }

    /// Opens the job that failed. When there are more, each click goes to the next one along the rail, then back to the first.
    private func show(_ failed: [Job], _ reader: ScrollViewProxy) {
        if failed.count == 1 { return open(failed[0]) }
        let all = (jobs ?? []).filter(\.bad), last = all.firstIndex { $0.id == shown }
        let next = last.map { all[($0 + 1) % all.count] } ?? failed[0]
        shown = next.id
        withAnimation { reader.scrollTo(next.id, anchor: .center) }
    }

    /// Whether a running ticket, which reaches down to the counter, can be where that button hangs. It does not depend on how far the rail
    /// has been scrolled, so nothing jumps while it moves.
    private var crowded: Bool {
        let jobs = jobs ?? [], room = width - 244
        return past(jobs, 0).contains(where: \.bad) && zip(jobs, ends(jobs)).contains { $0.active && $1 > room }
    }

    /// The same button as a line of its own under the counter.
    private func burntRow(_ reader: ScrollViewProxy) -> some View {
        let failed = past(jobs ?? [], 0).filter(\.bad)
        return Button { show(failed, reader) } label: {
            HStack(spacing: 7) {
                Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 11)).foregroundStyle(Night.scarlet)
                Text(burntName(failed)).truncationMode(.middle)
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold)).foregroundStyle(Night.scarlet)
            }
            .font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Night.ink).lineLimit(1)
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity, minHeight: 36)
            .background(LinearGradient(colors: [Night.scarlet.opacity(0.10), Night.scarlet.opacity(0.26)], startPoint: .top, endPoint: .bottom))
            .background(Fascia.glass)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pointing()
        .help(failed.count == 1 ? "Open \(failed[0].name)" : "Show the next ticket that failed")
    }

    /// More tickets past the right edge.
    @ViewBuilder private func more(_ jobs: [Job], _ reader: ScrollViewProxy) -> some View {
        let hidden = past(jobs, offset)
        if let next = hidden.first {
            ZStack(alignment: .topTrailing) {
                LinearGradient(colors: [.clear, Night.sky.opacity(0.92)], startPoint: .leading, endPoint: .trailing)
                    .frame(width: 72, height: 330)
                    .mask(LinearGradient(stops: [.init(color: .black, location: 0.6), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
                    .allowsHitTesting(false)
                arrow("chevron.right") { withAnimation { reader.scrollTo(next.id, anchor: .leading) } }
            }
        }
    }

    private func past(_ jobs: [Job], _ offset: CGFloat) -> [Job] {
        zip(jobs, ends(jobs)).filter { $1 > offset + width + 30 }.map(\.0)
    }

    /// Where each ticket ends on the rail.
    private func ends(_ jobs: [Job]) -> [CGFloat] {
        var x: CGFloat = 24 + (model.stranger == nil ? 0 : WalkIn.width + gap)
        return jobs.map { job in
            defer { x += (job.active ? 330 : 196) + gap }
            return x + (job.active ? 330 : 196)
        }
    }

    private func arrow(_ symbol: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Image(systemName: symbol).font(.system(size: 14, weight: .bold)).frame(minWidth: 14, minHeight: 30)
        }
        .buttonStyle(NeonButton(color: Night.cobalt, solid: true, tight: true))
        .help("Show the other tickets")
        .padding(.top, 84).padding(.horizontal, 8)
    }
}

/// Work on the Grill that did not come through `cook grill run`. The Pass only knows that it is there.
struct WalkIn: View {
    static let width: CGFloat = 260
    let app: String
    let samples: [Sample]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(app.capitalized).font(.system(size: 17, weight: .semibold))
                Text("Started outside CookOS\nProgress unavailable").font(.system(size: 12)).foregroundStyle(Paper.faint).lineSpacing(1)
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("GPU" + (samples.last.map { " " + Say.percent($0.busy) } ?? "")).font(.system(size: 13, weight: .semibold)).monospacedDigit()
                    Spacer(minLength: 4)
                    Text(samples.reach).font(.system(size: 12)).foregroundStyle(Paper.faint)
                }
                Printout(samples: samples).frame(height: 40)
            }
        }
        .foregroundStyle(Paper.ink)
        .padding(.horizontal, 14)
        .padding(.top, 30)
        .padding(.bottom, 18)
        .frame(width: Self.width, alignment: .leading)
        .background { Sheet(color: Paper.fresh, lit: true) }
        .help("Jobs sent with cook grill run show their progress here")
        .accessibilityElement(children: .combine)
    }
}

/// A ticket slides down a little under the pointer, as if about to be pulled.
struct Hanging: ButtonStyle {
    @State private var over = false
    @Environment(\.accessibilityReduceMotion) private var still

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .offset(y: over && !still ? 4 : 0)
            .brightness(configuration.isPressed ? -0.05 : 0)
            .animation(still ? nil : .easeOut(duration: 0.14), value: over)
            .onHover { over = $0 }
    }
}

/// GPU load over time in the printer's one ink.
private struct Printout: View {
    let samples: [Sample]
    var body: some View {
        Canvas { draw, size in
            func y(_ part: Double) -> CGFloat { 1 + (size.height - 2) * (1 - part) }
            for run in samples.runs {
                let points = run.map { CGPoint(x: size.width * samples.place($0), y: y($0.busy)) }
                var line = Path(), area = Path()
                line.addLines(points)
                area.addLines([CGPoint(x: points[0].x, y: y(0))] + points + [CGPoint(x: points.last!.x, y: y(0))])
                draw.fill(area, with: .color(Paper.ink.opacity(0.15)))
                draw.stroke(line, with: .color(Paper.ink), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
            }
            draw.fill(Path(CGRect(x: 0, y: size.height - 1, width: size.width, height: 1)), with: .color(Paper.ink.opacity(0.45)))
        }
        .accessibilityHidden(true)
    }
}

struct Ticket: View {
    let job: Job
    private var wide: Bool { job.active }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline) {
                    Text(job.name).font(.system(size: wide ? 17 : 14, weight: .semibold)).lineLimit(1)
                    Spacer(minLength: 8)
                    Text(Say.moment(job.started)).font(.system(size: 11.5)).foregroundStyle(Paper.faint).fixedSize()
                }
                Text(Say.what(job)).font(.system(size: 12)).foregroundStyle(Paper.faint).lineLimit(1).minimumScaleFactor(0.85).truncationMode(.middle)
            }
            if job.kind == "render", wide || job.preview?.isEmpty == false {
                Frame(path: job.preview, mark: job.image, waiting: job.stage == "running" ? "No frame yet" : nil)
            } else if wide, let last = job.last, !last.isEmpty {
                Text(last)
                    .font(.system(size: 10.5, design: .monospaced))
                    .lineLimit(4)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            if wide { going } else { over }
        }
        .foregroundStyle(Paper.ink)
        .padding(.horizontal, 14)
        .padding(.top, 30)
        .padding(.bottom, 18)
        .frame(width: wide ? 330 : 196, alignment: .leading)
        .background(alignment: .top) {
            Sheet(color: wide ? Paper.fresh : Paper.old, lit: wide)
            if !wide { stub.frame(height: 6).padding(.top, 14).frame(maxHeight: .infinity, alignment: .top) }        // Just below the rail: how it ended, seen from afar.
        }
        .contentShape(Torn())
        .rotationEffect(.degrees(wide ? 0 : tilt), anchor: .top)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(job.name). \(wide ? [Say.stage(job), Say.ready(job)].compactMap { $0 }.joined(separator: ". ") : Say.ending(job))")
        .accessibilityAddTraits(.isButton)
    }

    private var stub: Color {
        switch job.stage {
        case "done": return Night.mint
        case "stopped": return Night.orange
        default: return Night.scarlet
        }
    }

    /// Paper never hangs quite straight. Each ticket keeps its own angle.
    private var tilt: Double { Double(job.id.utf8.reduce(7) { ($0 &* 31 &+ Int($1)) % 1009 }) / 1009 * 2.4 - 1.2 }

    private var going: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(Say.stage(job)).font(.system(size: 15, weight: .semibold))
                Spacer()
                if job.stage == "running", let part = job.fraction {
                    Text(Say.percent(part)).font(.system(size: 24, weight: .heavy)).foregroundStyle(Paper.hot).monospacedDigit()
                }
            }
            if job.stage == "running", let part = job.fraction {
                Bar(part: part, tube: .alarm, track: Paper.track, height: 9)
            }
            HStack(alignment: .firstTextBaseline) {
                Text(job.stage == "running" ? job.detail ?? "Started \(Say.time(job.ran ?? job.started))" : "")
                Spacer(minLength: 8)
                if let ready = Say.ready(job) { Text(ready).foregroundStyle(Paper.ink).fontWeight(.medium) }
            }
            .font(.system(size: 11.5))
            .foregroundStyle(Paper.faint)
            .monospacedDigit()
            .lineLimit(1)
        }
    }

    private var over: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(Say.ending(job))
                .font(.system(size: 12, weight: job.bad ? .semibold : .medium))
                .foregroundStyle(job.bad ? Paper.fault : job.stage == "done" ? Paper.good : Paper.ink)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Stamp(job: job).frame(maxWidth: .infinity, alignment: .trailing)
        }
    }
}

/// The newest frame of a render. ImageIO makes the thumbnail, so 4K and EXR files stay cheap.
struct Frame: View {
    let path: String?
    let mark: String?
    let waiting: String?
    @State private var picture: NSImage?

    init(path: String?, mark: String?, waiting: String?) {
        self.path = path
        self.mark = mark
        self.waiting = waiting
        _picture = State(initialValue: Self.load(path))
    }

    var body: some View {
        Color.black.opacity(picture == nil ? 0.09 : 1)
            .aspectRatio(shape, contentMode: .fit)
            .overlay {
                if let picture {
                    Image(nsImage: picture).resizable().scaledToFit()
                } else if let waiting {
                    Text(waiting).font(.system(size: 11.5)).foregroundStyle(Paper.faint)
                }
            }
            .clipped()
            .accessibilityHidden(true)
            .task(id: "\(path ?? "") \(mark ?? "") \(Self.changed(path))") { picture = Self.load(path) ?? picture }
    }

    /// The picture's own shape, within reason.
    private var shape: CGFloat { picture.map { min(2.6, max(1.7, $0.size.width / max(1, $0.size.height))) } ?? 16 / 9 }

    private static func changed(_ path: String?) -> Double {
        guard let path, !path.isEmpty else { return 0 }
        let about = try? FileManager.default.attributesOfItem(atPath: path)
        return (about?[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
    }

    private static var kept: [String: (Double, NSImage)] = [:]

    private static func load(_ path: String?) -> NSImage? {
        guard let path, !path.isEmpty else { return nil }
        let at = changed(path)
        if let (when, image) = kept[path], when == at { return image }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                        kCGImageSourceThumbnailMaxPixelSize: 720]
        guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let made = NSImage(cgImage: image, size: .zero)
        if kept.count > 60 { kept.removeAll() }
        kept[path] = (at, made)
        return made
    }
}

/// Nothing on the rail yet: a blank ticket that says how to fill it.
struct Blank: View {
    let loading: Bool
    private let example = "cook grill run blender -b scene.blend -a"

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(loading ? "Reading the tickets" : "No jobs yet").font(.system(size: 17, weight: .semibold))
            if !loading {
                Text("Send one to the Grill from any project folder. It shows up here while it runs.")
                    .font(.system(size: 12.5))
                    .fixedSize(horizontal: false, vertical: true)
                Text(example).font(.system(size: 11, design: .monospaced)).foregroundStyle(Paper.faint)
                CopyButton(title: "Copy example", text: example, color: Paper.ink)
            }
        }
        .foregroundStyle(Paper.ink)
        .padding(.horizontal, 14)
        .padding(.top, 30)
        .padding(.bottom, 18)
        .frame(width: 330, alignment: .leading)
        .background { Sheet(color: Paper.fresh, lit: true) }
        .padding(.horizontal, 24)
        .padding(.bottom, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct CopyButton: View {
    let title, text: String
    var color = Night.cyan
    @State private var copied = false

    var body: some View {
        Button {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            copied = true
            Task { try? await Task.sleep(for: .seconds(1.5)); copied = false }
        } label: {
            Text(copied ? "Copied" : title).font(.system(size: 12, weight: .semibold)).foregroundStyle(color)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// One ticket pulled off the rail, with everything the job has printed lately.
struct JobSheet: View {
    @EnvironmentObject var model: PassModel
    @Environment(\.dismiss) private var dismiss
    let id: String
    @State private var lines: [String] = []
    @State private var asking = false

    var body: some View {
        if let job = model.jobs?.first(where: { $0.id == id }) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    NeonText(text: job.name, color: Night.scarlet, size: 22)
                    Spacer()
                    Text(job.active ? [Say.stage(job), Say.ready(job)].compactMap { $0 }.joined(separator: ". ") : Say.ending(job))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(job.bad ? Night.scarlet : Night.cyan)
                        .monospacedDigit()
                }
                Text(job.line)
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(Night.soft)
                    .textSelection(.enabled)
                    .lineLimit(4)
                ScrollView {
                    Text(lines.isEmpty ? "It has not printed anything yet." : lines.joined(separator: "\n"))
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(Night.ink)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        .padding(12)
                }
                .defaultScrollAnchor(.bottom)
                .background(Color.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 6))
                HStack(spacing: 18) {
                    Button("Open folder") { NSWorkspace.shared.open(URL(fileURLWithPath: job.folder)) }
                    CopyButton(title: "Copy command", text: "cook grill run \(job.line)")
                    if job.active { Button("Stop job") { asking = true }.foregroundStyle(Night.scarlet) }
                    Spacer()
                    Button("Close") { dismiss() }.keyboardShortcut(.cancelAction)
                }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Night.cyan)
            }
            .padding(20)
            .frame(width: 720, height: 480)
            .background {
                ZStack {
                    Night.glass
                    RadialGradient(colors: [Night.scarlet.opacity(0.28), .clear], center: .topLeading, startRadius: 0, endRadius: 460)
                    RadialGradient(colors: [Night.cobalt.opacity(0.34), .clear], center: .bottomTrailing, startRadius: 0, endRadius: 520)
                }
            }
            .task(id: job.last) { lines = Self.tail(job.log) }
            .confirmationDialog("Stop \(job.name)?", isPresented: $asking) {
                Button("Stop job", role: .destructive) { model.stop(job) }
            } message: {
                Text("The Grill ends it right away. Files it already made stay on the Grill and do not come back here.")
            }
        }
    }

    private static func tail(_ log: URL) -> [String] {
        guard let file = try? FileHandle(forReadingFrom: log) else { return [] }
        defer { try? file.close() }
        let end = (try? file.seekToEnd()) ?? 0
        try? file.seek(toOffset: end > 48_000 ? end - 48_000 : 0)
        let text = String(decoding: (try? file.readToEnd()) ?? Data(), as: UTF8.self)
        return text.split(whereSeparator: \.isNewline).suffix(250).map(String.init)
    }
}
