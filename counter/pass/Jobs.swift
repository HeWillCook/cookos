import AppKit
import SwiftUI

/// What the window can put in front of everything else.
enum Open: Identifiable, Equatable {
    case job(String), agent(String), agents
    var id: String { switch self { case .job(let id): id; case .agent(let id): "agent \(id)"; case .agents: "agents" } }
}

/// The frame every job card has.
private struct Card: ViewModifier {
    var color: Color?
    func body(content: Content) -> some View {
        content
            .background(Ink.card, ignoresSafeAreaEdges: [])
            .clipShape(RoundedRectangle(cornerRadius: 3))
            .overlay { RoundedRectangle(cornerRadius: 3).strokeBorder(color ?? Color(hex: 0x262D3A), lineWidth: 1).allowsHitTesting(false) }
    }
}

/// How far a job is: one tick for every frame, or a plain bar. When nobody can know, a light that goes along gray dashes: at work, but no amount.
struct Progress: View {
    let job: Job
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        if job.fraction == nil, job.stage == "running", !still {
            TimelineView(.periodic(from: .now, by: 0.5)) { bar(Int($0.date.timeIntervalSinceReferenceDate * 2)) }
        } else { bar(nil) }
    }

    private func bar(_ beat: Int?) -> some View {
        Canvas { draw, size in
            let part = job.fraction ?? 0
            if let steps = job.steps, steps.count == 2, steps[1] > 1, Double(steps[1]) <= size.width / 1.5 {
                let each = size.width / CGFloat(steps[1])
                for i in 0..<steps[1] {
                    let done = i < steps[0], now = i == steps[0], box = CGRect(x: CGFloat(i) * each, y: 2, width: max(0.9, each * 0.62), height: size.height - 4)
                    draw.fill(Path(box), with: .color(done ? Ink.work : now && each < 6 ? Ink.work.opacity(0.5) : Color.white.opacity(now ? 0 : 0.24)))
                    // Under way, but not there yet.
                    if now, each >= 6 { draw.stroke(Path(box.insetBy(dx: 0.75, dy: 0.75)), with: .color(Ink.work), lineWidth: 1.5) }
                }
            } else if job.fraction != nil {
                draw.fill(Path(CGRect(x: 0, y: 3, width: size.width, height: size.height - 6)), with: .color(Ink.track))
                draw.fill(Path(CGRect(x: 0, y: 3, width: max(2, size.width * part), height: size.height - 6)), with: .color(Ink.work))
            } else {
                let count = Int(size.width / 10)
                for i in 0...count {
                    let lit = beat.map { ($0 - i) % (count + 1) }.map { (0..<3).contains($0) } ?? false
                    draw.fill(Path(CGRect(x: Double(i) * 10, y: 3, width: 5, height: size.height - 6)), with: .color(lit ? Ink.work : Color.white.opacity(0.24)))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// The running job: a big picture of the work, and where it is.
struct Lead: View {
    @EnvironmentObject var model: PassModel
    let job: Job
    /// The picture is on top.
    let tall: Bool
    /// How wide the picture is when it is beside the words.
    let look: CGFloat
    /// There is room for the end of its log.
    var log = false

    var body: some View {
        Button { model.open = .job(job.id) } label: {
            let layout = tall ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
            layout {
                Look(job: job)
                    .frame(width: tall ? nil : look).frame(minHeight: 160, maxHeight: tall ? 220 : .infinity)
                    .overlay(alignment: .bottomLeading) { Caption(job: job) }
                    .overlay(alignment: tall ? .bottom : .trailing) { Rectangle().fill(Ink.line).frame(width: tall ? nil : 1, height: tall ? 1 : nil) }
                words.padding(.horizontal, 16).padding(.vertical, 9)
                    .frame(minWidth: 0, maxWidth: .infinity, minHeight: tall ? 160 : 157, maxHeight: .infinity, alignment: .topLeading)
            }
            .modifier(Card())
        }
        .buttonStyle(RowStyle())
        .help("Open \(job.name)")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Say.brief(job))
        .accessibilityAddTraits(.isButton)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Key(sign: .kind(job), size: 24).alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 6 }.padding(.trailing, 3)
                Text(job.name).font(Face.card).foregroundStyle(Ink.ink).lineLimit(2).minimumScaleFactor(0.85).fixedSize(horizontal: false, vertical: true)
                Leads()
            }
            Text("\(Say.program(job)) on the Grill, started \(Say.moment(job.ran ?? job.started))").foregroundStyle(Ink.soft).minimumScaleFactor(0.85).padding(.top, 4)
            let into = job.into.map { "Saves to \($0)" }
            ViewThatFits(in: .horizontal) {
                if let into, job.by != nil { HStack(spacing: 5) { Text("\(into),"); Sender(job: job, lead: "sent by") } }
                VStack(alignment: .leading, spacing: 2) { if let into { Text(into) }; Sender(job: job).minimumScaleFactor(0.85) }
            }
            .foregroundStyle(Ink.soft).padding(.top, 2)
            // How far it is stays near its name, also when the card is tall.
            Spacer(minLength: 8).frame(maxHeight: 30)
            HStack(alignment: .bottom) {
                if job.stage == "running", let part = job.fraction {
                    Text(Say.percent(part)).font(Face.big).foregroundStyle(model.doubt(job) == nil ? Ink.work : Ink.soft)
                } else {
                    Text(Say.doing(job)).font(Face.card).foregroundStyle(Ink.work)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 1) { finish }
            }
            Progress(job: job).frame(height: 14).padding(.top, 10)
            HStack {
                Text(job.stage == "running" ? Say.label(job) : "").foregroundStyle(Ink.ink)
                Spacer(minLength: 8)
                Text(job.detail ?? "").foregroundStyle(Ink.soft)
            }
            .padding(.top, 8)
            if log, job.preview?.isEmpty == false || job.curve != nil {
                Text("What it printed last").font(Face.small).foregroundStyle(Ink.soft).padding(.top, 14).padding(.bottom, 4)
                Lines(job: job).frame(maxHeight: .infinity).glass()
            } else if !tall, let last = job.last, !last.isEmpty {
                Spacer(minLength: 8)
                Text("Printed last").font(Face.small).foregroundStyle(Ink.soft)
                Text(last).font(Face.code).foregroundStyle(Ink.soft).lineLimit(2).padding(.top, 2)
            }
        }
        .font(Face.text)
        .lineLimit(1)
    }

    @ViewBuilder private var finish: some View {
        let strong = Face.make(14, 600)
        if let doubt = model.doubt(job) {
            Text(doubt).font(strong).foregroundStyle(Ink.look)
            Text("This may be out of date").foregroundStyle(Ink.soft)
        } else if let why = model.stalled(job) {
            Text(why).font(strong).foregroundStyle(Ink.look)
            Text("It may be stuck").foregroundStyle(Ink.soft)
        } else if let due = model.due(job), let ready = model.ready(job) {
            let left = due - Date().timeIntervalSince1970
            Text(ready).font(strong).foregroundStyle(job.guess ? Ink.soft : Ink.ink)
            if job.guess { Text("A guess from last time").foregroundStyle(Ink.soft) }
            else if left >= 60 {
                // The work and its files are done at two different moments.
                Text(job.back.map { "Files here about \(Say.clock(due + $0))" } ?? "\(Say.rough(left)) left, then files").foregroundStyle(Ink.soft)
            }
        } else if model.late(job) {
            Text("Later than expected").font(strong).foregroundStyle(Ink.look)
            Text("Its last estimate has passed").foregroundStyle(Ink.soft)
        } else if job.stage == "running" {
            Text("No finish time").font(strong).foregroundStyle(Ink.soft)
            if job.detail == nil { Text("It does not say how far it is").foregroundStyle(Ink.soft) }
        }
    }
}

/// A row that opens something says so before the pointer gets there: here, or in another app.
struct Leads: View {
    var out = false
    var body: some View {
        Image(systemName: out ? "arrow.up.right" : "chevron.right").font(.system(size: 8, weight: .bold)).foregroundStyle(Ink.calm.opacity(0.85)).accessibilityHidden(true)
    }
}

/// Which frame the picture is, because fetching one can fall behind the work.
struct Caption: View {
    let job: Job
    var body: some View {
        if job.active, job.preview?.isEmpty == false, let frame = Say.frame(job.shows) {
            Text("Preview: \(frame.prefix(1).lowercased() + frame.dropFirst())").font(Face.small).foregroundStyle(Ink.ink).padding(.horizontal, 6).padding(.vertical, 2).background(.black.opacity(0.72)).padding(6)
        }
    }
}

/// A tick, a cross or a stop.
struct Mark: View {
    let job: Job
    var body: some View {
        Image(systemName: job.unsure ? "questionmark" : job.bad ? "xmark" : job.stage == "done" ? "checkmark" : job.active ? "play.fill" : job.waiting ? "clock" : "stop.fill")
            .font(.system(size: 12, weight: .bold)).foregroundStyle(job.unsure ? Ink.look : job.bad ? Ink.fail : job.stage == "done" ? Ink.good : job.active ? Ink.work : Ink.soft)
            .accessibilityHidden(true)
    }
}

/// What a job looks like: its newest picture, the loss of a model in training, or the last lines it printed.
struct Look: View {
    let job: Job

    var body: some View {
        if job.preview?.isEmpty == false {
            Shot(path: job.preview, mark: job.image)
        } else if let curve = job.curve {
            Curve(values: curve, newest: job.loss, partial: job.partial == true).background(Color(hex: 0x05070B))
        } else if job.kind == "render", job.active {
            Text(job.image?.isEmpty == false ? "Fetching the first picture" : "The first picture shows here").font(Face.small).foregroundStyle(Ink.soft).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color(hex: 0x05070B))
        } else {
            Lines(job: job)
        }
    }
}

/// The last lines of a log.
struct Lines: View {
    let job: Job
    @State private var lines: [String]

    init(job: Job) {
        self.job = job
        _lines = State(initialValue: Log.tail(job.log, 10))
    }

    var body: some View {
        Color(hex: 0x05070B).overlay(alignment: .bottomLeading) {
            Text(lines.isEmpty ? "It has not printed anything yet." : lines.joined(separator: "\n"))
                .font(Face.code).foregroundStyle(Ink.soft).lineSpacing(2).lineLimit(nil)
                .fixedSize(horizontal: true, vertical: true)
                .padding(12)
        }
        .clipped()
        .accessibilityHidden(true)
        .task(id: job.last) { lines = Log.tail(job.log, 10) }
    }
}

enum Log {
    static func tail(_ log: URL, _ count: Int) -> [String] {
        guard let file = try? FileHandle(forReadingFrom: log) else { return [] }
        defer { try? file.close() }
        let end = (try? file.seekToEnd()) ?? 0
        try? file.seek(toOffset: end > 48_000 ? end - 48_000 : 0)
        let text = String(decoding: (try? file.readToEnd()) ?? Data(), as: UTF8.self)
        return text.split(whereSeparator: \.isNewline).suffix(count).map(String.init)
    }
}

/// A picture from a job. ImageIO makes the thumbnail, so 4K files stay cheap.
struct Shot: View {
    let path: String?
    var mark: String?
    /// Small pictures fill their place whatever their shape.
    var fill = false
    @State private var picture: NSImage?

    init(path: String?, mark: String? = nil, fill: Bool = false) {
        self.fill = fill
        self.path = path
        self.mark = mark
        _picture = State(initialValue: Self.load(path))
    }

    var body: some View {
        Color.black
            .overlay {
                if let picture {
                    Image(nsImage: picture).resizable().interpolation(.high).aspectRatio(contentMode: fill ? .fill : .fit)
                }
            }
            .clipped()
            .accessibilityHidden(true)
            .task(id: "\(path ?? "") \(mark ?? "") \(Self.changed(path))") { picture = Self.load(path) ?? picture }
    }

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
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 960]
        guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let made = NSImage(cgImage: image, size: .zero)
        if kept.count > 60 { kept.removeAll() }
        kept[path] = (at, made)
        return made
    }
}

/// One finished job: what it is called, what it made and when. With room to spare the picture is on top.
struct JobRow: View {
    let job: Job
    var wide = false, tall = false

    var body: some View {
        let layout = tall ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 10))
        layout {
            Group {
                if job.preview?.isEmpty == false { Shot(path: job.preview, mark: job.image, fill: true) } else { Color(hex: 0x0B0D12).overlay { job.sort.sign.color.opacity(job.bad ? 0 : 0.10) }.overlay { blank } }
            }
            .frame(width: tall ? nil : 63, height: tall ? nil : 42).frame(maxWidth: tall ? .infinity : nil, maxHeight: tall ? .infinity : nil)
            .overlay(alignment: .bottom) { if tall { Rectangle().fill(job.bad ? Ink.fail : job.sort.sign.color).frame(height: 2) } }
            .clipShape(RoundedRectangle(cornerRadius: 2))
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 5) {
                    Glyph(sign: .kind(job), size: 13)
                    Text(job.name).font(wide ? Face.strong : Face.smallStrong).foregroundStyle(Ink.ink).lineLimit(wide || tall ? 1 : 2).minimumScaleFactor(0.85)
                }
                if let fate = job.fate, job.stage == "done" {
                    ViewThatFits(in: .horizontal) {
                        Text("\(what), ").foregroundStyle(Ink.soft) + Text(fate).foregroundStyle(Ink.look)
                        Text(fate.prefix(1).capitalized + fate.dropFirst()).foregroundStyle(Ink.look)
                    }
                    .font(Face.small)
                } else {
                    ViewThatFits(in: .horizontal) {
                        Text(about)
                        Text(what)
                    }
                    .font(Face.small).foregroundStyle(job.unsure ? Ink.look : job.bad ? Ink.fail : job.active ? Ink.work : Ink.soft)
                }
            }
            if !tall { Spacer(minLength: 0) }
            if tall { Text("\(Say.moment(job.ended ?? job.started)), \(job.stage == "stopped" || job.bad ? "after" : "took") \(Say.took(job))").font(Face.small).foregroundStyle(Ink.soft) }
            if wide { Text(job.over ? "\(Say.moment(job.ended ?? job.started)), \(Say.took(job))" : "\(job.waiting ? "Sent" : "Started") \(Say.moment(job.ran ?? job.started))").font(Face.small).foregroundStyle(Ink.soft) }
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }

    /// Without a picture: what kind of thing it made, or the words it failed with.
    @ViewBuilder private var blank: some View {
        if tall, job.bad {
            Text(Say.ending(job)).font(Face.small).foregroundStyle(Ink.fail).lineLimit(4).multilineTextAlignment(.leading).padding(10).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else if !job.bad, job.over, job.stage != "stopped" {
            Glyph(sign: .kind(job), size: tall ? 38 : 20)
        } else { Mark(job: job) }
    }

    @MainActor private var going: String {
        let model = PassModel.shared
        if job.waiting { return model.turn(job) }
        return [Say.stage(job), job.fraction.map(Say.percent), model.stalled(job) ?? model.ready(job)].compactMap { $0 }.joined(separator: ", ")
    }
    @MainActor private var what: String { !job.over ? going : job.unsure ? (wide ? Say.ending(job) : "End not confirmed") : job.bad ? (wide ? Say.ending(job) : "Failed") : job.stage == "stopped" ? "Stopped" : Say.files(job) }
    @MainActor private var about: String { wide || tall || !job.over ? what : "\(what), \(Say.moment(job.ended ?? job.started))" }
}

