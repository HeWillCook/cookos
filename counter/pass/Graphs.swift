import SwiftUI

/// Something that changes fast, over the past two hours or as much of them as there is.
struct Trace: Identifiable {
    let name: String
    /// Which number of a reading it draws, and the number that fills its height.
    let index: Int
    let top: Double
    /// A height worth knowing, drawn as a faint line.
    var mark: Double?
    var marked = ""
    /// What it measures always has the same color.
    var color = Ink.calm
    let say: (Double) -> String
    var id: String { name }
}

struct Span: Equatable {
    let from, to: Date
    var length: Double { max(1, to.timeIntervalSince(from)) }
    func place(_ date: Date) -> Double { date.timeIntervalSince(from) / length }

    /// Round times to mark, as many as there is room for.
    func marks(_ most: Double) -> [Date] {
        let step = [120.0, 300, 600, 900, 1800, 3600, 7200, 10800, 14400, 21600, 28800, 43200].first { length / $0 <= most } ?? 86400
        let zone = Double(TimeZone.current.secondsFromGMT(for: from))            // Round hours of this time zone.
        let first = ((from.timeIntervalSinceReferenceDate + zone) / step).rounded(.up) * step - zone
        return stride(from: first, to: to.timeIntervalSinceReferenceDate, by: step).map(Date.init(timeIntervalSinceReferenceDate:))
    }
}

/// When a job ran, for the lane above the graphs.
struct Run: Identifiable {
    let id, name: String
    let from, to: Date
    let sign: Sign
    var failed = false, active = false
}

/// The moment under the pointer. Every graph shows it, whichever one the pointer is on.
@MainActor
final class Cursor: ObservableObject {
    static let shared = Cursor()
    @Published var at: Date?
}

/// Several graphs over one clock. Point at them to read a moment.
struct Traces: View {
    let readings: [Reading]
    let traces: [Trace]
    let span: Span
    /// When a job ran, in the color of its kind. nil leaves the lane out.
    var jobs: [Run]?
    /// Open the job that was clicked.
    var open: (String) -> Void = { _ in }
    /// How tall each graph is compared to the others.
    var share: [CGFloat] = []
    /// Two readings further apart than this have a gap between them.
    var gap = 75.0
    /// How far past the first or last reading still counts as it.
    var edge = 8.0
    /// Whether the last reading is how things are now. If not, no value is shown as current.
    var live = true
    /// What was going on at a moment.
    var event: (Date) -> String? = { _ in nil }
    var names: CGFloat = 92
    @ObservedObject private var cursor = Cursor.shared

    private let clock: CGFloat = 18, between: CGFloat = 6
    private var head: CGFloat { jobs == nil ? clock : clock + 30 }

    var body: some View {
        GeometryReader { box in
            let wide = max(1, box.size.width - names), heights = heights(box.size.height - head)
            let at = cursor.at.flatMap { $0 >= span.from && $0 <= span.to ? $0 : nil }, near = at.flatMap(near)
            ZStack(alignment: .topLeading) {
                times(wide, at, near)
                if let jobs { lane(jobs, wide).offset(y: clock) }
                ForEach(Array(traces.enumerated()), id: \.element.id) { i, trace in
                    let y = head + heights[..<i].reduce(0, +) + between * CGFloat(i)
                    let now = live ? readings.last?.values[trace.index] : nil
                    let label = heights[i] < 27 ? AnyLayout(HStackLayout(spacing: 5)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
                    label {
                        HStack(spacing: 5) {
                            RoundedRectangle(cornerRadius: 1).fill(trace.color).frame(width: 8, height: 8)
                            Text(trace.name).font(Face.small).foregroundStyle(Ink.soft)
                        }
                        Text(now.map(trace.say) ?? "–").font(Face.strong).foregroundStyle(Ink.ink)
                    }
                    .lineLimit(1)
                    .frame(width: names - 6, height: heights[i], alignment: .leading)
                    .offset(y: y)
                    .accessibilityElement(children: .combine)
                    TracePlot(readings: readings, trace: trace, span: span, gap: gap, live: live).frame(width: wide, height: heights[i]).offset(x: names, y: y)
                    if let at, let value = near?.values[trace.index] {
                        let x = wide * span.place(at), right = x > wide * 0.6
                        Text(trace.say(value)).font(Face.smallStrong).foregroundStyle(Ink.ink)
                            .padding(.horizontal, 4).background(Color.black.opacity(0.75))
                            .frame(width: 90, height: heights[i], alignment: right ? .trailing : .leading)
                            .offset(x: names + x + (right ? -94 : 4), y: y)
                    }
                }
                if let at {
                    Rectangle().fill(Ink.ink.opacity(0.6)).frame(width: 1, height: box.size.height - clock)
                        .offset(x: names + wide * span.place(at), y: clock)
                        .allowsHitTesting(false)
                }
            }
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                if case .active(let point) = phase, point.x > names { cursor.at = span.from.addingTimeInterval(span.length * (point.x - names) / wide) } else { cursor.at = nil }
            }
        }
    }

    /// Every job as a block as long as it took, with its name where that fits.
    private func lane(_ jobs: [Run], _ wide: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            Text("Jobs").font(Face.small).foregroundStyle(Ink.soft).frame(width: names - 6, height: 22, alignment: .leading)
            Rectangle().fill(Ink.track.opacity(0.45)).frame(width: wide, height: 22).offset(x: names)
            ForEach(jobs.filter { $0.to > span.from }) { run in
                let from = wide * max(0, span.place(run.from)), long = max(3, wide * min(1, span.place(run.to)) - from), color = run.failed ? Ink.fail : run.sign.color
                Button { open(run.id) } label: {
                    HStack(spacing: 5) {
                        if long > 22 { Glyph(sign: Sign(file: run.sign.file, symbol: run.sign.symbol, color: .white), size: 12) }
                        if long > 90 { Text(run.name).font(Face.smallStrong).foregroundStyle(.white).lineLimit(1) }
                    }
                    .padding(.horizontal, long > 22 ? 5 : 0)
                    .frame(width: max(2, long - 1), height: 22, alignment: .leading)
                    .background(color.opacity(long > 22 ? 0.42 : 0.9))
                    .overlay(alignment: .bottom) { Rectangle().fill(color).frame(height: 2) }
                    .overlay(alignment: .trailing) { if run.active { Rectangle().fill(Ink.work).frame(width: 3) } }
                    .clipShape(RoundedRectangle(cornerRadius: 2))
                }
                .buttonStyle(.plain).pointing()
                .offset(x: names + from)
                .accessibilityLabel(run.name)
            }
        }
    }

    private func heights(_ all: CGFloat) -> [CGFloat] {
        let share = share.count == traces.count ? share : traces.map { _ in 1 }, sum = share.reduce(0, +)
        return share.map { max(1, (all - between * CGFloat(traces.count - 1)) * $0 / sum) }
    }

    /// The reading at a moment, or nil where nothing was read.
    private func near(_ at: Date) -> Reading? {
        let before = readings.last { $0.at <= at }, after = readings.first { $0.at > at }
        guard let best = [before, after].compactMap({ $0 }).min(by: { abs($0.at.timeIntervalSince(at)) < abs($1.at.timeIntervalSince(at)) }) else { return nil }
        // Inside a gap only the very edge of it counts, like in the line itself.
        let whole = before != nil && after != nil && after!.at.timeIntervalSince(before!.at) <= gap
        return whole || abs(best.at.timeIntervalSince(at)) <= edge ? best : nil
    }

    @ViewBuilder private func times(_ wide: CGFloat, _ at: Date?, _ near: Reading?) -> some View {
        Canvas { draw, size in
            // Over half a day, the same hour comes twice.
            let short: Date.FormatStyle = span.length > 43_200 ? .dateTime.hour() : .dateTime.hour(.defaultDigits(amPM: .omitted)).minute()
            for mark in span.marks(max(1, span.length > 43_200 ? wide / 45 : min(5, wide / 80))) {
                let x = names + wide * span.place(mark)
                draw.fill(Path(CGRect(x: x, y: clock - 4, width: 1, height: size.height - clock + 4)), with: .color(Ink.line))
                if at == nil, x > names + 14, x < size.width - (live ? 66 : 150) {
                    draw.draw(Text(mark.formatted(short)).font(Face.small).foregroundStyle(Ink.soft), at: CGPoint(x: x, y: 5))
                }
            }
        }
        .accessibilityHidden(true)
        HStack(spacing: 8) {
            if let at {
                Text(near == nil ? "No reading" : event(at) ?? "").foregroundStyle(Ink.soft)
                Text(at.formatted(date: .omitted, time: .shortened)).foregroundStyle(Ink.ink)
            } else if live {
                Text("Now").foregroundStyle(Ink.ink)
            } else if let last = readings.last {
                Text("Last reading \(last.at.formatted(date: .omitted, time: .shortened))").foregroundStyle(Ink.look)
            }
        }
        .font(Face.smallStrong).lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .offset(y: -3)
    }

}

/// The same time scale and missing-data rules on the dashboard and the full graphs.
struct TracePlot: View {
    let readings: [Reading]
    let trace: Trace
    let span: Span
    let gap: Double
    let live: Bool

    var body: some View {
        Canvas { draw, size in
            func high(_ value: Double) -> CGFloat { 1 + (size.height - 2) * (1 - min(1, max(0, value / trace.top))) }
            func point(_ reading: Reading) -> CGPoint { CGPoint(x: size.width * span.place(reading.at), y: high(reading.values[trace.index]!)) }
            draw.fill(Path(CGRect(x: 0, y: size.height - 1, width: size.width, height: 1)), with: .color(Ink.line))
            if let mark = trace.mark {
                draw.stroke(Path { $0.move(to: CGPoint(x: 0, y: high(mark))); $0.addLine(to: CGPoint(x: size.width, y: high(mark))) }, with: .color(Ink.soft.opacity(0.45)), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                            }
            let runs = readings.filter { $0.at >= span.from }.runs(trace.index, gap).map { $0.map(point) }
            let color = trace.color
            for points in runs {
                var line = Path(), area = Path()
                line.addLines(points)
                area.addLines([CGPoint(x: points[0].x, y: size.height)] + points + [CGPoint(x: points.last!.x, y: size.height)])
                draw.fill(area, with: .linearGradient(Gradient(colors: [color.opacity(0.50), color.opacity(0.08)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
                draw.stroke(line, with: .color(color), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
            }
            if let mark = trace.mark, !trace.marked.isEmpty {       // Over the line, or a peak would run through the words.
                let words = draw.resolve(Text(trace.marked).font(Face.make(10, 500)).foregroundStyle(Ink.soft)), room = words.measure(in: size), y = high(mark) < 14 ? high(mark) + 1 : high(mark) - room.height - 1
                draw.fill(Path(CGRect(x: 0, y: y, width: room.width + 4, height: room.height)), with: .color(.black.opacity(0.7)))
                draw.draw(words, at: CGPoint(x: 2, y: y), anchor: .topLeading)
            }
            if live, let last = readings.last, last.at >= span.from, last.values.indices.contains(trace.index), last.values[trace.index] != nil {
                let at = point(last)
                draw.fill(Path(ellipseIn: CGRect(x: min(at.x, size.width - 2.6) - 2.6, y: at.y - 2.6, width: 5.2, height: 5.2)), with: .color(color))
            }
        }
        .accessibilityHidden(true)
    }
}

extension [Reading] {
    /// Split at each gap: the machine was off, or nobody was looking.
    func runs(_ index: Int, _ gap: Double) -> [[Reading]] {
        var runs: [[Reading]] = []
        for reading in self where reading.values.indices.contains(index) && reading.values[index] != nil {
            if let before = runs.last?.last, reading.at.timeIntervalSince(before.at) <= gap { runs[runs.count - 1].append(reading) }
            else { runs.append([reading]) }
        }
        return runs
    }
}

/// The loss of a model in training, as the log tells it.
struct Curve: View {
    let values: [Double]
    /// The newest one, as it was printed. Points on the line can stand for several.
    var newest: Double?
    /// The log is too long to read all of it.
    var partial = false

    var body: some View {
        let last = newest ?? values.last ?? 0
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Loss").foregroundStyle(Ink.soft)
                Text(last.formatted(.number.precision(.significantDigits(3)))).font(Face.strong).foregroundStyle(Ink.ink)
                Spacer()
                Text("\(partial ? "Latest part" : "Whole run")\(values.last == last ? "" : ", smoothed"), from \((values.first ?? 0).formatted(.number.precision(.significantDigits(3))))").foregroundStyle(Ink.soft)
            }
            .font(Face.small)
            .help("The loss as the log tells it, from the left when this graph starts to now")
            Canvas { draw, size in
                let high = values.max() ?? 1, low = min(values.min() ?? 0, high * 0.999), step = size.width / CGFloat(max(1, values.count - 1))
                let points = values.enumerated().map { CGPoint(x: CGFloat($0) * step, y: 2 + (size.height - 4) * (high - $1) / (high - low)) }
                var line = Path(), area = Path()
                line.addLines(points)
                area.addLines([CGPoint(x: 0, y: size.height)] + points + [CGPoint(x: size.width, y: size.height)])
                draw.fill(area, with: .linearGradient(Gradient(colors: [Hue.lime.opacity(0.45), Hue.lime.opacity(0.06)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
                draw.stroke(line, with: .color(Hue.lime), style: StrokeStyle(lineWidth: 1.6, lineJoin: .round))
            }
        }
        .padding(12)
        .accessibilityElement(children: .combine)
    }
}
