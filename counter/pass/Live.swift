import SwiftUI

struct MiniPlot: View {
    let samples: [Reading]
    let color: Color
    var seconds = 3600.0
    var gap = 75.0
    var ceiling: Double? = nil

    var body: some View {
        let now = Date(), start = now.addingTimeInterval(-seconds)
        let recent = samples.filter { $0.at >= start && $0.at <= now }
        let peak = recent.compactMap { $0.values.first ?? nil }.max() ?? 0
        TracePlot(readings: recent, trace: Trace(name: "", index: 0, top: ceiling ?? max(1, peak * 1.1), color: color, say: Say.percent),
                  span: Span(from: start, to: now), gap: gap, live: true)
    }
}

private struct Instrument: View {
    let width: CGFloat
    let chip, name, subtitle: String
    let color: Color
    let fraction: Double?
    let time, detail, metric, value: String
    let samples: [Reading]

    var body: some View {
        let layout = width < 650 ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(spacing: 18))
        layout {
            HStack(spacing: 12) {
                Art(name: chip).frame(width: 44, height: 44).padding(2).background(.black)
                    .overlay { Rectangle().strokeBorder(color) }.shadow(color: color.opacity(0.36), radius: 6)
                VStack(alignment: .leading, spacing: 4) {
                    Text(name).font(Face.name).foregroundStyle(Ink.ink).lineLimit(2)
                    Text(subtitle).font(Face.small).foregroundStyle(Ink.soft).lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 13) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        if let fraction { Text(Say.done(fraction)).font(Face.make(20, 680)).foregroundStyle(color) }
                        Spacer(minLength: 0)
                        Text(time).foregroundStyle(Ink.soft).lineLimit(2)
                    }
                    if let fraction { Bar(part: fraction, color: color, height: 7) }
                    Text(detail).foregroundStyle(Ink.soft).lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Divider().frame(height: 50)
                VStack(spacing: 5) {
                    HStack(spacing: 5) {
                        Text(metric).foregroundStyle(Ink.soft)
                        Spacer(minLength: 0)
                        Text(value).font(Face.strong).foregroundStyle(color).fixedSize()
                    }
                    MiniPlot(samples: samples, color: color, gap: chip == "kitchen" ? 610 : 75, ceiling: chip == "kitchen" ? nil : 1)
                        .frame(height: 31)
                }
                .frame(maxWidth: .infinity)
            }
            .font(Face.small).frame(width: width >= 650 ? (width - 90) * 0.6 : nil)
        }
        .multilineTextAlignment(.leading).padding(13)
    }
}

private struct Deck<Content: View>: View {
    let name, status: String
    let color: Color
    @Binding var expanded: Bool
    @ViewBuilder let content: Content

    var body: some View {
        Plate(cut: 2, lit: Lit(hue: color, glow: 0.24)) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Text(name).font(Face.name).foregroundStyle(Ink.ink)
                    Circle().fill(color).frame(width: 7, height: 7).shadow(color: color, radius: 4)
                    Text(status).font(Face.smallStrong).foregroundStyle(color).lineLimit(2)
                    Spacer(minLength: 0)
                    Button(expanded ? "Hide details −" : "Details +") { expanded.toggle() }.buttonStyle(ConsoleKey()).fixedSize()
                }
                VStack(alignment: .leading, spacing: 0) { content }
                    .frame(maxWidth: .infinity, alignment: .leading).glass()
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct GrillStrip: View {
    @EnvironmentObject var model: PassModel
    let width: CGFloat
    @State private var expanded = false

    var body: some View {
        let jobs = model.running, status = model.stale("jobs").map { "Updated \($0) ago" } ?? jobs.first.map(Say.doing) ?? model.opening.say
        Deck(name: "Grill", status: status, color: Ink.work, expanded: $expanded) {
            if jobs.isEmpty { instrument(nil) }
            ForEach(jobs) { job in instrument(job) }
            ForEach(model.waiting) { job in
                Divider()
                Button { model.show(.job(job.id)) } label: {
                    Fact(name: "Up next · \(job.name)", value: model.turn(job), color: Ink.soft).padding(11)
                }.buttonStyle(RowStyle())
            }
            if expanded {
                Divider()
                if let gpu = model.grill?.gpu {
                    HStack(spacing: 18) {
                        if let memory = gpu.memory { Fact(name: "VRAM", value: Say.memory(memory)) }
                        if let heat = gpu.heat { Fact(name: "Heat", value: "\(Int(heat))°C") }
                        if let watts = gpu.watts { Fact(name: "Power", value: "\(Int(watts)) W") }
                    }.padding(12)
                }
                Button("Open Grill →") { model.page = .grill }.buttonStyle(LinkStyle()).padding(12)
            }
        }
    }

    private func instrument(_ job: Job?) -> some View {
        let gpu = model.grill?.gpu, live = model.stale("grill") == nil && model.grill?.state == "on"
        let warning = job.flatMap { model.doubt($0) ?? model.stalled($0) }
        let eta = job.flatMap { model.due($0) }.map { "~\(Say.span($0 - Date().timeIntervalSince1970)) left" }
        let subtitle = [gpu?.name, job.map(Say.program), job?.machine.map(Say.machine)].compactMap { $0 }.joined(separator: " · ")
        return Button {
            if let job { model.show(.job(job.id)) } else { model.page = .grill }
        } label: {
            Instrument(width: width, chip: live ? "grill" : "grill-off", name: job?.name ?? (live ? model.stranger : nil) ?? "Grill GPU",
                       subtitle: subtitle.isEmpty ? "Gaming PC" : subtitle, color: Ink.work,
                       fraction: job?.stage == "running" && warning == nil ? job?.fraction : nil,
                       time: eta ?? job.map { Say.span(Date().timeIntervalSince1970 - $0.started) + " elapsed" } ?? "",
                       detail: warning ?? job.map(Say.stage) ?? (live ? gpu?.memory.map { "VRAM · \(Say.memory($0))" } ?? "No GPU reading" : "Open Grill →"),
                       metric: "GPU · 1h", value: live ? gpu?.busy.map(Say.percent) ?? "—" : "—", samples: model.past["grill"] ?? [])
        }.buttonStyle(RowStyle()).help(job.map { "Open \($0.name)" } ?? "Open Grill")
    }
}

struct PantryStrip: View {
    @EnvironmentObject var model: PassModel
    let width: CGFloat
    @State private var expanded = false
    private let cyan = Color(hex: 0x72CED6)

    var body: some View {
        let moves = model.moves ?? [], active = moves.filter { $0.ended == nil }, history = moves.filter { $0.ended != nil }
        let state = active.count > 1 ? "\(active.count) active" : active.first?.phase ?? (model.moves == nil ? "Checking" : "Idle")
        let status = model.troubles["moves"] ?? model.stale("moves").map { "Updated \($0) ago" } ?? state
        Deck(name: "Pantry", status: status, color: cyan, expanded: $expanded) {
            if active.isEmpty {
                Button { expanded.toggle() } label: {
                    HStack {
                        Text("No active transfers").foregroundStyle(Ink.soft)
                        Spacer()
                        if let last = history.first, let at = last.ended {
                            Text("\(last.name) · \(last.stage == "failed" ? "Failed" : "Done") \(Say.when(at))")
                                .foregroundStyle(last.stage == "failed" ? Ink.fail : Ink.ink).lineLimit(2)
                        }
                    }.font(Face.small).padding(12)
                }.buttonStyle(RowStyle())
            }
            ForEach(active) { move in
                instrument(move)
                Divider()
                stages(move)
                if expanded { Text("Pantry/\(move.to)").font(Face.code).foregroundStyle(Ink.soft).textSelection(.enabled).padding(12) }
            }
            if expanded {
                Divider()
                HStack {
                    Text("Recent transfers · \(history.count)").font(Face.strong).foregroundStyle(Ink.ink)
                    Spacer()
                    Button("Open Kitchen →") { model.page = .kitchen }.buttonStyle(LinkStyle())
                }.padding(12)
                ForEach(history) { MoveRow(move: $0) }
            }
        }
    }

    private func instrument(_ move: Moves.Move) -> some View {
        let incoming = move.incoming == true, index = incoming ? 4 : 3
        let rows = model.trends?.machines.first { $0.name.lowercased() == "pantry" }?.rows ?? []
        let readings = rows.compactMap { row -> Reading? in
            guard row.count == 5, let at = row[0] else { return nil }
            return Reading(at: Date(timeIntervalSince1970: at), values: [row[index]])
        }
        let last = readings.last.flatMap { Date().timeIntervalSince($0.at) < 610 && model.stale("trends") == nil ? $0.values[0] : nil }
        let files = move.of > 0 ? "\(move.done.formatted()) of \(move.of.formatted()) files" : move.tool ?? move.phase
        return Instrument(width: width, chip: "kitchen", name: move.name, subtitle: incoming ? "Pantry → Counter" : "Counter → Pantry",
                          color: cyan, fraction: move.progress, time: Say.span(Date().timeIntervalSince1970 - move.started) + " elapsed",
                          detail: files, metric: incoming ? "Net out · 1h" : "Net in · 1h", value: last.map(Say.rate) ?? "—", samples: readings)
            .help("Pantry VM network traffic, averaged over five-minute intervals. The progress bar measures this transfer’s current phase.")
    }

    private func stages(_ move: Moves.Move) -> some View {
        let phases = move.incoming == true ? ["reading", "comparing", "copying"] : ["reading", "comparing", "copying", "checking"]
        let current = phases.firstIndex(of: move.stage) ?? -1
        let layout = width >= 620 ? AnyLayout(HStackLayout(spacing: 10)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 5))
        return layout {
            HStack(spacing: 10) {
                if current < 0 { Text(move.phase).foregroundStyle(cyan) } else {
                    ForEach(phases.indices, id: \.self) { i in
                        Text((i < current ? "✓ " : "") + ["Read", "Compare", "Copy", "Verify"][i])
                            .foregroundStyle(i < current ? Ink.good : i == current ? Ink.ink : Ink.soft)
                            .font(i == current ? Face.smallStrong : Face.small)
                    }
                }
                Spacer(minLength: 0)
            }
            if move.size > 0 {
                Text("\(Int64(move.bytes).formatted(.byteCount(style: .file))) of \(Int64(move.size).formatted(.byteCount(style: .file)))")
                    .foregroundStyle(Ink.soft)
            }
        }.font(Face.small).padding(.horizontal, 13).padding(.vertical, 9)
    }
}

extension Moves.Move {
    var phase: String {
        if let tool { return "Transferring via \(tool)" }
        return ["scanning": "Scanning", "reading": "Reading", "comparing": "Comparing", "copying": incoming == true ? "Restoring" : "Copying",
                "checking": "Verifying"][stage] ?? stage.capitalized
    }

    var progress: Double? {
        guard of > 0 else { return nil }
        return min(1, size > 0 ? bytes / size : Double(done) / Double(of))
    }
}
