import SwiftUI

// What the agents did on every machine: the last day thread by thread, and two weeks of hours and tokens by model maker.

struct WorkPlate: View {
    @EnvironmentObject var model: PassModel
    let width: CGFloat
    @State private var more = false
    private static let few = 11

    var body: some View {
        Plate(cut: 5, lit: Lit(hue: Brand.cobalt)) {
            let hours = model.hours, lanes = model.lanes, days = Day.last(14, hours)
            let used = Makers.all.filter { maker in hours.contains { $0.maker == maker } || lanes.contains { $0.spans.contains { $0.maker == maker } } }
            VStack(alignment: .leading, spacing: 6) {
                // Narrow, the colors go on their own line under the name.
                let head = width >= 700 ? AnyLayout(HStackLayout(spacing: 14)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                head {
                    HStack(spacing: 10) {
                        Key(sign: Sign(symbol: "chart.bar.xaxis", color: Brand.cobalt), size: 20)
                        Text("Agent work").font(Face.name).foregroundStyle(Ink.ink).fixedSize()
                        if let old = model.stale("record") { Text("This Mac's part is \(old) old").font(Face.small).foregroundStyle(Ink.look) }
                    }
                    if width >= 700 { Spacer(minLength: 0) }
                    HStack(spacing: 14) {
                        ForEach(used, id: \.self) { maker in
                            HStack(spacing: 5) {
                                RoundedRectangle(cornerRadius: 1).fill(Makers.color(maker)).frame(width: 9, height: 9)
                                Text(Makers.name(maker)).font(Face.small).foregroundStyle(Ink.soft)
                            }
                            .fixedSize()
                        }
                    }
                }
                .lineLimit(1)
                if model.record == nil && lanes.isEmpty {
                    Note(text: "Reading what the agents did").padding(12).frame(maxWidth: .infinity, alignment: .leading).glass()
                } else {
                    let total = hours.filter { $0.at >= days.first!.start }
                    let tokens = total.reduce(0) { $0 + $1.tokens }, cached = total.reduce(0) { $0 + $1.cached }
                    // Wide, the two weeks stand beside the last day. Narrower, under it.
                    let beside = width >= 1100
                    let outer = beside ? AnyLayout(HStackLayout(alignment: .top, spacing: 6)) : AnyLayout(VStackLayout(spacing: 6))
                    let inner = !beside && width >= 620 ? AnyLayout(HStackLayout(spacing: 6)) : AnyLayout(VStackLayout(spacing: 6))
                    outer {
                        timeline(lanes, width: beside ? width - 450 : width).glass()
                        inner {
                            Bars(title: "Hours", total: Self.hours(total.reduce(0) { $0 + $1.seconds }), note: "14 days",
                                 days: days, values: days.map(\.seconds), say: Self.hours).glass().help("Hours worked. Two agents at once count twice.")
                            Bars(title: "Tokens", total: Say.tokens(tokens), note: tokens > 0 ? "14 days, \(Say.percent(cached / tokens)) cached" : "14 days",
                                 days: days, values: days.map(\.tokens), say: Say.tokens).glass()
                        }
                        .frame(width: beside ? 410 : nil)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
        }
    }

    static func hours(_ seconds: Double) -> String {
        seconds >= 36_000 ? "\(Int((seconds / 3600).rounded())) h" : seconds >= 3600 ? (seconds / 3600).formatted(.number.precision(.fractionLength(1))) + " h" : "\(Int(seconds / 60)) min"
    }

    /// Every thread that ran in the last day, the one that ran last on top.
    private func timeline(_ lanes: [Lane], width: CGFloat) -> some View {
        let now = Date(), span = Span(from: now.addingTimeInterval(-86_400), to: now)
        let names = min(260, max(140, width * 0.27)), shown = Array(lanes.prefix(more ? lanes.count : Self.few))
        return VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 8) {
                Text(lanes.isEmpty ? "Nothing ran in the last 24 hours" : "Last 24 hours, \(lanes.count) thread\(lanes.count == 1 ? "" : "s")").font(Face.strong).foregroundStyle(Ink.ink).lineLimit(1)
                    .frame(width: names, alignment: .leading)
                GeometryReader { box in
                    ForEach(span.marks(max(2, box.size.width / 90)), id: \.self) { mark in
                        let x = box.size.width * span.place(mark)
                        if x > 16, x < box.size.width - 46 {
                            Text(mark.formatted(.dateTime.hour())).font(Face.small).foregroundStyle(Ink.soft).fixedSize().position(x: x, y: 8)
                        }
                    }
                    Text("Now").font(Face.smallStrong).foregroundStyle(Ink.ink).fixedSize().position(x: box.size.width - 14, y: 8)
                }
                .frame(height: 16)
            }
            ForEach(shown) { lane in row(lane, span, names) }
            if lanes.count > Self.few { Button(more ? "Show fewer" : "Show all \(lanes.count)") { more.toggle() }.buttonStyle(LinkStyle()).padding(.top, 2) }
        }
        .padding(.horizontal, 10).padding(.vertical, 7)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func row(_ lane: Lane, _ span: Span, _ names: CGFloat) -> some View {
        HStack(spacing: 8) {
            Button { model.show(.agent(lane.id)) } label: {
                HStack(spacing: 6) {
                    Text(lane.title).font(Face.small).foregroundStyle(lane.helper ? Ink.soft : Ink.ink).lineLimit(1)
                    Spacer(minLength: 2)
                    if lane.machine != nil { Host(machine: lane.machine) }
                }
                .frame(width: names, height: 14)
                .background(model.picked == lane.id ? Ink.calm.opacity(0.28) : .clear)
            }
            .buttonStyle(RowStyle()).help(lane.helper ? "\(lane.title), a helper" : lane.title)
            GeometryReader { box in
                let wide = box.size.width
                ZStack(alignment: .topLeading) {
                    Rectangle().fill(Ink.track.opacity(0.35)).frame(height: 1).offset(y: 6.5)
                    ForEach(span.marks(max(2, wide / 90)), id: \.self) { mark in
                        Rectangle().fill(Ink.line).frame(width: 1, height: 15).offset(x: wide * span.place(mark), y: -1)
                    }
                    ForEach(Array(lane.spans.enumerated()), id: \.offset) { _, turn in
                        let from = max(0, span.place(Date(timeIntervalSince1970: turn.from))), to = min(1, span.place(Date(timeIntervalSince1970: turn.to)))
                        let long = max(2, wide * (to - from) - 0.5)
                        Rectangle().fill(Makers.color(turn.maker)).frame(width: long, height: 9)
                            .overlay(alignment: .bottom) { if turn.failed { Rectangle().fill(Ink.fail).frame(height: 3) } }
                            .overlay(alignment: .trailing) { if turn.live { Rectangle().fill(Ink.ink).frame(width: 2) } }
                            .help("\(lane.title)\n\(Say.time(turn.from)) to \(turn.live ? "now" : Say.time(turn.to)), \(Say.span(turn.to - turn.from)), \(Makers.name(turn.maker))\(turn.failed ? ", failed" : "")")
                            .offset(x: min(wide * from, wide - long), y: 2.5)
                    }
                }
            }
            .frame(height: 14)
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue("\(lane.spans.count) turns, \(Self.hours(lane.spans.reduce(0) { $0 + $1.to - $1.from }))")
    }
}

/// One day of this Mac's calendar.
struct Day {
    let start: Double
    var seconds: [String: Double] = [:], tokens: [String: Double] = [:]

    /// The days up to today. The hours come in UTC, so each goes to the day it starts in here.
    static func last(_ count: Int, _ hours: [Hour]) -> [Day] {
        let calendar = Calendar.current, today = calendar.startOfDay(for: Date())
        var days = (0..<count).map { Day(start: calendar.date(byAdding: .day, value: $0 - count + 1, to: today)!.timeIntervalSince1970) }
        for hour in hours {
            guard let i = days.lastIndex(where: { $0.start <= hour.at }) else { continue }
            days[i].seconds[hour.maker, default: 0] += hour.seconds
            days[i].tokens[hour.maker, default: 0] += hour.tokens
        }
        return days
    }
}

/// One bar for each day, stacked by model maker. Point at a day to read it.
struct Bars: View {
    let title, total, note: String
    let days: [Day]
    let values: [[String: Double]]
    let say: (Double) -> String
    @State private var over: Int?

    var body: some View {
        let sums = values.map { $0.values.reduce(0, +) }, top = max(sums.max() ?? 0, 0.0001)
        VStack(alignment: .leading, spacing: 3) {
            // Pointed at, the line says that day instead of the two weeks.
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if let over {
                    Text("\(Date(timeIntervalSince1970: days[over].start).formatted(.dateTime.month(.abbreviated).day())), \(say(sums[over]))").font(Face.smallStrong).foregroundStyle(Ink.ink).fixedSize()
                    Text(Makers.all.filter { values[over][$0] != nil }.map { "\(Makers.name($0)) \(say(values[over][$0]!))" }.joined(separator: ", ")).font(Face.small).foregroundStyle(Ink.soft)
                } else {
                    Text(title).font(Face.strong).foregroundStyle(Ink.ink).fixedSize()
                    Text(total).font(Face.card).foregroundStyle(Ink.ink).fixedSize()
                    Text("\(note), most in a day \(say(sums.max() ?? 0))").font(Face.small).foregroundStyle(Ink.soft).minimumScaleFactor(0.85)
                }
                Spacer(minLength: 0)
            }
            .lineLimit(1).frame(height: 17)
            GeometryReader { box in
                let slot = box.size.width / CGFloat(max(1, days.count))
                Canvas { draw, size in
                    let floor = size.height - 16, high = floor - 2, wide = max(3, min(34, slot - 6))
                    draw.fill(Path(CGRect(x: 0, y: floor, width: size.width, height: 1)), with: .color(Ink.line))
                    draw.stroke(Path { $0.move(to: CGPoint(x: 0, y: 1.5)); $0.addLine(to: CGPoint(x: size.width, y: 1.5)) }, with: .color(Ink.line), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                    for i in days.indices {
                        let x = slot * CGFloat(i) + (slot - wide) / 2
                        if over == i { draw.fill(Path(CGRect(x: slot * CGFloat(i), y: 0, width: slot, height: floor)), with: .color(.white.opacity(0.06))) }
                        var y = floor
                        let parts = Makers.all.filter { (values[i][$0] ?? 0) > 0 }
                        for maker in parts {
                            let tall = max(1, high * values[i][maker]! / top), gap: CGFloat = tall > 4 && maker != parts.last ? 2 : 0
                            let block = CGRect(x: x, y: y - tall + gap, width: wide, height: tall - gap)
                            draw.fill(maker == parts.last ? Path(UnevenRoundedRectangle(topLeadingRadius: 3, topTrailingRadius: 3).path(in: block).cgPath) : Path(block), with: .color(Makers.color(maker)))
                            y -= tall
                        }
                        // Every other date, counted back from today, unless there is room for all.
                        if slot >= 44 || (days.count - 1 - i) % 2 == 0 {
                            let date = Date(timeIntervalSince1970: days[i].start)
                            draw.draw(Text(i == days.count - 1 ? "Today" : date.formatted(.dateTime.month(.abbreviated).day())).font(Face.make(10, 500)).foregroundStyle(Ink.soft),
                                      at: CGPoint(x: min(x + wide / 2, size.width - 16), y: size.height - 6))
                        }
                    }
                }
                .onContinuousHover { phase in
                    if case .active(let point) = phase { over = min(days.count - 1, max(0, Int(point.x / slot))) } else { over = nil }
                }
            }
            .frame(height: 68)
        }
        .padding(.horizontal, 10).padding(.vertical, 7)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(total) \(note)")
    }
}
