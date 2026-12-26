import AppKit
import SwiftUI

func share(_ pair: [Double]) -> Double { pair.count == 2 && pair[1] > 0 ? pair[0] / pair[1] : 0 }

/// A newest thing in a slot: a mark, what it was, and where or when.
struct Newest: View {
    let title, about, at: String
    var lines = 1
    /// It opens in another app.
    var out = false
    var act: (() -> Void)?

    var body: some View {
        Button { act?() } label: {
            HStack(spacing: 12) {
                Key(sign: Sign(file: "git", color: Hue.blue), size: 28).frame(width: 36)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(Face.strong).foregroundStyle(Ink.ink).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    Text(about).font(Face.small).foregroundStyle(Ink.soft).lineLimit(lines).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                Text(at).font(Face.small).foregroundStyle(Ink.soft).fixedSize()
                if act != nil { Leads(out: out) }
            }
            .lineLimit(1)
            .padding(.leading, 6).padding(.trailing, 12)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity, minHeight: 46)
        }
        .buttonStyle(RowStyle())
        .disabled(act == nil)
        .slot()
        .help("\(title)\n\(about)")
        .accessibilityElement(children: .combine)
    }
}

/// A slot with nothing in it yet.
struct Vacant: View {
    let text: String
    var body: some View {
        Text(text).font(Face.small).foregroundStyle(Ink.soft).padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 46, maxHeight: 46, alignment: .leading).slot()
    }
}

/// Every machine has the same two columns: which one it is and how full, then what it did and how that went.
struct Halves<Left: View, Right: View>: View {
    let width: CGFloat
    @ViewBuilder let left: Left
    @ViewBuilder let right: Right

    var body: some View {
        let layout = width >= 760 ? AnyLayout(HStackLayout(alignment: .top, spacing: 14)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
        layout {
            VStack(alignment: .leading, spacing: 7) { left }.frame(width: width >= 760 ? 200 : nil)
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

struct GrillPlate: View {
    @EnvironmentObject var model: PassModel
    let width: CGFloat
    @State private var more = false

    var body: some View {
        Plate(cut: 1, lit: model.light(on: .grill)) {
            Halves(width: width) {
                machine
                if on { VStack(spacing: 6) { vram; memory; disk; cpu } }
            } right: {
                finished
                graphs.frame(height: width >= 1000 ? 150 : 170)
            }
        }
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

    /// What it finished, newest first, each with its picture. Two rows, and then all of them.
    @ViewBuilder private var finished: some View {
        let over = model.over, room = width >= 760 ? width - 250 : width - 36, columns = max(2, Int(room / 150)), some = Array(over.prefix(more ? over.count : columns)), bad = model.unfixed.count
        if over.isEmpty {
            HStack {
                Text(model.jobs == nil ? "Reading the jobs" : "No jobs yet. Send one from any project folder.").foregroundStyle(Ink.soft)
                Spacer(minLength: 8)
                if model.jobs != nil { CopyButton(title: "Copy an example", text: "cook grill run --name \"Chip City loop\" blender -b scene.blend -a") }
            }
            .padding(.horizontal, 14).frame(maxWidth: .infinity, minHeight: 46, maxHeight: 46).slot()
        } else {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 12) {
                    Text("Finished jobs").font(Face.card).foregroundStyle(Ink.ink)
                    Text("The last \(over.count), \(Say.span(over.reduce(0) { $0 + max(0, ($1.ended ?? 0) - ($1.ran ?? $1.ended ?? 0)) })) of work in all").foregroundStyle(Ink.soft)
                    if width >= 1000 {
                        ForEach(Job.Sort.allCases, id: \.self) { sort in
                            let count = over.filter { $0.sort == sort }.count
                            if count > 0 { HStack(spacing: 5) { Glyph(sign: sort.sign); Text(sort.many(count)).foregroundStyle(Ink.soft) } }
                        }
                    }
                    if bad > 0 { Text("\(bad) failed").font(Face.strong).foregroundStyle(Ink.fail) }
                    Spacer(minLength: 0)
                    if over.count > columns { Button(more ? "Show fewer" : "Show all \(over.count)") { more.toggle() }.buttonStyle(LinkStyle()) }
                }
                .lineLimit(1)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: columns), spacing: 6) {
                    ForEach(some) { job in
                        Button { model.open = .job(job.id) } label: { JobRow(job: job, tall: true).padding(5).frame(height: 116) }
                            .buttonStyle(RowStyle()).slot().help("\(job.name). \(Say.ending(job)), \(Say.files(job))")
                    }
                }
            }
        }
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
                ], span: model.clock, jobs: runs, open: { model.open = .job($0) }, share: [34, 26, 26], live: live) { at in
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

/// The machines this Proxmox host is for. Sizes and jobs are from HOUSE-RULES.md, and t3os is a trial in its own VM.
let brigade = [(name: "stove", job: "Builds and agents", sign: Sign(symbol: "hammer.fill", color: Brand.cobalt)), (name: "oven", job: "Sites and apps", sign: Sign(symbol: "globe", color: Brand.frost)),
                       (name: "pantry", job: "Files and services", sign: Sign(symbol: "externaldrive.fill", color: Brand.violet)), (name: "t3os", job: "Agent trial VM", sign: Sign(symbol: "flask.fill", color: Brand.steel))]

struct KitchenPlate: View {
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
                          : kitchen == nil ? "Checking" : width < 620 ? "Not set up yet" : "Not set up yet. Stove, Oven and Pantry get their own plates once it is connected.")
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
                    ForEach(kitchen?.stores ?? [], id: \.name) { store in
                        Meter(name: "\(store.name), \(Say.percent(share(store.disk))) used", value: Say.free(store.disk), part: share(store.disk), warn: PassModel.full, sign: Measure.disk)
                    }
                }
                .frame(width: width >= 860 ? min(280, width * 0.2) : nil)
            }
            history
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
                    Text(done.count == 1 ? "\(last.name) is in Pantry" : "\(done.count) moves to Pantry are done").font(Face.strong).foregroundStyle(Ink.ink)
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
            let columns = width >= 1100 ? min(4, machines.count) : width >= 700 ? 2 : 1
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
            .frame(height: 108)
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
                    Text(on ? "VM running" : guest.state.capitalized).font(Face.strong).foregroundStyle(on ? Ink.good : Ink.fail)
                }
                Text(known?.job ?? "Machine \(guest.id)").font(Face.small).foregroundStyle(Ink.soft)
            }
            if on {
                Meter(name: "CPU", value: Say.percent(guest.cpu), part: guest.cpu, sign: Measure.cpu)
                Meter(name: "Memory", value: Say.memory(guest.memory), part: share(guest.memory), warn: 0.95, sign: Measure.memory)
                // The fullest one is the one to watch. Its own disk, or the one that holds the data.
                if let volume = guest.volumes?.max(by: { share($0.disk) < share($1.disk) }) {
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

/// Something on its way from this Mac to Pantry: how far it is, or how it ended.
private struct MoveRow: View {
    let move: Moves.Move

    var body: some View {
        let failed = move.stage == "failed", going = move.ended == nil, part = move.size > 0 ? min(1, move.bytes / move.size) : 0
        let color = failed ? Ink.fail : going ? Ink.work : Ink.good
        VStack(spacing: 4) {
            HStack(spacing: 10) {
                Glyph(sign: Sign(symbol: "externaldrive.fill", color: Brand.violet), size: 14)
                Text(going ? "Moving \(move.name) to Pantry" : failed ? "\(move.name) did not move" : "\(move.name) is in Pantry").font(Face.strong).foregroundStyle(Ink.ink)
                Text(detail).font(Face.small).foregroundStyle(failed ? Ink.fail : Ink.soft).help(move.note ?? "")
                Spacer(minLength: 8)
                Text(going ? Say.percent(part) : "\(failed ? "Stopped" : "Done") \(Say.when(move.ended ?? move.started))").font(Face.strong).foregroundStyle(color)
            }
            .lineLimit(1)
            if going { Bar(part: part, color: color) }
        }
        .padding(.horizontal, 10).padding(.vertical, 5)
        .slot()
        .accessibilityElement(children: .combine)
    }

    private var detail: String {
        let size = Int64(move.size).formatted(.byteCount(style: .file))
        if move.stage == "failed" { return move.note ?? "" }
        if move.ended != nil { return "\(move.of) files, \(size). \(move.note ?? "")" }
        let step = ["reading": "Step 1 of 3, reading. What is only in iCloud downloads now", "comparing": "Step 2 of 3, comparing with Pantry",
                    "copying": "Step 2 of 3, copying", "checking": "Step 3 of 3, checking Pantry's copy"][move.stage] ?? move.stage
        return "\(step). \(move.done) of \(move.of) files, \(size)"
    }
}

// MARK: The Counter

struct CounterPlate: View {
    @EnvironmentObject var model: PassModel
    let width: CGFloat
    @State private var more = false
    private static let few = 5

    var body: some View {
        Plate(cut: 3, lit: model.light(on: .counter)) {
            Halves(width: width) { machine } right: {
                newest
                let layout = width >= 1000 ? AnyLayout(HStackLayout(alignment: .top, spacing: 10)) : AnyLayout(VStackLayout(spacing: 10))
                layout {
                    graphs.frame(minHeight: 130, maxHeight: .infinity)
                    saved
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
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
                    Meter(name: "Disk, \(Int(counter.disk.used_percent))% used", value: "\(Say.roomy(counter.disk.free)) free", part: counter.disk.used_percent / 100, warn: counter.disk.short ? 0 : 2, sign: Measure.disk).padding(.vertical, 2)
                }
            }
        }
    }

    @ViewBuilder private var newest: some View {
        if let commit = model.counter?.commit {
            Newest(title: commit.title, about: "Newest commit, in \(commit.repo)", at: Say.moment(commit.at), out: true) { NSWorkspace.shared.open(URL(fileURLWithPath: commit.path)) }
        } else {
            Vacant(text: "The newest commit shows here")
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

    /// The worst thing about it: no copy at all, commits that were not pushed, or only edits.
    private static func risk(_ state: String) -> Sign {
        if state.contains("only here") || state.contains("no remote") { return Sign(symbol: "xmark.icloud.fill", color: Hue.pink, name: "No other copy") }
        if state.contains("unpushed") { return Sign(symbol: "arrow.up.circle.fill", color: Hue.blue, name: "Commits to push") }
        return Sign(symbol: "pencil", color: Hue.teal, name: "Uncommitted edits")
    }

    /// Every project with work that is nowhere else, the riskiest first.
    @ViewBuilder private var saved: some View {
        if let unsaved = model.unsaved {
            let items = unsaved.items, when = unsaved.at.map { ", checked \(Say.rough(max(60, Date().timeIntervalSince1970 - $0))) ago" } ?? ""
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(items.isEmpty ? "No local-only work found" : "Local-only work").font(Face.strong).foregroundStyle(Ink.ink)
                    Text(items.isEmpty ? String(when.dropFirst(2)).capitalized : "\(items.count) of \(unsaved.checked.map(String.init) ?? "the") projects").font(Face.small).foregroundStyle(Ink.soft)
                    Spacer(minLength: 0)
                    if items.count > Self.few { Button(more ? "Show fewer" : "Show all \(items.count)") { more.toggle() }.buttonStyle(LinkStyle()) }
                }
                .lineLimit(1)
                .help("Work that is on no Git remote and not in the Pantry, in Developer and School, the riskiest first\(when). Other backups, like Time Machine, are not looked at")
                ForEach(items.prefix(more ? items.count : Self.few)) { item in
                    Button { NSWorkspace.shared.open(URL(fileURLWithPath: (item.path as NSString).expandingTildeInPath)) } label: {
                        Fact(name: item.name, value: item.state.replacingOccurrences(of: "only here", with: "no known copy"), keeps: .value, sign: Self.risk(item.state)).padding(.vertical, 1)
                    }
                    .buttonStyle(RowStyle()).help("Open \(item.path)")
                }
            }
            .padding(.horizontal, 10).padding(.vertical, 7)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .glass()
        }
    }
}

// MARK: Sous

struct SousPlate: View {
    @EnvironmentObject var model: PassModel
    let width: CGFloat

    var body: some View {
        let now = model.allowance
        Plate(cut: 4, lit: model.light(on: .sous)) {
            VStack(alignment: .leading, spacing: 6) {
                Title(text: "Sous", note: now.say, color: now.color, sign: Place.sous.sign) {
                    Button("Usage dashboard") { NSWorkspace.shared.open(Pass.usage) }.buttonStyle(LinkStyle())
                }
                limits.glass().fixedSize(horizontal: false, vertical: true)
                pulls.glass()
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
        }
    }

    /// Every open pull request with how far it is, and the last one that was merged.
    private var pulls: some View {
        let sous = model.sous, open = sous?.pulls ?? []
        return VStack(alignment: .leading, spacing: 0) {
            Text(sous?.pulls == nil ? sous == nil ? "Checking the pull requests" : "The pull requests are not known" : open.isEmpty ? "No open pull requests" : "\(sous?.open ?? open.count) open pull request\((sous?.open ?? open.count) == 1 ? "" : "s")")
                .font(Face.strong).foregroundStyle(Ink.ink).padding(.horizontal, 10).padding(.bottom, 2)
            ForEach(open) { pull in
                let failed = model.unmerged[pull.url]
                HStack(spacing: 0) {
                    row(pull, pull.draft ? .draft : .pull, failed.map { "Not merged: \($0)" } ?? (pull.ready == true ? "Ready to merge. \(pull.state ?? "")" : pull.state ?? "Open"),
                        failed != nil ? Ink.fail : pull.ready == true ? Ink.good : pull.needs?.isEmpty == false || pull.waits == true ? Ink.look : Ink.soft)
                    if pull.can == true { MergeButton(pull: pull).padding(.trailing, 12) }
                }
            }
            if let merged = sous?.merged {
                Text("Merged last").font(Face.smallStrong).foregroundStyle(Ink.soft).padding(.horizontal, 10).padding(.top, 5)
                row(merged, .merged, Say.when(merged.closed).prefix(1).uppercased() + Say.when(merged.closed).dropFirst(), Ink.soft)
            }
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func row(_ pull: Sous.Pull, _ sign: Sign, _ state: String, _ color: Color) -> some View {
        Button { visit(pull.url) } label: {
            HStack(alignment: .top, spacing: 8) {
              Key(sign: sign, size: 20).padding(.top, 2)
              VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) { Text(pull.title).font(Face.strong).foregroundStyle(Ink.ink).lineLimit(1); Leads(out: true) }
                (Text("\(pull.repo) #\(pull.number). ").foregroundStyle(Ink.soft) + Text(state).foregroundStyle(color)).font(Face.small)
              }
            }
            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 10).padding(.vertical, 2)
        }
        .buttonStyle(RowStyle())
    }

    @ViewBuilder private var limits: some View {
        if let limits = model.sous?.limits {
            // A limit nothing was taken from is one line at the end, not a row.
            let every = inOrder(limits), untouched = every.filter { $0.left == 100 && $0.pace == nil }
            let all = every.filter { one in !untouched.contains { $0.id == one.id } }
            let paced = width >= 540, drawn = width >= 640
            Button { NSWorkspace.shared.open(Pass.usage) } label: {
                VStack(alignment: .leading, spacing: 5) {
                    Grid(alignment: .leading, horizontalSpacing: 9, verticalSpacing: 3) {
                        GridRow {
                            Text("AI limits").gridCellColumns(2)
                            Text("Left").gridColumnAlignment(.trailing)
                            Text("Resets").gridColumnAlignment(.trailing)
                            if paced {
                                Text("Pace").gridColumnAlignment(.trailing)
                                Text("Runs out")
                                if drawn { Text("This window") }
                            }
                        }
                        .foregroundStyle(Ink.soft)
                        ForEach(all) { limit in
                            GridRow {
                                HStack(spacing: 5) { Glyph(sign: .plan(limit.who), size: 12); Text(limit.name).foregroundStyle(Ink.ink) }.fixedSize()
                                Bar(part: Double(limit.left ?? 0) / 100, color: limit.low ? Ink.look : Sign.plan(limit.who).color).frame(minWidth: 24)
                                Text(limit.amount).font(limit.left == nil ? Face.small : Face.strong).foregroundStyle(limit.low ? Ink.look : limit.left == nil ? Ink.soft : Ink.ink)
                                Text(limit.resets.flatMap(Say.reset) ?? (limit.percent == 0 ? "—" : "Unknown")).foregroundStyle(Ink.soft).fixedSize()
                                if paced {
                                    Text(Self.pace(limit)).foregroundStyle(limit.pace == nil ? Ink.soft : Ink.ink).fixedSize()
                                    Text(limit.out.map(Say.clock) ?? (limit.left == 0 ? "Used up" : limit.pace == nil ? "—" : "After reset"))
                                        .foregroundStyle(limit.out != nil || limit.left == 0 ? Ink.look : Ink.soft).fixedSize()
                                    if drawn { Spark(limit: limit).frame(width: 74, height: 12) }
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
                .padding(.horizontal, 10).padding(.vertical, 7)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .buttonStyle(RowStyle())
            .help("Opens the usage dashboard. Pace is the average since each window began. A ~ means that the number is over 10 minutes old or an estimate" + Set(limits.map(\.who)).sorted().compactMap { who in limits.first { $0.who == who }?.at.map { ".\n\(who)'s numbers are from \(Say.moment($0))" } }.joined()
                  + limits.compactMap { limit in limit.resets.map { "\n\(limit.name) resets \(Say.away($0))" } }.joined())
            .accessibilityHint("Opens the usage dashboard")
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

    private func visit(_ link: String) { if let url = URL(string: link), url.scheme == "https" { NSWorkspace.shared.open(url) } }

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

/// A limit over its window: how much was used, from the left when it began to the right when it starts again. Dotted: on at this pace.
struct Spark: View {
    let limit: Sous.Limit

    var body: some View {
        let line = limit.line ?? [], now = Date().timeIntervalSince1970
        let from = limit.begins ?? now - 86_400, to = max(limit.resets ?? now, now)
        Canvas { draw, size in
            let color = limit.low || limit.out != nil ? Ink.look : Sign.plan(limit.who).color
            func point(_ at: Double, _ used: Double) -> CGPoint {
                CGPoint(x: size.width * min(1, max(0, (at - from) / max(1, to - from))), y: 1.5 + (size.height - 3) * (1 - min(100, used) / 100))
            }
            draw.fill(Path(CGRect(x: 0, y: size.height - 1, width: size.width, height: 1)), with: .color(Ink.line))
            draw.fill(Path(CGRect(x: 0, y: 1, width: size.width, height: 1)), with: .color(Ink.line.opacity(0.7)))
            let points = line.filter { $0.count == 2 }.map { point($0[0], $0[1]) }
            guard let last = points.last, limit.percent != nil else { return }
            draw.stroke(Path { $0.addLines(points) }, with: .color(color), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
            if let pace = limit.pace, let used = limit.percent {
                let end = limit.out ?? to
                draw.stroke(Path { $0.move(to: last); $0.addLine(to: point(end, used + pace * (end - now) / 3600)) }, with: .color(color.opacity(0.7)), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
            }
            draw.fill(Path(ellipseIn: CGRect(x: min(last.x, size.width - 2) - 2, y: last.y - 2, width: 4, height: 4)), with: .color(color))
        }
        .accessibilityHidden(true)
    }
}
