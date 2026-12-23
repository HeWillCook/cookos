import AppKit
import SwiftUI

struct Bar: View {
    let part: Double
    var tube: Tube
    var track = Night.soft.opacity(0.17)
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { box in
            let width = part <= 0 ? 0 : max(height, box.size.width * min(1, part))
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                Capsule().fill(tube.across).frame(width: width).shadow(color: tube.to.opacity(0.7), radius: 5)
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// A name, a value and how full it is. It leaves the station's color only when it needs attention.
struct Meter: View {
    let name, value: String
    /// Said after the value where there is room for it.
    var note: String?
    let part: Double
    var warn = 2.0
    var alarm = 2.0
    @Environment(\.tube) private var tube

    var body: some View {
        let lit = part >= alarm ? Tube.alarm : part >= warn ? Tube.warn : tube
        VStack(spacing: 6) {
            ViewThatFits(in: .horizontal) {
                if let note { words(value + ", " + note, lit) }
                words(value, lit)
            }
            Bar(part: part, tube: lit)
        }
        .accessibilityElement(children: .combine)
    }

    private func words(_ value: String, _ lit: Tube) -> some View {
        HStack(spacing: 5) {
            Text(name).foregroundStyle(Night.soft)
            Spacer(minLength: 6)
            if part >= warn { Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 9)).foregroundStyle(lit.to) }
            Text(value).foregroundStyle(Night.ink).fontWeight(.medium).monospacedDigit()
        }
        .font(.system(size: 12))
        .lineLimit(1)
    }
}

struct Fact: View {
    let name, value: String
    var body: some View {
        HStack {
            Text(name).foregroundStyle(Night.soft)
            Spacer()
            Text(value).foregroundStyle(Night.ink).monospacedDigit()
        }
        .font(.system(size: 12))
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }
}

struct Station<Art: View, Content: View>: View {
    let name, about, state: String
    var tint = Night.soft
    let tube: Tube
    let on: Bool
    @ViewBuilder let art: Art
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Plate { art }
            VStack(alignment: .leading, spacing: 15) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline) {
                        NeonText(text: name, color: tube.from, on: on).layoutPriority(1)
                        Spacer(minLength: 8)
                        HStack(spacing: 6) {
                            Circle().fill(tint).frame(width: 8, height: 8).shadow(color: tint, radius: 4)
                            Text(state).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(tint)
                        }
                    }
                    Text(about).font(.system(size: 12)).foregroundStyle(Night.soft)
                }
                .lineLimit(1)
                content
            }
            .padding(.horizontal, 16)
            .padding(.top, -30)
            .padding(.bottom, 18)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .environment(\.tube, tube)
        .modifier(Panel(tube: tube, on: on))
    }
}

struct Note: View {
    let text: String
    var body: some View {
        Text(text).font(.system(size: 12.5)).foregroundStyle(Night.soft).lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: The Grill

struct GrillStation: View {
    @EnvironmentObject var model: PassModel

    var body: some View {
        let grill = model.grill, gpu = grill?.gpu
        Station(name: "The Grill", about: gpu.map { $0.name + (grill?.up.map { ", on for \(Say.span($0))" } ?? "") } ?? "Gaming PC, on when needed",
                state: state, tint: tint, tube: .grill, on: grill?.state == "on", art: { Coals(heat: model.heat, on: grill?.state == "on") }) {
            if grill?.state == "on" {
                if let gpu {
                    History(samples: model.history)
                    Burners {
                        if let heat = gpu.heat {
                            Burner(name: "GPU heat", value: "\(Int(heat))°C", note: gpu.fan.map { "Fan \(Int($0))%" }, part: heat / 100, warn: 0.83, alarm: 0.9)
                        }
                        if let watts = gpu.watts, let limit = gpu.limit, limit > 0 {
                            Burner(name: "Power", value: "\(Int(watts))\u{200A}W", note: "of \(Int(limit)) W", part: watts / limit)
                        }
                        Burner(name: "VRAM", value: Say.percent(share(gpu.memory)), note: Say.memory(gpu.memory), part: share(gpu.memory))
                        if let cpu = grill?.cpu { Burner(name: "CPU", value: Say.percent(cpu), part: cpu) }
                    }
                } else {
                    Note(text: "It is on, but its GPU did not answer.")
                }
                if let memory = grill?.memory { Meter(name: "Memory", value: Say.memory(memory), part: share(memory), warn: 0.9, alarm: 0.97) }
                if let disk = grill?.disk { Meter(name: "Disk", value: Say.disk(disk), part: share(disk), warn: 0.85, alarm: 0.93) }
                if let left = grill?.left, left > 1e6 {
                    Fact(name: "Job files left there", value: Int64(left).formatted(.byteCount(style: .file)))
                        .help("To delete a folder's copy on the Grill, run cook grill clean in that folder")
                }
            } else if let grill {
                Note(text: grill.state == "off" ? "It is off or asleep. That is fine until you need it."
                                                : "It did not answer. \(grill.note ?? "")")
                Button { model.wake() } label: {
                    Text(model.waking ? "Waking the Grill…" : "Wake the Grill")
                }
                .buttonStyle(NeonButton(color: Night.scarlet))
                .disabled(model.waking)
                if let note = model.wakeNote { Note(text: note) }
            }
        }
    }

    private var state: String {
        guard let grill = model.grill else { return "Checking" }
        guard grill.state == "on" else { return grill.state == "off" ? "Off" : "No answer" }
        guard let gpu = grill.gpu else { return "On" }
        if !model.running.isEmpty { return "Cooking" }
        if let apps = grill.apps, !apps.isEmpty { return "Busy with \(apps.map(\.capitalized).joined(separator: ", "))" }
        return gpu.free ? "Free" : "Busy, maybe a game"
    }

    private var tint: Color {
        guard let grill = model.grill, grill.state != "off" else { return Night.soft }
        if grill.state == "silent" { return Night.yellow }
        return !model.running.isEmpty || grill.apps?.isEmpty == false ? Night.orange : grill.gpu?.free == true ? Night.mint : Night.yellow
    }
}

func share(_ pair: [Double]) -> Double { pair.count == 2 && pair[1] > 0 ? pair[0] / pair[1] : 0 }

extension [Sample] {
    private var now: Date { last?.at ?? Date() }
    /// Ten minutes, or less while there is less to show.
    private var span: Double { Swift.min(600, Swift.max(60, now.timeIntervalSince(first?.at ?? now))) }
    var reach: String { span > 570 ? "Last 10 minutes" : span < 90 ? "Last minute" : "Last \(Int((span / 60).rounded())) minutes" }

    /// Where a reading belongs, from 0 at the left to 1 for the newest.
    func place(_ sample: Sample) -> Double { 1 - now.timeIntervalSince(sample.at) / span }

    /// Split at each gap. A gap means the window was hidden, so there is nothing to draw there.
    var runs: [[Sample]] {
        var runs: [[Sample]] = []
        for sample in self {
            if let before = runs.last?.last, sample.at.timeIntervalSince(before.at) < 20 { runs[runs.count - 1].append(sample) }
            else { runs.append([sample]) }
        }
        return runs
    }
}

/// How hard the GPU has worked lately, while this window was open.
struct History: View {
    let samples: [Sample]
    @State private var pointer: CGFloat?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .lastTextBaseline, spacing: 8) {
                Text((near ?? samples.last).map { Say.percent($0.busy) } ?? "")
                    .font(.system(size: 34, weight: .heavy)).foregroundStyle(LinearGradient(colors: [Night.yellow, Night.orange, Night.scarlet], startPoint: .top, endPoint: .bottom))
                    .shadow(color: Night.scarlet.opacity(0.7), radius: 10)
                VStack(alignment: .leading, spacing: 1) {
                    Text("GPU in use").foregroundStyle(Night.ink).fontWeight(.medium)
                    Text(near.map { "at \($0.at.formatted(date: .omitted, time: .standard))" } ?? samples.reach).foregroundStyle(Night.soft)
                }
                .font(.system(size: 12))
                Spacer(minLength: 0)
            }
            .monospacedDigit()
            .lineLimit(1)
            GeometryReader { box in plot(box.size) }
                .frame(height: 78)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("GPU in use: \(samples.last.map { Say.percent($0.busy) } ?? "unknown")")
    }

    @State private var width: CGFloat = 1
    private func x(_ sample: Sample, _ width: CGFloat) -> CGFloat { (width - 6) * samples.place(sample) }
    private var near: Sample? {
        guard let pointer else { return nil }
        return samples.min { abs(x($0, width) - pointer) < abs(x($1, width) - pointer) }
    }

    private func plot(_ size: CGSize) -> some View {
        func y(_ part: Double) -> CGFloat { 2 + (size.height - 4) * (1 - part) }
        var line = Path(), area = Path()
        for run in samples.runs {
            let points = run.map { CGPoint(x: x($0, size.width), y: y($0.busy)) }
            line.addLines(points)
            area.addLines([CGPoint(x: points[0].x, y: y(0))] + points + [CGPoint(x: points.last!.x, y: y(0))])
        }
        return ZStack(alignment: .topLeading) {
            ForEach([0.0, 0.5, 1.0], id: \.self) { mark in
                Rectangle().fill(Night.soft.opacity(mark == 0 ? 0.35 : 0.16)).frame(height: 1).offset(y: y(mark))
            }
            let fire = LinearGradient(colors: [Night.yellow, Night.orange, Night.scarlet], startPoint: .top, endPoint: .bottom)
            area.fill(fire).mask(LinearGradient(colors: [.black.opacity(0.75), .black.opacity(0.12)], startPoint: .top, endPoint: .bottom))
            line.stroke(Night.orange, style: StrokeStyle(lineWidth: 4, lineJoin: .round)).blur(radius: 5)
            line.stroke(fire, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            if let mark = near ?? samples.last {
                if pointer != nil { Rectangle().fill(Night.soft).frame(width: 1).offset(x: x(mark, size.width)) }
                Circle().fill(.white).frame(width: 8, height: 8)
                    .shadow(color: Night.yellow, radius: 6)
                    .offset(x: x(mark, size.width) - 4, y: y(mark.busy) - 4)
            }
        }
        .contentShape(Rectangle())
        .onContinuousHover { phase in
            if case .active(let at) = phase { width = size.width; pointer = at.x } else { pointer = nil }
        }
    }
}

// MARK: The Kitchen

/// The VMs this Proxmox machine is for. Sizes and jobs are from HOUSE-RULES.md.
private let brigade: [(name: String, job: String, plan: String, color: Color)] = [
    ("stove", "Builds and agents", "16 GB planned", Night.cobalt),
    ("oven", "Sites and apps", "4 GB planned", Night.cyan),
    ("pantry", "Files and services", "4 GB planned", Night.violet),
]

struct KitchenStation: View {
    @EnvironmentObject var model: PassModel

    var body: some View {
        let kitchen = model.kitchen
        Station(name: "The Kitchen", about: "Beelink, Proxmox" + (kitchen?.nodes?.first.map { ", on for \(Say.span($0.up))" } ?? ""), state: state, tint: tint, tube: .kitchen, on: kitchen?.state == "on", art: { Picture("kitchen").modifier(Dimmed(on: kitchen?.state == "on")) }) {
            if kitchen?.state == "on" {
                let guests = kitchen?.guests ?? []
                if guests.isEmpty { Note(text: "Proxmox is running. It has no VMs yet.") }
                ForEach(guests) { guest in row(guest) }
                ForEach(kitchen?.tasks ?? []) { task in
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Image(systemName: task.state == "failed" ? "exclamationmark.triangle.fill" : "clock")
                            .font(.system(size: 10))
                            .foregroundStyle(task.state == "failed" ? Night.scarlet : Night.cyan)
                        Text(task.state == "failed" ? "\(task.name) failed \(Say.when(task.started))"
                                                    : "\(task.name), \(Say.span(Date().timeIntervalSince1970 - task.started)) so far")
                            .foregroundStyle(Night.ink)
                        Spacer()
                    }
                    .font(.system(size: 12)).lineLimit(1).help(task.note)
                }
                if !guests.isEmpty {
                    Fact(name: "Last good backup", value: kitchen?.backup.map { "\(Say.span(Date().timeIntervalSince1970 - $0)) ago" } ?? "None yet")
                }
                Burners {
                    ForEach(kitchen?.nodes ?? [], id: \.name) { node in
                        Burner(name: "CPU", value: Say.percent(node.cpu), note: "\(Int(node.cores)) cores", part: node.cpu)
                        Burner(name: "Memory", value: Say.percent(share(node.memory)), note: Say.memory(node.memory), part: share(node.memory), warn: 0.9, alarm: 0.97)
                    }
                    ForEach((kitchen?.stores ?? []).prefix(2), id: \.name) { store in
                        Burner(name: store.name, value: Say.percent(share(store.disk)), note: Say.disk(store.disk), part: share(store.disk), warn: 0.75, alarm: 0.85)
                    }
                }
                ForEach((kitchen?.stores ?? []).dropFirst(2), id: \.name) { store in
                    Meter(name: "Disk, \(store.name)", value: Say.disk(store.disk), part: share(store.disk), warn: 0.75, alarm: 0.85)
                }
            } else if kitchen?.state == "unset" {
                ForEach(brigade, id: \.name) { vm in
                    HStack(spacing: 10) {
                        Portrait(name: vm.name, color: vm.color, on: false)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(vm.name.capitalized).font(.system(size: 13, weight: .medium)).foregroundStyle(Night.ink)
                            Text(vm.job).font(.system(size: 12)).foregroundStyle(Night.soft)
                        }
                        Spacer()
                        Text(vm.plan).font(.system(size: 12)).foregroundStyle(Night.soft)
                    }
                    .lineLimit(1)
                }
                Note(text: "Once Proxmox is running, connect it from the terminal. It asks for a token that can look but not change anything.")
                HStack(spacing: 12) {
                    Text("cook pass kitchen").font(.system(size: 12, design: .monospaced)).foregroundStyle(Night.ink)
                    CopyButton(title: "Copy", text: "cook pass kitchen")
                }
            } else if let kitchen {
                Note(text: kitchen.state == "off" ? "Tailscale says it is off." : kitchen.note ?? "It did not answer.")
            }
        }
    }

    private func row(_ guest: Kitchen.Guest) -> some View {
        let known = brigade.first { $0.name == guest.name.lowercased() }
        let on = guest.state == "running"
        return HStack(spacing: 10) {
            Portrait(name: known?.name ?? "kitchen", color: known?.color ?? Night.cyan, on: on)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(known?.name.capitalized ?? guest.name).font(.system(size: 14, weight: .semibold)).foregroundStyle(Night.ink)
                    Spacer(minLength: 6)
                    Text(on ? "CPU \(Say.percent(guest.cpu))" : guest.state.capitalized).font(.system(size: 12)).foregroundStyle(on ? Night.ink : Night.yellow)
                }
                if on {
                    HStack {
                        Text("RAM").foregroundStyle(Night.soft)
                        Spacer(minLength: 6)
                        Text(Say.memory(guest.memory)).foregroundStyle(Night.ink)
                    }
                    .font(.system(size: 11.5))
                    Bar(part: share(guest.memory), tube: known.map { Tube(from: $0.color, to: $0.color.mix(.white, 0.35)) } ?? .kitchen)
                }
            }
            .monospacedDigit()
            .lineLimit(1)
        }
        .help("\(known?.job ?? "VM") \(guest.id), \(Int(guest.cores)) cores" + (on ? ", on for \(Say.span(guest.up))" : ""))
        .accessibilityElement(children: .combine)
    }

    private var state: String {
        guard let kitchen = model.kitchen else { return "Checking" }
        switch kitchen.state {
        case "on":
            let guests = kitchen.guests ?? []
            return "\(guests.filter { $0.state == "running" }.count) of \(guests.count) VMs on"
        case "unset": return "Not set up"
        case "off": return "Off"
        default: return "No answer"
        }
    }

    private var tint: Color {
        switch model.kitchen?.state {
        case "on": return (model.kitchen?.guests ?? []).allSatisfy { $0.state == "running" } ? Night.mint : Night.yellow
        case "off", "silent": return Night.scarlet       // Unlike the Grill, this one is meant to stay on.
        default: return Night.soft
        }
    }
}

// MARK: The Counter

struct CounterStation: View {
    @EnvironmentObject var model: PassModel
    @State private var more = false

    var body: some View {
        Station(name: "The Counter", about: "This Mac" + (model.counter.map { ", on for \(Say.uptime($0.uptime))" } ?? ""), state: model.counter == nil ? "Checking" : "On",
                tint: model.counter == nil ? Night.soft : Night.mint, tube: .counter, on: model.counter != nil, art: { Picture("counter") }) {
            if let counter = model.counter {
                Burners {
                    Burner(name: "Disk", value: "\(Int(counter.disk.used_percent))%", note: "\(Say.roomy(counter.disk.free)) free",
                           part: counter.disk.used_percent / 100, warn: 0.75, alarm: 0.85)
                        .help("\(Say.roomy(counter.disk.free)) free of \(Say.roomy(counter.disk.total))")
                    if let free = counter.memoryFree {
                        Burner(name: "Memory", value: "\(Int(100 - free))%", note: "\(Int(free))% free", part: 1 - free / 100, warn: 0.8, alarm: 0.9)
                    }
                    if let load = counter.loadNow {
                        Burner(name: "Load", value: load.formatted(.number.precision(.fractionLength(1))), note: "\(Int(counter.cores)) cores",
                               part: load / counter.cores, warn: 1.001)
                    }
                    if let battery = counter.battery {
                        Burner(name: "Battery", value: "\(Int(battery.percent))%", note: battery.plugged ? "plugged in" : battery.left.map { "\($0) left" },
                               part: battery.percent / 100)
                    }
                }
                if let items = model.unsaved?.items, !items.isEmpty {
                    group("Saved only on this Mac") {
                        ForEach(items.prefix(more ? 99 : 4)) { item in
                            Button { NSWorkspace.shared.open(URL(fileURLWithPath: (item.path as NSString).expandingTildeInPath)) } label: {
                                Fact(name: item.name, value: item.state).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain).help("Open \(item.path)")
                        }
                        if items.count > 4 {
                            Button { more.toggle() } label: {
                                Text(more ? "Show fewer" : "Show all \(items.count)").font(.system(size: 12, weight: .semibold)).foregroundStyle(Night.cyan)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                // The Grill and the Kitchen have their own columns.
                let others = counter.tailscale.filter { $0.state != "this host" && !["grill", "kitchen"].contains($0.name.lowercased()) }
                if !others.isEmpty {
                    group("Other machines") {
                        ForEach(others) { Fact(name: $0.name, value: $0.online ? "On" : "Off") }
                    }
                }
                group("Terminal sessions") {
                    if counter.tmux.isEmpty { Note(text: "None open") }
                    ForEach(counter.tmux) { session in
                        Fact(name: session.name, value: "\(session.windows) window\(session.windows == 1 ? "" : "s")" + (session.attached ? ", open" : ""))
                    }
                }
            }
        }
    }
}

func group(_ title: String, @ViewBuilder _ rows: () -> some View) -> some View {
    VStack(alignment: .leading, spacing: 7) {
        Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(Night.ink)
        rows()
    }
    .padding(.top, 4)
}

// MARK: Sous

struct SousStation: View {
    @EnvironmentObject var model: PassModel

    var body: some View {
        let limits = model.sous?.limits
        Station(name: "Sous", about: "What your agents have used", state: state(limits), tint: tint(limits), tube: .sous, on: limits != nil,
                art: { Picture("sous") }) {
            if let limits {
                ForEach(inOrder(limits).filter { $0.percent >= 1 }) { limit in
                    Meter(name: "\(limit.who), \(limit.window.lowercased())", value: (limit.exact ? "" : "about ") + "\(Int(limit.percent.rounded()))% used",
                          note: limit.resets.flatMap(Say.reset),
                          part: limit.percent / 100, warn: 0.8, alarm: 0.95)
                        .help(limit.resets.map { "Resets \(Date(timeIntervalSince1970: $0).formatted(.relative(presentation: .named)))" } ?? "Reset time unknown")
                }
                Link("Open the usage dashboard", destination: URL(string: "http://127.0.0.1:4317")!)
                    .font(.system(size: 12, weight: .semibold)).foregroundStyle(Night.cyan)
            } else if model.sous != nil {
                Note(text: "The usage dashboard is not running. Start it with usage-dash start.")
            }
            if let pulls = model.sous?.pulls {
                group("Open pull requests") {
                    if pulls.isEmpty { Note(text: "None") }
                    ForEach(pulls) { pull in
                        Button { if let url = URL(string: pull.url), url.scheme == "https" { NSWorkspace.shared.open(url) } } label: {
                            Fact(name: pull.title, value: "\(pull.repo) #\(pull.number)").contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).help(pull.draft ? "Draft. Open on GitHub" : "Open on GitHub")
                    }
                }
            }
        }
    }

    /// Each agent's limits together, the shortest window first.
    private func inOrder(_ limits: [Sous.Limit]) -> [Sous.Limit] {
        let who = limits.map(\.who), windows = ["hour", "da", "week", "month"]
        func place(_ limit: Sous.Limit) -> Int {
            (who.firstIndex(of: limit.who) ?? 0) * 10 + (windows.firstIndex { limit.window.lowercased().contains($0) } ?? windows.count)
        }
        return limits.enumerated().sorted { (place($0.element), $0.offset) < (place($1.element), $1.offset) }.map(\.element)
    }

    private func worst(_ limits: [Sous.Limit]?) -> Sous.Limit? { limits?.max { $0.percent < $1.percent } }

    private func state(_ limits: [Sous.Limit]?) -> String {
        guard let top = worst(limits) else { return model.sous == nil ? "Checking" : "Unknown" }
        return top.percent >= 95 ? "\(top.who) is out" : top.percent >= 80 ? "\(top.who) is low" : "Room to work"
    }

    private func tint(_ limits: [Sous.Limit]?) -> Color {
        guard let top = worst(limits) else { return Night.soft }
        return top.percent >= 95 ? Night.scarlet : top.percent >= 80 ? Night.yellow : Night.mint
    }
}
