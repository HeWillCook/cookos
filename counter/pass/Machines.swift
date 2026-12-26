import AppKit
import SwiftUI

func share(_ pair: [Double]) -> Double { pair.count == 2 && pair[1] > 0 ? pair[0] / pair[1] : 0 }

/// Every machine has the same two columns: which one it is and how full, then what it did and how that went.
struct Halves<Left: View, Right: View>: View {
    let width: CGFloat
    @ViewBuilder let left: Left
    @ViewBuilder let right: Right

    var body: some View {
        let layout = width >= 760 ? AnyLayout(HStackLayout(alignment: .top, spacing: 14)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
        layout {
            VStack(alignment: .leading, spacing: 7) { left }.frame(width: width >= 760 ? min(380, width * 0.38) : nil)
            VStack(alignment: .leading, spacing: 6) { right }.frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .padding(.horizontal, 18).padding(.vertical, 8)
    }
}

/// What the bars measure. Each has the color of its graph.
enum Measure {
    static let vram = Sign(symbol: "memorychip.fill", color: Hue.ember), memory = Sign(symbol: "memorychip", color: Hue.teal)
    static let disk = Sign(symbol: "internaldrive", color: Hue.copper), cpu = Sign(symbol: "cpu", color: Hue.blue)
}

// MARK: The Grill

private struct HistoryControl: View {
    @EnvironmentObject var model: PassModel
    let title: String
    @Binding var expanded: Bool
    var body: some View {
        HStack {
            HistoryToggle(title: title, expanded: $expanded)
            Spacer(minLength: 4)
            if expanded {
                Picker("History range", selection: $model.historyMinutes) {
                    Text("15m").tag(15)
                    Text("1h").tag(60)
                    Text("2h").tag(120)
                }.labelsHidden().pickerStyle(.segmented).frame(width: 140)
            }
        }
    }
}

struct GrillPage: View {
    @State private var showHistory = true
    @EnvironmentObject var model: PassModel
    let width: CGFloat

    var body: some View {
        if !model.running.isEmpty || !model.waiting.isEmpty { NowPlate(width: width) }
        Plate(cut: 1, lit: model.light(on: .grill)) {
            VStack(alignment: .leading, spacing: 0) {
                Halves(width: width) {
                    machine
                } right: {
                    if on {
                        let columns = width >= 980 ? 2 : 1
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 24), count: columns), spacing: 12) {
                            if let busy = model.grill?.gpu?.busy { Meter(name: "GPU", value: Say.percent(busy), part: busy, sign: Measure.vram) }
                            vram
                            cpu
                            memory
                            disk
                        }
                    }
                }
                if on { card.padding(.horizontal, 18) }
                if !(model.past["grill"] ?? []).isEmpty {
                    HistoryControl(title: "GPU and jobs", expanded: $showHistory).padding(.horizontal, 18)
                    if showHistory { graphs.frame(height: 250).padding(.horizontal, 18) }
                }
            }
            .padding(.vertical, 6)
        }
        .fixedSize(horizontal: false, vertical: true)
        Plate(cut: 4, lit: model.light(on: .grill)) {
            finished.padding(.horizontal, 18).padding(.vertical, 8)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    /// It answered lately, so its readings are how things are now.
    private var on: Bool { model.grill?.state == "on" && model.stale("grill") == nil }
    private var working: Bool { !model.running.isEmpty || model.stranger != nil }

    private var machine: some View {
        let grill = model.grill
        return Machine(name: "Grill", chip: working ? "grill" : "grill-off", about: [grill?.gpu?.name ?? "Gaming PC", grill?.up.map { "On for \(Say.span($0))" } ?? "On when needed"],
                       state: state, color: color, health: model.health("grill"), glow: model.glow(.grill)) {
            left
            if model.stranger != nil { Note(text: "It was started outside cook grill run, so its progress is not known.") }
            if let grill, grill.state != "on" {
                Button(model.waking ? "Waking the Grill…" : "Wake the Grill") { model.wake() }.buttonStyle(KeyStyle()).disabled(model.waking)
                if let note = model.wakeNote ?? grill.note { Note(text: note) }
            }
        }
    }

    /// The Grill keeps a copy of every folder it was sent.
    @ViewBuilder private var left: some View {
        if let left = model.grill?.left, left > 1e6 {
            Text("Job files left there: \(Int64(left).formatted(.byteCount(style: .file)))").font(Face.small).foregroundStyle(Ink.soft)
                .help("To delete a folder's copy on the Grill, run cook grill clean in that folder")
        }
    }

    /// What is on its GPU and how hard it is working, in numbers.
    @ViewBuilder private var card: some View {
        if let gpu = model.grill?.gpu {
            let apps = model.grill?.apps ?? []
            VStack(spacing: 3) {
                if let watts = gpu.watts { Fact(name: "Power", value: "\(Int(watts)) W" + (gpu.limit.map { " of \(Int($0))" } ?? "")) }
                if let heat = gpu.heat { Fact(name: "Heat", value: "\(Int(heat))°C", color: heat >= PassModel.hot ? Ink.look : Ink.ink) }
                if let fan = gpu.fan { Fact(name: "Fan", value: "\(Int(fan))%") }
                Fact(name: "On its GPU", value: apps.isEmpty ? "Nothing" : apps.joined(separator: ", "), keeps: .value)
                    .help(apps.isEmpty ? "No program is computing on the GPU" : apps.joined(separator: "\n"))
            }
            .padding(8).glass()
        }
    }

    /// Everything it finished, newest first, each with its picture.
    @ViewBuilder private var finished: some View {
        let over = model.over, columns = max(2, Int((width - 36) / 170)), bad = model.unfixed.count
        if over.isEmpty {
            HStack {
                Text(model.jobs == nil ? "Reading the jobs" : "No jobs yet. Send one from any project folder.").foregroundStyle(Ink.soft)
                Spacer(minLength: 8)
                if model.jobs != nil { CopyButton(title: "Copy an example", text: "cook grill run --name \"Chip City loop\" blender -b scene.blend -a") }
            }
            .padding(.horizontal, 14).frame(maxWidth: .infinity, minHeight: 46, maxHeight: 46).slot()
        } else {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 12) {
                    Text("Finished jobs").font(Face.name).foregroundStyle(Ink.ink)
                    Text("\(over.count) recent").foregroundStyle(Ink.soft)
                    if width >= 1000 {
                        ForEach(Job.Sort.allCases, id: \.self) { sort in
                            let count = over.filter { $0.sort == sort }.count
                            if count > 0 { HStack(spacing: 5) { Glyph(sign: sort.sign); Text(sort.many(count)).foregroundStyle(Ink.soft) } }
                        }
                    }
                    if bad > 0 { Text("\(bad) failed").font(Face.strong).foregroundStyle(Ink.fail) }
                    Spacer(minLength: 0)
                }
                .lineLimit(1)
                // The newest that left a picture, large: beside the list when only a few did, or in rows above it.
                let pictured = Array(over.filter { $0.preview?.isEmpty == false }.prefix(columns))
                if pictured.count <= 3, width >= 1100 {
                    HStack(alignment: .top, spacing: 6) {
                        if !pictured.isEmpty { VStack(spacing: 6) { ForEach(pictured) { tile($0) } }.frame(width: 220) }
                        list(over)
                    }
                } else {
                    if !pictured.isEmpty {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: columns), spacing: 6) { ForEach(pictured) { tile($0) } }
                    }
                    list(over)
                }
            }
        }
    }

    private func tile(_ job: Job) -> some View {
        Button { model.show(.job(job.id)) } label: { JobRow(job: job, tall: true).padding(5).frame(height: 132) }
            .buttonStyle(RowStyle()).slot().help("\(job.name). \(Say.ending(job)), \(Say.files(job))")
    }

    private func list(_ over: [Job]) -> some View {
        LazyVStack(spacing: 0) {
            ForEach(over) { job in
                Button { model.show(.job(job.id)) } label: { line(job) }.buttonStyle(RowStyle())
                if job.id != over.last?.id { Rectangle().fill(Ink.line).frame(height: 1) }
            }
        }
        .glass()
    }

    /// One finished job: what it was, what came of it, who sent it, when and how long it took.
    private func line(_ job: Job) -> some View {
        let result = job.bad ? Say.ending(job) : job.stage == "stopped" ? "Stopped" : job.fate.map { "\(Say.files(job)), \($0)" } ?? Say.files(job)
        return HStack(spacing: 10) {
            Glyph(sign: .kind(job), size: 14).frame(width: 18)
            HStack(spacing: 6) {
                Text(job.name).font(Face.strong).foregroundStyle(Ink.ink).lineLimit(2).multilineTextAlignment(.leading)
                if width < 900, job.machine != nil { Host(machine: job.machine) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(result).foregroundStyle(job.bad ? Ink.fail : job.fate != nil ? Ink.look : Ink.soft).frame(maxWidth: .infinity, alignment: .leading)
            if width >= 900 { Sender(job: job, lead: "").foregroundStyle(Ink.soft).frame(maxWidth: .infinity, alignment: .leading) }
            Text(Say.moment(job.ended ?? job.started)).foregroundStyle(Ink.soft).frame(width: 64, alignment: .trailing)
            Text(Say.took(job)).foregroundStyle(Ink.ink).frame(width: 86, alignment: .trailing)
        }
        .font(Face.small).lineLimit(1)
        .padding(.horizontal, 10).padding(.vertical, 7)
        .help("\(job.name)\n\(result)")
        .accessibilityElement(children: .combine)
    }

    private var graphs: some View {
        let readings = model.past["grill"] ?? [], live = on && model.stale("grill") == nil
        return Group {
            if readings.isEmpty {
                Note(text: on ? "The graphs start with the first reading." : model.grill?.state == "off" ? "Tailscale says it is offline, so it is off or asleep. That is fine until you need it." : "No readings yet.")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Traces(readings: readings, traces: [
                    Trace(name: "GPU", index: 0, top: 1, color: Hue.ember, say: Say.percent),
                    Trace(name: "Heat", index: 1, top: 100, color: Hue.orchid) { "\(Int($0))°C" },
                    Trace(name: "Power", index: 2, top: model.grill?.gpu?.limit ?? 170, color: Hue.cyan) { "\(Int($0)) W" },
                ], span: model.clock, jobs: runs, open: { model.show(.job($0)) }, share: [34, 26, 26], live: live) { at in
                    let ran = (model.running + model.over).first { ($0.ran ?? .infinity) <= at.timeIntervalSince1970 && at.timeIntervalSince1970 <= ($0.ended ?? .infinity) }
                    return ran?.name ?? "No job of ours"
                }
                .padding(.horizontal, 10).padding(.vertical, 5)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .glass()
    }

    private var runs: [Run] {
        (model.running + model.over).compactMap { job in
            job.ran.map { Run(id: job.id, name: job.name, from: Date(timeIntervalSince1970: $0), to: job.ended.map(Date.init(timeIntervalSince1970:)) ?? Date(), sign: .kind(job), failed: job.bad, active: job.active) }
        }
    }

    @ViewBuilder private var vram: some View {
        if let memory = model.grill?.gpu?.memory { Meter(name: "VRAM", value: Say.memory(memory), part: share(memory), warn: 0.97, sign: Measure.vram) } else { Meter(name: "VRAM", value: "No reading", part: 0, sign: Measure.vram) }
    }
    @ViewBuilder private var memory: some View {
        if let memory = model.grill?.memory { Meter(name: "Memory", value: Say.memory(memory), part: share(memory), warn: 0.95, sign: Measure.memory) }
    }
    @ViewBuilder private var disk: some View {
        if let disk = model.grill?.disk { Meter(name: "Disk, \(Say.percent(share(disk))) used", value: Say.free(disk), part: share(disk), warn: PassModel.full, sign: Measure.disk) }
    }
    @ViewBuilder private var cpu: some View {
        if let cpu = model.grill?.cpu { Meter(name: "CPU", value: Say.percent(cpu), part: cpu, sign: Measure.cpu) }
    }

    private var state: String {
        guard model.stale("grill") == nil, on, let job = model.running.first else { return model.opening.say }
        return Say.doing(job)
    }

    private var color: Color? { model.opening.color == Ink.soft ? nil : model.opening.color }
}

// MARK: The Kitchen

/// The machines this Proxmox host is for. Sizes and jobs are from HOUSE-RULES.md.
let brigade = [(name: "stove", job: "School and labs", sign: Sign(symbol: "hammer.fill", color: Brand.cobalt)),
                       (name: "pantry", job: "Files and services", sign: Sign(symbol: "externaldrive.fill", color: Brand.violet)), (name: "oven", job: "Builds and agents", sign: Sign(symbol: "flame.fill", color: Brand.frost))]

struct KitchenPlate: View {
    @State private var showHistory = false
    @EnvironmentObject var model: PassModel
    let width: CGFloat
    @State private var asking = false
    @State private var arrived = false

    var body: some View {
        if model.kitchen?.state == "on" { full } else { slim }
    }

    /// One thin plate until there is something to show.
    private var slim: some View {
        let kitchen = model.kitchen, down = ["off", "silent"].contains(kitchen?.state)
        return Plate(cut: 2, lit: model.light(on: .kitchen)) {
            HStack(spacing: 14) {
                Key(sign: Place.kitchen.sign, size: 26)
                Text("Kitchen").font(Face.name).foregroundStyle(down ? Ink.ink : Ink.soft)
                Text(down ? "It is not answering, and it should always be on. \(kitchen?.note ?? "")"
                          : kitchen == nil ? "Checking" : width < 620 ? "Not set up yet" : "Not set up yet. Stove and Pantry get their own plates once it is connected.")
                    .font(Face.text).foregroundStyle(down ? Ink.fail : Ink.soft).lineLimit(2)
                Spacer(minLength: 0)
                if kitchen?.state == "unset" {
                    Button("Connect the Kitchen") { asking = true }.buttonStyle(LinkStyle(font: Face.strong)).fixedSize()
                        .popover(isPresented: $asking, arrowEdge: .bottom) { how }
                }
            }
            .padding(.horizontal, 26)
            .frame(maxHeight: .infinity)
        }
        .frame(height: 36)
    }

    private var how: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Connect the Kitchen").font(Face.card).foregroundStyle(Ink.ink)
            Note(text: "Once Proxmox is running, run this in a terminal. It asks for a token that can look but not change anything.")
            HStack(spacing: 14) {
                Text("cook pass kitchen").font(Face.code).foregroundStyle(Ink.ink).textSelection(.enabled)
                CopyButton(title: "Copy", text: "cook pass kitchen")
            }
        }
        .padding(16).frame(width: 320).background(Ink.card)
    }

    private var full: some View {
        let kitchen = model.kitchen, guests = kitchen?.guests ?? [], node = kitchen?.nodes?.first
        let up = guests.filter { $0.state == "running" }.count, old = model.stale("kitchen")
        let state = old.map { "Last answer \($0) ago" } ?? (guests.isEmpty ? "No machines yet" : up < guests.count ? "\(up) of \(guests.count) machines on" : "All \(guests.count) machines on")
        let color = old != nil || up < guests.count ? Ink.look : guests.isEmpty ? Ink.soft : Ink.good
        return Plate(cut: 2, lit: model.light(on: .kitchen)) {
            let layout = width >= 860 ? AnyLayout(HStackLayout(alignment: .top, spacing: 22)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
            VStack(spacing: 6) {
            moves
            layout {
                Machine(name: "Kitchen", chip: "kitchen", about: ["Beelink, Proxmox", node.map { "On for \(Say.span($0.up))" } ?? ""],
                        state: old == nil && !model.health("kitchen").isEmpty ? "" : state, color: color, health: old == nil ? model.health("kitchen") : [], glow: model.glow(.kitchen)) {
                    if let last = kitchen?.latest { Fact(name: last.name, value: "Done \(Say.when(last.at))").help("The newest task that worked. It took \(Say.span(last.took))") }
                    ForEach((kitchen?.tasks ?? []).prefix(2)) { task in
                        Fact(name: task.name, value: task.state == "warned" ? "Warnings \(Say.when(task.ended ?? task.started))" : task.state == "failed" ? "Failed \(Say.when(task.ended ?? task.started))" : "\(Say.span(Date().timeIntervalSince1970 - task.started)) so far",
                             color: task.state == "failed" ? Ink.fail : task.state == "warned" ? Ink.look : Ink.work).help(task.note)
                    }
                    if let link = kitchen?.link, let url = URL(string: link) { Button("Open Proxmox") { NSWorkspace.shared.open(url) }.buttonStyle(LinkStyle()) }
                }
                .frame(width: width >= 860 ? 200 : nil)
                let rows = width >= 620 ? AnyLayout(HStackLayout(alignment: .top, spacing: 8)) : AnyLayout(VStackLayout(spacing: 8))
                rows { ForEach(guests) { blade($0) } }.frame(maxWidth: .infinity)
                VStack(spacing: 6) {
                    if let node {
                        Meter(name: "CPU", value: Say.percent(node.cpu), part: node.cpu, sign: Measure.cpu)
                        Meter(name: "Memory", value: Say.memory(node.memory), part: share(node.memory), warn: 0.95, sign: Measure.memory)
                    }
                }
                .frame(width: width >= 860 ? min(280, width * 0.2) : nil)
            }
            if model.trends?.machines.contains(where: { !$0.rows.isEmpty }) == true {
                HistoryToggle(title: "Machine history · Last 24 hours", expanded: $showHistory).frame(maxWidth: .infinity, alignment: .leading)
                if showHistory { history }
            }
            }
            .padding(.horizontal, 18).padding(.vertical, 8)
        }
        .frame(minHeight: 120)
    }

    /// What is on its way to Pantry, or did not get there, is shown whole. What arrived is one line until it is asked for.
    @ViewBuilder private var moves: some View {
        let all = model.moves ?? [], done = all.filter { $0.stage == "done" }
        ForEach(all.filter { $0.stage != "done" || arrived }) { MoveRow(move: $0) }
        if let last = done.max(by: { ($0.ended ?? 0) < ($1.ended ?? 0) }) {
            Button { arrived.toggle() } label: {
                HStack(spacing: 8) {
                    Glyph(sign: Sign(symbol: "externaldrive.fill", color: Brand.violet), size: 12)
                    Text(done.count == 1 ? "\(last.name) transferred" : "\(done.count) Pantry transfers completed").font(Face.strong).foregroundStyle(Ink.ink)
                    Text("Last \(Say.when(last.ended ?? last.started))").font(Face.small).foregroundStyle(Ink.good)
                    Spacer(minLength: 8)
                    Text(arrived ? "Hide" : "Show").font(Face.smallStrong).foregroundStyle(Ink.calm)
                }
                .lineLimit(1).padding(.horizontal, 10).padding(.vertical, 4)
            }
            .buttonStyle(RowStyle()).slot()
        }
    }

    /// The last day of the host and of each machine on it, from what Proxmox keeps.
    @ViewBuilder private var history: some View {
        let machines = (model.trends?.machines ?? []).filter { !$0.rows.isEmpty }, old = model.stale("trends")
        if !machines.isEmpty {
            let columns = width >= 900 ? min(2, machines.count) : 1
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text("Last 24 hours").font(Face.strong).foregroundStyle(Ink.ink)
                    if let old { Text("Read \(old) ago").font(Face.small).foregroundStyle(Ink.look) }
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: columns), spacing: 8) {
                    ForEach(machines) { past($0, live: old == nil) }
                }
            }
        }
    }

    private func past(_ machine: Trends.Machine, live: Bool) -> some View {
        let readings = machine.rows.compactMap { row -> Reading? in
            guard let at = row.first ?? nil, row.count == 5 else { return nil }
            return Reading(at: Date(timeIntervalSince1970: at), values: Array(row.dropFirst()))
        }
        // In and out share a scale, so they can be told apart by height.
        let most = readings.flatMap { [$0.values[2], $0.values[3]].compactMap { $0 } }.max() ?? 0, top = max(most * 1.15, 1000)
        let peak = { (index: Int) in readings.compactMap { $0.values[index] }.max() ?? 0 }
        let known = brigade.first { $0.name == machine.name.lowercased() }, now = Date()
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Glyph(sign: known?.sign ?? Sign(symbol: "server.rack", color: Brand.steel), size: 13)
                Text(known == nil ? "The host" : Say.machine(machine.name)).font(Face.strong).foregroundStyle(Ink.ink)
            }
            Traces(readings: readings, traces: [
                Trace(name: "CPU", index: 0, top: 1, color: Hue.blue, say: Say.percent),
                Trace(name: "Memory", index: 1, top: 1, color: Hue.teal, say: Say.percent),
                Trace(name: "Net in", index: 2, top: top, mark: peak(2), marked: "Peak \(Say.rate(peak(2)))", color: Hue.violet, say: Say.rate),
                Trace(name: "Net out", index: 3, top: top, color: Hue.copper, say: Say.rate),
            ], span: Span(from: now.addingTimeInterval(-86_400), to: now), gap: 700, edge: 360, live: live, names: 122)
            .frame(height: 140)
        }
        .padding(.horizontal, 9).padding(.vertical, 5)
        .glass()
    }

    private func blade(_ guest: Kitchen.Guest) -> some View {
        let known = brigade.first { $0.name == guest.name.lowercased() }, on = guest.state == "running"
        return VStack(alignment: .leading, spacing: 5) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    Key(sign: known?.sign ?? Sign(symbol: "server.rack", color: Brand.steel), size: 18)
                    Text(Say.machine(guest.name)).font(Face.card).foregroundStyle(Ink.ink)
                    Spacer(minLength: 4)
                    Text(on ? "VM running" : guest.parked == true ? "Off on purpose" : guest.state.capitalized).font(Face.strong).foregroundStyle(on ? Ink.good : guest.parked == true ? Ink.soft : Ink.fail)
                }
                Text(known?.job ?? "Machine \(guest.id)").font(Face.small).foregroundStyle(Ink.soft)
            }
            if on {
                Fact(name: "\(Int(guest.cores)) cores", value: "On for \(Say.span(guest.up))")
                Meter(name: "CPU", value: Say.percent(guest.cpu), part: guest.cpu, sign: Measure.cpu)
                Meter(name: "Memory", value: Say.memory(guest.memory), part: share(guest.memory), warn: 0.95, sign: Measure.memory)
                // Its own disk, and any that holds data.
                ForEach(guest.volumes ?? [], id: \.at) { volume in
                    Meter(name: "Disk\(volume.at == "/" ? "" : " \(volume.at)")", value: Say.free(volume.disk), part: share(volume.disk), warn: PassModel.full, sign: Measure.disk)
                        .help("\(Say.disk(volume.disk)) used inside the VM, as its guest agent says")
                }
            }
            let age = guest.backup.map { Date().timeIntervalSince1970 - $0 }
            Fact(name: "Own backup", value: age.map { "\(Say.rough($0)) ago" } ?? "None seen", color: guest.overdue ? Ink.look : Ink.ink)
                .help("The newest good backup of just this machine among the tasks Proxmox still lists. A backup of several machines at once does not say which, so it does not count here.")
            if let copy = guest.offsite {
                Fact(name: "Off-site copy", value: copy.age, color: copy.overdue ? Ink.look : Ink.ink)
                    .help("The last encrypted copy to leave the house that finished. This Mac asks over SSH every 15 minutes.")
            }
        }
        .lineLimit(1)
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glass()
        .accessibilityElement(children: .combine)
    }
}

/// The Kitchen's page: its machines and their last day, then what it is made of, what protects it and what it did.
struct KitchenPage: View {
    @EnvironmentObject var model: PassModel
    let width: CGFloat

    var body: some View {
        KitchenPlate(width: width).fixedSize(horizontal: false, vertical: true)
        if model.kitchen?.state == "on" {
            let layout = width >= 1000 ? AnyLayout(HStackLayout(alignment: .top, spacing: 4)) : AnyLayout(VStackLayout(spacing: 4))
            layout {
                disks
                backups
                tasks
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func panel<Content: View>(_ title: String, _ note: String, _ sign: Sign, cut: CGFloat, @ViewBuilder _ content: () -> Content) -> some View {
        Plate(cut: cut, lit: model.light(on: .kitchen)) {
            VStack(alignment: .leading, spacing: 6) {
                Title(text: title, note: note, sign: sign) { EmptyView() }
                VStack(alignment: .leading, spacing: 6) { content() }
                    .padding(10).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).glass()
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
        }
    }

    private var disks: some View {
        let kitchen = model.kitchen, all = kitchen?.disks ?? []
        return panel("Disks", [kitchen?.cpu?.replacingOccurrences(of: " with Radeon Graphics", with: ""), kitchen?.version.map { "Proxmox \($0)" }].compactMap { $0 }.joined(separator: ", "),
                     Sign(symbol: "internaldrive", color: Brand.steel), cut: 1) {
            if all.isEmpty { Note(text: "Proxmox did not list them.") }
            ForEach(all) { disk in
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(disk.model).font(Face.strong).foregroundStyle(Ink.ink)
                        Spacer(minLength: 6)
                        Text(disk.failing ? "Failing" : disk.health == "UNKNOWN" ? "Health not known" : "Healthy").font(Face.strong).foregroundStyle(disk.failing ? Ink.fail : disk.health == "UNKNOWN" ? Ink.soft : Ink.good)
                    }
                    Fact(name: "\(disk.kind), \(Int64(disk.size).formatted(.byteCount(style: .file)))", value: disk.life.map { "\(Int($0))% of its life left" } ?? "", color: (disk.life ?? 100) < 20 ? Ink.look : Ink.soft)
                }
                .lineLimit(1)
            }
            ForEach(kitchen?.stores ?? [], id: \.name) { store in
                Meter(name: "\(store.name), \(Say.disk(store.disk))", value: Say.free(store.disk), part: share(store.disk), warn: PassModel.full, sign: Measure.disk)
            }
        }
    }

    private var backups: some View {
        let all = model.kitchen?.schedules ?? [], guests = model.kitchen?.guests ?? []
        let named = Set(all.filter(\.on).flatMap { $0.of.components(separatedBy: ", ") })
        let left = all.contains { $0.on && $0.of == "every VM" } ? [] : guests.filter { !named.contains($0.name) }
        return panel("Backup jobs", left.isEmpty ? "" : "Not in any: \(left.map { Say.machine($0.name) }.joined(separator: ", "))", Sign(symbol: "externaldrive.badge.checkmark", color: Brand.violet), cut: 3) {
            if all.isEmpty { Note(text: "Proxmox has no backup job.") }
            ForEach(all) { job in
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(job.of.components(separatedBy: ", ").map(Say.machine).joined(separator: ", ")).font(Face.strong).foregroundStyle(Ink.ink)
                        Spacer(minLength: 6)
                        Text(job.on ? job.next.map { "Next \(Say.clock($0))" } ?? "" : "Turned off").font(Face.strong).foregroundStyle(job.on ? Ink.ink : Ink.look)
                    }
                    Fact(name: "\(job.when) to \(job.to)", value: job.keeps.isEmpty ? "" : "Keeps \(job.keeps)", color: Ink.soft)
                }
                .lineLimit(1)
            }
        }
    }

    private var tasks: some View {
        let all = model.kitchen?.history ?? []
        return panel("Lately", all.isEmpty ? "" : "What Proxmox did", Sign(symbol: "clock.arrow.circlepath", color: Brand.cobalt), cut: 5) {
            if all.isEmpty { Note(text: "Nothing it can list.") }
            ForEach(all) { task in
                HStack(spacing: 8) {
                    Circle().fill(task.state == "failed" ? Ink.fail : task.state == "warned" ? Ink.look : task.state == "running" ? Ink.work : Ink.good).frame(width: 6, height: 6)
                    Text(task.name).foregroundStyle(Ink.ink).truncationMode(.middle)
                    Spacer(minLength: 4)
                    Text(task.state == "running" ? "Running" : task.took.map(Say.span) ?? "").foregroundStyle(Ink.soft)
                    Text(Say.moment(task.at)).foregroundStyle(Ink.soft).frame(width: 58, alignment: .trailing)
                }
                .font(Face.small).lineLimit(1)
                .accessibilityElement(children: .combine)
                .accessibilityValue(task.state)
            }
        }
    }
}

/// Measured progress belongs to the current phase. External tools only report activity.
struct MoveRow: View {
    let move: Moves.Move

    var body: some View {
        let failed = move.stage == "failed", going = move.ended == nil
        let color = failed ? Ink.fail : going ? Ink.work : Ink.good
        let measured = going && move.of > 0
        let part = move.size > 0 ? move.bytes / move.size : Double(move.done) / Double(max(1, move.of))
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Glyph(sign: Sign(symbol: "externaldrive.fill", color: Brand.violet), size: 14)
                Text(move.name).font(Face.strong).foregroundStyle(Ink.ink).lineLimit(2)
                Spacer(minLength: 0)
                Text(move.incoming == true ? "Pantry → Counter" : "Counter → Pantry").font(Face.smallStrong).foregroundStyle(Ink.soft).fixedSize()
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(detail).foregroundStyle(color)
                Spacer(minLength: 0)
                Text(going ? Say.span(max(0, Date().timeIntervalSince1970 - move.started)) + " elapsed" : Say.when(move.ended ?? move.started))
                    .foregroundStyle(Ink.soft).fixedSize()
            }
            .font(Face.small)
            if measured { Bar(part: part, color: color) }
            if going && move.of > 0 {
                Text("\(move.done.formatted()) of \(move.of.formatted()) files · \(bytes(move.bytes)) of \(bytes(move.size))")
                    .font(Face.small).foregroundStyle(Ink.soft)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
        .slot()
        .help("Pantry/\(move.to)")
        .accessibilityElement(children: .combine)
    }

    private func bytes(_ value: Double) -> String { Int64(value).formatted(.byteCount(style: .file)) }

    private var detail: String {
        if move.stage == "failed" { return move.note ?? "Transfer failed" }
        if move.ended != nil { return "\(move.of.formatted()) files · \(bytes(move.size)) · \(move.note ?? "Done")" }
        if let tool = move.tool { return "Transferring via \(tool)" }
        let incoming = move.incoming == true
        return ["scanning": "Finding files", "reading": incoming ? "Reading Pantry’s copy" : "Reading local files",
                "comparing": incoming ? "Comparing with local files" : "Comparing with Pantry",
                "copying": incoming ? "Restoring files" : "Copying to Pantry", "checking": "Verifying Pantry’s copy"][move.stage] ?? move.stage
    }
}

// MARK: The Counter

struct CounterPage: View {
    @State private var showHistory = true
    @EnvironmentObject var model: PassModel
    let width: CGFloat

    var body: some View {
        Plate(cut: 3, lit: model.light(on: .counter)) {
            VStack(alignment: .leading, spacing: 0) {
                Halves(width: width) { machine } right: {
                    if let counter = model.counter {
                        if let load = counter.loadNow {
                            Meter(name: "Load · 1 min", value: "\(load.formatted(.number.precision(.fractionLength(1)))) / \(Int(counter.cores)) cores", part: load / max(1, counter.cores), warn: 1, sign: Measure.cpu)
                        }
                        if let ram = counter.ram { Meter(name: "Memory", value: Say.memory(ram), part: share(ram), warn: 0.95, sign: Measure.memory) }
                        Meter(name: "Disk · \(Int(counter.disk.used_percent))% used", value: "\(Say.roomy(counter.disk.free)) free", part: counter.disk.used_percent / 100, warn: counter.disk.short ? 0 : 2, sign: Measure.disk)
                        HistoryControl(title: "Load and memory", expanded: $showHistory)
                    }
                }
                if showHistory { graphs.frame(height: 190).padding(.horizontal, 18).padding(.bottom, 10) }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        let layout = width >= 1000 ? AnyLayout(HStackLayout(alignment: .top, spacing: 4)) : AnyLayout(VStackLayout(spacing: 4))
        layout {
            busiest("CPU usage", Sign(symbol: "cpu", color: Hue.blue), model.processes?.cpu) { Say.cores($0.cpu) }
            busiest("Memory usage", Sign(symbol: "memorychip", color: Hue.teal), model.processes?.memory) { Int64($0.memory).formatted(.byteCount(style: .memory)) }
            space
        }
        .fixedSize(horizontal: false, vertical: true)
        layout {
            saved
            newest
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var machine: some View {
        let counter = model.counter, health = model.health("counter"), old = model.stale("counter")
        return Machine(name: "Counter", chip: "counter", about: ["This Mac", counter.map { "On for \(Say.uptime($0.uptime))" } ?? ""],
                       state: old.map { "Last checked \($0) ago" } ?? (counter == nil ? "Checking" : model.strained ? "Heavy load for 5 min" : health.isEmpty ? "No warnings" : ""), color: counter == nil ? nil : old != nil || model.strained ? Ink.look : Ink.good, health: health, glow: model.glow(.counter)) {
            if let counter {
                VStack(spacing: 3) {
                    if let battery = counter.battery {
                        Fact(name: "Battery", value: "\(Int(battery.percent))%" + (battery.plugged ? ", plugged in" : battery.left.map { ", \(Say.uptime($0)) left" } ?? ""),
                             color: !battery.plugged && battery.percent <= 20 ? Ink.look : Ink.ink, sign: Sign(symbol: battery.plugged ? "bolt.fill" : "battery.75percent", color: Hue.lime))
                    }
                    let names = counter.tmux.map { "\($0.name), \($0.windows) window\($0.windows == 1 ? "" : "s")" }
                    Fact(name: "Terminal", value: names.isEmpty ? "No sessions" : names.count == 1 ? names[0] : "\(names.count) sessions", sign: Sign(symbol: "terminal", color: Hue.cyan)).help(names.joined(separator: "\n"))
                    if let backup = counter.backup {
                        Fact(name: "Backup", value: backup.age, color: backup.overdue ? Ink.look : Ink.ink, sign: Sign(symbol: "externaldrive.badge.checkmark", color: Hue.lime)).help(backup.error ?? "The daily copy of this Mac to Pantry")
                    }
                }
            }
        }
    }

    private var graphs: some View {
        let cores = model.counter?.cores ?? 8, readings = model.past["counter"] ?? []
        let top = max(cores * 1.3, (readings.compactMap { $0.values[0] }.max() ?? 0) * 1.05)
        return Traces(readings: readings, traces: [
            Trace(name: "Load", index: 0, top: top, mark: cores, marked: "\(Int(cores)) cores", color: Hue.blue) { $0.formatted(.number.precision(.fractionLength(1))) },
            Trace(name: "Memory", index: 1, top: 1, color: Hue.teal, say: Say.percent),
        ], span: model.clock, gap: 150, live: model.stale("counter") == nil, names: 72)
        .padding(.horizontal, 10).padding(.vertical, 5)
        .glass()
        .help("Load is how many processes wanted a core in the last minute. The dotted line is all \(Int(cores)) cores: above it, work waits.\nMemory is what apps, macOS and compression use" + (model.counter?.ram.map { ", now \(Say.memory($0))" } ?? ""))
    }

    private func panel<Side: View, Content: View>(_ title: String, _ note: String, _ sign: Sign, cut: CGFloat, @ViewBuilder side: () -> Side = { EmptyView() }, @ViewBuilder _ content: () -> Content) -> some View {
        Plate(cut: cut, lit: model.light(on: .counter)) {
            VStack(alignment: .leading, spacing: 6) {
                Title(text: title, note: note, sign: sign, side: side)
                VStack(alignment: .leading, spacing: 4) { content() }
                    .padding(10).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).glass()
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
        }
    }

    /// The apps that take the most of one thing, each with matching units across rows.
    private func busiest(_ title: String, _ sign: Sign, _ apps: [Processes.App]?, say: @escaping (Processes.App) -> String) -> some View {
        panel(title, model.stale("processes").map { "\($0) ago" } ?? "", sign, cut: 1) {
            if apps == nil { Note(text: "Looking") }
            ForEach(apps ?? []) { app in
                HStack {
                    Text(app.name).foregroundStyle(Ink.ink).truncationMode(.middle)
                    if app.count > 1 { Text("\(app.count)").foregroundStyle(Ink.soft).help("\(app.count) processes, added together") }
                    Spacer(minLength: 6)
                    Text(say(app)).font(Face.smallStrong).foregroundStyle(Ink.ink)
                }
                .font(Face.small).lineLimit(1)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var space: some View {
        let space = model.space
        return panel("What fills the disk", space.map { "Counted \(Say.rough(max(60, Date().timeIntervalSince1970 - $0.at))) ago" } ?? "", Sign(symbol: "chart.pie", color: Hue.copper), cut: 4) {
            if space == nil { Note(text: model.troubles["space"] ?? "Counting. This takes half a minute.") }
            ForEach((space?.items ?? []).prefix(12)) { item in
                Button { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: (item.path as NSString).expandingTildeInPath)]) } label: {
                    HStack {
                        Text(item.path).foregroundStyle(Ink.ink).truncationMode(.middle)
                        Spacer(minLength: 6)
                        Text(Int64(item.bytes).formatted(.byteCount(style: .file))).font(Face.smallStrong).foregroundStyle(Ink.ink)
                    }
                    .font(Face.small).lineLimit(1)
                }
                .buttonStyle(RowStyle()).help("Show \(item.path) in Finder")
            }
            if space != nil { Note(text: "Desktop, Documents, Downloads, photos and other apps' data are not counted, so macOS never has to ask.") }
        }
    }

    /// The worst thing about it: no copy at all, commits that were not pushed, or only edits.
    private static func risk(_ state: String) -> Sign {
        if state.contains("only here") || state.contains("no remote") { return Sign(symbol: "xmark.icloud.fill", color: Hue.pink, name: "No other copy") }
        if state.contains("unpushed") { return Sign(symbol: "arrow.up.circle.fill", color: Hue.blue, name: "Commits to push") }
        return Sign(symbol: "pencil", color: Hue.teal, name: "Uncommitted edits")
    }

    /// Every project with work that is nowhere else, the riskiest first.
    private var saved: some View {
        let unsaved = model.unsaved, items = unsaved?.items ?? []
        let when = unsaved?.at.map { "checked \(Say.rough(max(60, Date().timeIntervalSince1970 - $0))) ago" } ?? ""
        let note = unsaved == nil ? "" : items.isEmpty ? when : "\(items.count) of \(unsaved?.checked.map(String.init) ?? "the") projects, \(when)"
        return panel("Work that is only here", note, Sign(symbol: "icloud.slash", color: Hue.pink), cut: 2) {
            if unsaved == nil { Note(text: "Looking through Developer and School, and Oven's Code") } else if items.isEmpty { Note(text: "None found: every project is on a Git remote or in the Pantry.") }
            ForEach(unsaved?.unchecked ?? [], id: \.self) { Note(text: $0) }
            ForEach(items) { item in
                Button { NSWorkspace.shared.open(URL(fileURLWithPath: (item.path as NSString).expandingTildeInPath)) } label: {
                    Fact(name: item.name + (item.machine.map { " on \(Say.machine($0))" } ?? ""), value: item.state.replacingOccurrences(of: "only here", with: "no known copy"), keeps: .value, sign: Self.risk(item.state)).padding(.vertical, 1)
                }
                .buttonStyle(RowStyle()).disabled(item.machine != nil).help(item.machine.map { "\(item.path) on \(Say.machine($0))" } ?? "Open \(item.path)")
            }
        }
    }

    private var newest: some View {
        let commits = model.commits
        return panel("Newest commits", "", Sign(file: "git", color: Hue.blue), cut: 5) {
            if commits.isEmpty { Note(text: "The newest commits in Developer and School show here.") }
            ForEach(Array(commits.enumerated()), id: \.offset) { _, commit in
                Button { NSWorkspace.shared.open(URL(fileURLWithPath: commit.path)) } label: {
                    HStack(spacing: 8) {
                        Text(commit.repo).font(Face.smallStrong).foregroundStyle(Ink.calm).frame(width: 90, alignment: .leading)
                        Text(commit.title).foregroundStyle(Ink.ink)
                        Spacer(minLength: 4)
                        if commit.machine != nil { Host(machine: commit.machine) }
                        Text(Say.moment(commit.at)).foregroundStyle(Ink.soft)
                    }
                    .font(Face.small).lineLimit(1).padding(.vertical, 2)
                }
                .buttonStyle(RowStyle()).disabled(commit.machine != nil).help("\(commit.title)\n" + (commit.machine.map { "\(commit.path) on \(Say.machine($0))" } ?? "Open \(commit.path)"))
            }
        }
    }
}

// MARK: Sous

struct SousPage: View {
    @State private var showLimits = false
    @EnvironmentObject var model: PassModel
    let width: CGFloat

    var body: some View {
        let now = model.allowance
        Plate(cut: 4, lit: model.light(on: .sous)) {
            VStack(alignment: .leading, spacing: 6) {
                Title(text: "AI limits", note: now.say, color: now.color, sign: Place.sous.sign) {
                    Button("Usage dashboard") { NSWorkspace.shared.open(Pass.usage) }.buttonStyle(LinkStyle())
                }
                if let limits = model.sous?.limits {
                    let shortest = inOrder(limits).filter { $0.span.lowercased().contains("hour") && $0.left != nil }
                    if !shortest.isEmpty {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 185), spacing: 8)], spacing: 8) {
                            ForEach(shortest) { limit in
                                HStack(spacing: 10) {
                                    Dial(part: Double(limit.left ?? 0) / 100, value: limit.amount,
                                         color: limit.low ? Ink.look : Sign.plan(limit.who).color)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(limit.name).font(Face.strong).foregroundStyle(Ink.ink).lineLimit(2)
                                        Text(limit.resets.flatMap(Say.reset).map { "Resets \($0)" } ?? "Reset unknown")
                                            .font(Face.small).foregroundStyle(Ink.soft)
                                    }
                                }
                                .padding(10).frame(maxWidth: .infinity, alignment: .leading).glass()
                            }
                        }
                    }
                }
                if let rows = model.sous?.limits, rows.contains(where: { $0.span.lowercased().contains("hour") && $0.left != nil }) {
                    HistoryToggle(title: "All limits and forecasts", expanded: $showLimits)
                    if showLimits { limits.glass().fixedSize(horizontal: false, vertical: true) }
                } else {
                    limits.glass().fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
        }
        .fixedSize(horizontal: false, vertical: true)
        month
    }

    /// The last 30 days from every command-line tool, which is more than T3 Code sees.
    @ViewBuilder private var month: some View {
        if let usage = model.usage, usage.state == "on" {
            let layout = width >= 1000 ? AnyLayout(HStackLayout(alignment: .top, spacing: 4)) : AnyLayout(VStackLayout(spacing: 4))
            let cached = usage.tokens.map { $0 > 0 ? "\(Say.percent((usage.cached ?? 0) / $0)) cached" : "" } ?? ""
            layout {
                used("By model", "\(Say.tokens(usage.tokens ?? 0)) tokens in 30 days, \(cached)", Sign(symbol: "brain", color: Brand.violet), usage.models ?? [], cut: 1)
                used("By project", "30 days", Sign(symbol: "folder", color: Brand.cobalt), usage.projects ?? [], cut: 3)
                VStack(spacing: 4) {
                    if let machines = usage.machines, machines.count > 1 { ran(on: machines, of: usage.tokens ?? 0) }
                    hits(usage.hits ?? [])
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        } else {
            Plate(cut: 1) { Note(text: model.usage?.note ?? "Reading a month of use").padding(18) }.fixedSize(horizontal: false, vertical: true)
        }
    }

    private func panel<Content: View>(_ title: String, _ note: String, _ sign: Sign, cut: CGFloat, @ViewBuilder _ content: () -> Content) -> some View {
        Plate(cut: cut, lit: model.light(on: .sous)) {
            VStack(alignment: .leading, spacing: 6) {
                Title(text: title, note: note, sign: sign) { EmptyView() }
                VStack(alignment: .leading, spacing: 5) { content() }
                    .padding(10).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).glass()
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
        }
    }

    private func used(_ title: String, _ note: String, _ sign: Sign, _ rows: [Usage.Used], cut: CGFloat) -> some View {
        return panel(title, note, sign, cut: cut) {
            let peak = max(1, rows.map(\.tokens).max() ?? 1)
            ForEach(rows) { row in
                let maker = row.provider.map { _ in Self.maker(row.name) }
                HStack(spacing: 6) {
                    if let maker { Glyph(sign: .maker(maker), size: 12) }
                    Text(row.name).foregroundStyle(Ink.ink).truncationMode(.middle).help(row.name)
                    Spacer(minLength: 6)
                    if row.cost >= 1 { Text(row.cost.formatted(.currency(code: "USD").precision(.fractionLength(0)))).foregroundStyle(Ink.soft) }
                    Text(Say.tokens(row.tokens)).font(Face.smallStrong).foregroundStyle(Ink.ink).frame(width: 46, alignment: .trailing)
                }
                .font(Face.small).lineLimit(1)
                .accessibilityElement(children: .combine)
                if row.provider == nil { Bar(part: row.tokens / peak, color: Ink.calm, height: 4) }
            }
        }
    }

    /// Which machine the agents ran on. One that has stopped answering keeps what it had, and says so.
    private func ran(on machines: [Usage.Machine], of all: Double) -> some View {
        panel("By machine", "30 days", Sign(symbol: "server.rack", color: Brand.violet), cut: 5) {
            ForEach(machines) { machine in
                HStack(spacing: 6) {
                    Text(machine.name).foregroundStyle(Ink.ink)
                    Spacer(minLength: 6)
                    if all > 0 { Text(Say.percent(machine.tokens / all)).foregroundStyle(Ink.soft) }
                    Text(Say.tokens(machine.tokens)).font(Face.smallStrong).foregroundStyle(Ink.ink).frame(width: 46, alignment: .trailing)
                }
                .font(Face.small).lineLimit(1)
                .accessibilityElement(children: .combine)
                Bar(part: all > 0 ? machine.tokens / all : 0, color: Ink.calm, height: 4)
                if machine.silent {
                    Text(machine.seen.map { "Not answering. Counted up to \(Say.moment($0))" } ?? "Not read yet")
                        .font(Face.small).foregroundStyle(Ink.look).lineLimit(2)
                }
            }
        }
    }

    /// Whose model it is, by its name.
    private static func maker(_ model: String) -> String {
        ["claude": "claude", "gpt": "openai", "gemini": "gemini", "deepseek": "deepseek"].first { model.lowercased().contains($0.key) }?.value ?? "other"
    }

    private func hits(_ hits: [Usage.Hit]) -> some View {
        panel("Limits hit", hits.isEmpty ? "None in 30 days" : "The newest first", Sign(symbol: "exclamationmark.octagon", color: Hue.ember), cut: 5) {
            if hits.isEmpty { Note(text: "No limit stopped anything.") }
            ForEach(hits) { hit in
                HStack(spacing: 8) {
                    Glyph(sign: .plan(hit.provider.capitalized), size: 12)
                    Text(hit.message).foregroundStyle(Ink.ink).lineLimit(2)
                    Spacer(minLength: 4)
                    Text(Say.moment(hit.at)).foregroundStyle(Ink.soft).fixedSize()
                }
                .font(Face.small).lineLimit(1).help(hit.message + (hit.resets.map { "\nReset \(Say.away($0))" } ?? ""))
                .accessibilityElement(children: .combine)
            }
        }
    }

    @ViewBuilder private var limits: some View {
        if let limits = model.sous?.limits {
            // A limit nothing was taken from is one line at the end, not a row.
            let every = inOrder(limits), untouched = every.filter { $0.left == 100 && $0.pace == nil }
            let all = every.filter { one in !untouched.contains { $0.id == one.id } }
            let paced = width >= 700
            VStack(alignment: .leading, spacing: 5) {
                Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 13) {
                    GridRow {
                        Text("Limit").gridCellColumns(2)
                        Text("Left").gridColumnAlignment(.trailing)
                        Text("Resets").gridColumnAlignment(.trailing)
                        if paced {
                            Text("Pace").gridColumnAlignment(.trailing)
                            Text("At this pace")
                        }
                    }
                    .foregroundStyle(Ink.soft)
                    ForEach(all) { limit in
                        GridRow {
                            HStack(spacing: 6) { Glyph(sign: .plan(limit.who), size: 14); Text(limit.name).font(Face.strong).foregroundStyle(Ink.ink).lineLimit(3).fixedSize(horizontal: false, vertical: true) }
                            Bar(part: Double(limit.left ?? 0) / 100, color: limit.low ? Ink.look : Sign.plan(limit.who).color, height: 5).frame(minWidth: 24, maxWidth: width < 600 ? 60 : .infinity)
                            Text(limit.amount).font(limit.left == nil ? Face.small : Face.card).foregroundStyle(limit.low ? Ink.look : limit.left == nil ? Ink.soft : Ink.ink)
                            Text(limit.resets.flatMap(Say.reset) ?? (limit.percent == 0 ? "—" : "Unknown")).foregroundStyle(Ink.soft).fixedSize()
                            if paced {
                                Text(Self.pace(limit)).foregroundStyle(limit.pace == nil ? Ink.soft : Ink.ink).fixedSize()
                                Text(limit.out.map(Say.clock) ?? (limit.left == 0 ? "Used up" : limit.pace == nil ? "—" : "Lasts to reset"))
                                    .foregroundStyle(limit.out != nil || limit.left == 0 ? Ink.look : Ink.soft).fixedSize()
                            }
                        }
                        // No room for the columns, so only the one that matters: this will not last.
                        if !paced, let out = limit.out {
                            Text("Runs out about \(Say.clock(out)), at \(Self.pace(limit))").foregroundStyle(Ink.look).padding(.leading, 17)
                        }
                    }
                }
                if !untouched.isEmpty { Text("Not used yet: \(untouched.map(\.name).joined(separator: "; "))").foregroundStyle(Ink.soft).lineLimit(2).padding(.top, 2) }
                if let old = Self.aged(all) { Text(old).foregroundStyle(Ink.soft).lineLimit(2) }
                if let why = model.sous?.why { Text(why).foregroundStyle(Ink.look).lineLimit(2) }
            }
            .font(Face.small).lineLimit(1)
            .padding(.horizontal, 12).padding(.vertical, 9)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .help("Pace is the average since each window began. A ~ means that the number is over 10 minutes old or an estimate" + Set(limits.map(\.who)).sorted().compactMap { who in limits.first { $0.who == who }?.at.map { ".\n\(who)'s numbers are from \(Say.moment($0))" } }.joined()
                  + limits.compactMap { limit in limit.resets.map { "\n\(limit.name) resets \(Say.away($0))" } }.joined())
        } else {
            Note(text: model.sous == nil ? "Checking" : model.sous?.why ?? "The limits are not known")
                .padding(12).frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    /// How much of it goes in an hour, or in a day when that is under one.
    private static func pace(_ limit: Sous.Limit) -> String {
        guard let pace = limit.pace else { return "—" }
        let daily = pace < 1, amount = daily ? pace * 24 : pace
        return "\(amount.formatted(.number.precision(.fractionLength(amount < 10 ? 1 : 0))))%/\(daily ? "day" : "h")"
    }

    /// Each agent's limits together, keeping pools together and the shortest window first.
    private func inOrder(_ limits: [Sous.Limit]) -> [Sous.Limit] {
        let who = limits.map(\.who), windows = ["hour", "da", "week", "month"]
        func pool(_ window: String) -> String {
            var lower = window.lowercased()
            for token in ["rolling ", "5-hour", "weekly", "monthly", "daily", "session"] { lower = lower.replacingOccurrences(of: token, with: "") }
            return lower.trimmingCharacters(in: .whitespaces)
        }
        let pools = limits.map { ($0.who, pool($0.window)) }
        func place(_ limit: Sous.Limit) -> Int {
            let group = who.firstIndex(of: limit.who) ?? 0
            let sub = pools.firstIndex { $0.0 == limit.who && $0.1 == pool(limit.window) } ?? 0
            let span = windows.firstIndex { limit.window.lowercased().contains($0) } ?? windows.count
            return group * 1000 + sub * 10 + span
        }
        return limits.enumerated().sorted { (place($0.element), $0.offset) < (place($1.element), $1.offset) }.map(\.element)
    }

    /// What the ~ is about: "~ Claude's from 25 min ago".
    private static func aged(_ limits: [Sous.Limit]) -> String? {
        let now = Date().timeIntervalSince1970, unsure = limits.filter { !$0.exact && $0.percent != nil }
        let old = unsure.reduce(into: [String: Double]()) { if let at = $1.at, now - at >= 600 { $0[$1.who] = max($0[$1.who] ?? 0, now - at) } }
        let guessed = Set(unsure.map(\.who)).subtracting(old.keys).sorted()
        let said = old.sorted { $0.key < $1.key }.map { "\($0.key)'s from \(Say.rough($0.value)) ago" } + guessed.map { "\($0)'s an estimate" }
        return said.isEmpty ? nil : "~ " + said.joined(separator: ", ")
    }
}
