import AppKit
import SwiftUI

/// The pages, in the order of their tabs. Each tab says how its part is.
enum Place: Int, CaseIterable, Identifiable {
    case needs, agents, pulls, grill, kitchen, counter, tailnet, sous
    var id: Int { rawValue }
    var name: String { ["Home", "Agents", "Pulls", "Grill", "Kitchen", "Counter", "Tailnet", "Sous"][rawValue] }
}

extension PassModel {
    /// How a part is, in two or three words, and the color that goes with it everywhere else.
    func light(_ place: Place) -> (say: String, color: Color) {
        switch place {
        case .needs:
            guard let worst = matters.first else { return unknown.isEmpty ? ("Nothing", Ink.good) : ("Still checking", Ink.look) }
            return (matters.count == 1 ? "1 item" : "\(matters.count) items", worst.color)
        case .agents:
            guard let all = self.all?.working, !all.isEmpty || stale("agents") == nil else { return (agents == nil ? "Checking" : "No answer", agents == nil ? Ink.soft : Ink.look) }
            let asks = all.filter(\.asks).count, busy = all.filter(\.active).count
            return asks > 0 ? ("\(asks) waiting for you", Ink.look) : busy > 0 ? ("\(busy) working", Ink.work) : all.isEmpty ? ("None working", Ink.soft) : ("\(all.count) waiting", Ink.soft)
        case .pulls:
            if let old = stale("pulls") { return ("Checked \(old) ago", Ink.look) }
            guard let open = pullList?.pulls else { return pullList == nil ? ("Checking", Ink.soft) : ("Not known", Ink.look) }
            let yours = open.filter { $0.yours && !mergedHere.contains($0.url) }.count, broken = open.filter { $0.needs?.isEmpty == false }.count
            if yours > 0 { return ("\(yours) to review", Ink.calm) }
            if broken > 0 { return ("\(broken) need\(broken == 1 ? "s" : "") work", Ink.look) }
            return open.isEmpty ? ("None open", Ink.soft) : ("\(pullList?.open ?? open.count) open", Ink.soft)
        case .grill:
            if let job = running.first, doubt(job) == nil {
                if stalled(job) != nil { return ("Stalled", Ink.look) }
                return (job.stage == "running" ? job.fraction.map(Say.done) ?? Say.doing(job) : Say.doing(job), Ink.work)
            }
            return health("grill").first.map { ($0.short, $0.color) } ?? opening
        case .kitchen:
            guard let kitchen, stale("kitchen") == nil || kitchen.state == "unset" else { return (self.kitchen == nil ? "Checking" : "No answer", self.kitchen == nil ? Ink.soft : Ink.look) }
            if kitchen.state == "unset" { return ("Not set up yet", Ink.soft) }
            if let issue = health("kitchen").first { return (issue.short, issue.color) }
            if stale("moves") == nil, let move = moves?.first(where: { $0.ended == nil }) { return (move.phase, Hue.cyan) }
            return ("All machines on", Ink.good)
        case .counter:
            if counter == nil || stale("counter") != nil { return (counter == nil ? "Checking" : "No answer", counter == nil ? Ink.soft : Ink.look) }
            if let issue = health("counter").first {
                if issue.id == "disk", let counter { return ("\(Say.roomy(counter.disk.free)) free", Ink.look) }
                return (issue.short, issue.color)
            }
            return (strained ? ("Heavy load", Ink.look) : ("No warnings", Ink.good))
        case .tailnet:
            guard let tailnet, stale("tailnet") == nil else { return (self.tailnet == nil ? "Checking" : "No answer", self.tailnet == nil ? Ink.soft : Ink.look) }
            return health("tailnet").first.map { ($0.short, $0.color) } ?? (tailnet.state == "on" ? (tailnet.tally, Ink.good) : ("Connecting", Ink.look))
        case .sous:
            if stale("sous") == nil, let low = sous?.limits?.filter(\.low).min(by: { ($0.left ?? 100) < ($1.left ?? 100) }) {
                return ("\(low.amount) left", Ink.look)
            }
            return allowance
        }
    }

    /// "5 to do, 3 to look at": what only the user can settle, and what is good to know.
    var tally: String {
        let all = matters, todo = all.filter { [.question, .failure, .left].contains($0.rank) }.count, look = all.count - todo
        return [todo == 0 ? "" : "\(todo) to do", look == 0 ? "" : "\(look) to look at"].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    /// How much the AI plans still allow, for the one that is worst off.
    var allowance: (say: String, color: Color) {
        if let old = stale("sous") { return ("Checked \(old) ago", Ink.look) }
        let limits = sous?.limits ?? [], low = Set(limits.filter(\.low).map(\.who)).sorted()
        guard let top = limits.filter({ $0.percent != nil }).max(by: { $0.percent! < $1.percent! }) else { return (sous == nil ? "Checking" : "Limits not known", sous == nil ? Ink.soft : Ink.look) }
        if top.left == 0 { return ("\(top.who) is used up", Ink.look) }
        if low.count > 1 { return ("\(low.joined(separator: ", ")) low", Ink.look) }
        if top.low { return ("\(top.who) is low", Ink.look) }
        if let lost = limits.first(where: { $0.percent == nil }) { return ("\(lost.who) is unknown", Ink.look) }
        return sous?.why == nil ? ("Room to work", Ink.good) : ("Some limits unknown", Ink.look)
    }
}

/// What stays on every page: everything in one line, and a tab for each page that says how its part is.
struct TopBar: View {
    @EnvironmentObject var model: PassModel
    let width: CGFloat

    var body: some View {
        Plate(buttons: true) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("The Pass").font(Face.make(17, 680)).foregroundStyle(Ink.ink).accessibilityAddTraits(.isHeader)
                    Spacer()
                    Text(model.page == .needs ? model.tally : model.page.name).font(Face.smallStrong).foregroundStyle(Ink.soft)
                }
                .padding(.leading, 78).padding(.trailing, 20).frame(height: 34).help(model.headline)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: width < 960 ? 4 : 8), spacing: 4) {
                    ForEach(Place.allCases) { tab($0) }
                }
                .padding(.horizontal, 18).padding(.bottom, 10)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func tab(_ place: Place) -> some View {
        let light = model.light(place), lit = model.light(on: place), here = model.page == place
        let inline = width >= 660 && width < 960
        return Button { model.page = place; model.open = nil } label: {
            HStack(spacing: 7) {
                Rectangle().fill(place.sign.color).frame(width: 3)
                let layout = inline ? AnyLayout(HStackLayout(spacing: 5)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 3))
                layout {
                    HStack(spacing: 5) {
                        if width >= 960 { Glyph(sign: place.sign, size: 15) }
                        Text(place.name).font(Face.strong).foregroundStyle(Ink.ink)
                    }
                    if inline { Spacer(minLength: 0) }
                    Text(light.say).font(Face.small).foregroundStyle(light.color).minimumScaleFactor(0.85)
                }
                if !inline { Spacer(minLength: 0) }
            }
            .lineLimit(1).frame(height: inline ? 34 : 48).padding(.trailing, 6)
            // The page that shows is lit in its color and underlined. The others only glow with their work.
            .background(here ? AnyShapeStyle(place.sign.color.opacity(0.30)) : AnyShapeStyle(LinearGradient(colors: [lit.hue.opacity(0.22 * lit.glow), .clear], startPoint: .leading, endPoint: .trailing)), ignoresSafeAreaEdges: [])
            .overlay(alignment: .bottom) { if here { Rectangle().fill(place.sign.color).frame(height: 2) } }
        }
        .buttonStyle(RowStyle()).glass()
        .keyboardShortcut(KeyEquivalent(Character("\(place.rawValue + 1)")))
        .help("\(place.name): \(light.say)\nCommand-\(place.rawValue + 1)")
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(here ? .isSelected : [])
    }
}

/// The name of a plate that is not a machine, with something to click beside it.
struct Title<Side: View>: View {
    let text: String
    var note = ""
    var color = Ink.soft
    let sign: Sign
    @ViewBuilder let side: Side

    var body: some View {
        HStack(spacing: 8) {
            Key(sign: sign, size: 20)
            Text(text).font(Face.name).foregroundStyle(Ink.ink)
            Text(note).foregroundStyle(color)
            Spacer(minLength: 0)
            side
        }
        .lineLimit(1)
    }
}

/// The name of one part of a list.
private struct Part: View {
    let text: String
    var body: some View { Text(text).font(Face.smallStrong).foregroundStyle(Ink.soft).padding(.horizontal, 10).padding(.top, 7).padding(.bottom, 2) }
}

// MARK: Now

/// What the Grill works on, as large as it deserves, and everything that waits for it. Only here while there is something to show.
struct NowPlate: View {
    @EnvironmentObject var model: PassModel
    let width: CGFloat

    var body: some View {
        let running = model.running, waiting = model.waiting
        Plate(cut: 1, lit: model.light(on: .grill)) {
            let layout = width >= 1000 ? AnyLayout(HStackLayout(alignment: .top, spacing: 10)) : AnyLayout(VStackLayout(spacing: 10))
            layout {
                VStack(spacing: 8) {
                    let high: CGFloat = 164, card = width - 60 - (width >= 1000 && !waiting.isEmpty ? 340 : 0)
                    // The picture gets the shape of a frame, and the words get the rest.
                    ForEach(running) { Lead(job: $0, tall: width < 620, look: min(high * 16 / 9, card * 0.5)).frame(height: width < 620 ? nil : high) }
                }
                if !waiting.isEmpty {
                    line(waiting).frame(maxWidth: width >= 1000 && !running.isEmpty ? 330 : .infinity, maxHeight: width >= 1000 ? .infinity : nil, alignment: .topLeading).glass()
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func line(_ waiting: [Job]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Part(text: waiting.count == 1 ? "Next on the Grill" : "\(waiting.count) jobs wait for the Grill")
            ForEach(Array(waiting.enumerated()), id: \.element.id) { i, job in
                Button { model.show(.job(job.id)) } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("\(i + 1)").font(Face.card).foregroundStyle(Ink.soft)
                        Key(sign: .kind(job), size: 26).alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 5 }
                        VStack(alignment: .leading, spacing: 1) {
                            Text(job.name).font(Face.strong).foregroundStyle(Ink.ink)
                            Text(model.turn(job)).foregroundStyle(Ink.ink)
                            Text("\(Say.usual(job)). " + (job.by.map { "Sent by \($0)\(job.machine.map { " on \(Say.machine($0))" } ?? ""), " } ?? job.machine.map { "Sent from \(Say.machine($0)), " } ?? "") + "\(job.by == nil && job.machine == nil ? "Has" : "has") waited \(Say.rough(Date().timeIntervalSince1970 - job.started))").font(Face.small).foregroundStyle(Ink.soft)
                        }
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        Leads()
                    }
                    .padding(.horizontal, 12).padding(.vertical, 6)
                }
                .buttonStyle(RowStyle())
            }
        }
        .padding(.bottom, 8)
    }
}

// MARK: Needs you

/// Everything that waits for the user, whole, sorted by what kind of thing it is, with what can be done about it beside it.
struct NeedsPlate: View {
    @State private var showAll = false
    @EnvironmentObject var model: PassModel

    var body: some View {
        let all = model.matters, unknown = model.unknown, silent = unknown.filter { name in !model.troubles.keys.contains { PassModel.parts[$0] == name } }
        func priority(_ item: Matter) -> Int {
            if item.rank == .question { return 0 }
            if item.pull?.waits == true { return 1 }
            if item.rank == .failure { return 2 }
            return item.rank == .ready ? 3 : item.rank.rawValue + 1
        }
        let items = all.filter { $0.rank != .left }.sorted { priority($0) < priority($1) }
        let limit = max(3, items.prefix { priority($0) <= 1 }.count)
        let visible = showAll ? items.count : limit
        let tasks = model.owed, firstTasks = max(0, 3 - items.count)
        let extra = max(0, items.count - limit) + max(0, tasks.count - firstTasks)
        return Plate(cut: 2, lit: Lit(hue: Brand.scarlet)) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Needs you").font(Face.name).foregroundStyle(Ink.ink)
                    Spacer()
                    if let last = model.undo { Button("Undo") { model.reopen(last) }.buttonStyle(LinkStyle()) }
                    Text("\(all.count) item\(all.count == 1 ? "" : "s")").font(Face.small).foregroundStyle(Ink.soft)
                }
                VStack(alignment: .leading, spacing: 0) {
                    if all.isEmpty {
                        Text(unknown.isEmpty ? "You’re all caught up." : "Still checking").foregroundStyle(unknown.isEmpty ? Ink.soft : Ink.look).padding(12)
                    }
                    ForEach(items.prefix(visible)) { matter in
                        row(matter)
                        Divider()
                    }
                    ForEach(tasks.prefix(showAll ? tasks.count : firstTasks)) { Todo(one: $0, from: true); Divider() }
                    if extra > 0 {
                        Button(showAll ? "Show fewer" : "Show all \(all.count) items") { showAll.toggle() }.buttonStyle(LinkStyle()).padding(11)
                    }
                    if !silent.isEmpty { Text("Not checked: \(silent.joined(separator: ", "))").font(Face.small).foregroundStyle(Ink.look).padding(10) }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading).glass()
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
        }
    }

    private func row(_ matter: Matter) -> some View {
        HStack(spacing: 7) {
            if case .none = matter.go { face(matter) } else { Button { follow(matter.go) } label: { face(matter) }.buttonStyle(RowStyle()) }
            if let pull = matter.pull {
                MergeButton(pull: pull)
            } else if matter.id == "disk" {
                Button("Inspect") { model.page = .counter }.buttonStyle(ConsoleKey())
            } else if matter.id.hasPrefix("limit ") {
                Button("Limits") { model.page = .sous }.buttonStyle(ConsoleKey())
            } else if matter.dismiss {
                Button("Dismiss") { model.dismiss(matter.id) }.buttonStyle(ConsoleKey())
            } else if case .agent = matter.go {
                Button("Open") { follow(matter.go) }.buttonStyle(ConsoleKey())
            }
        }.padding(.trailing, 10)
    }

    private func follow(_ go: Matter.Go) {
        switch go {
        case .job(let id): model.show(.job(id))
        case .link(let url): NSWorkspace.shared.open(url)
        case .page(let page): model.page = page
        case .agent(let id): model.show(.agent(id))
        case .pull(let url): model.show(.pull(url))
        case .none: break
        }
    }

    private func face(_ matter: Matter) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Glyph(sign: .matter(matter, model), size: 17).padding(.top, 3)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Text(matter.title).font(Face.strong).foregroundStyle(Ink.ink).lineLimit(showAll ? nil : 2)
                    switch matter.go { case .none: EmptyView(); case .link: Leads(out: true); default: Leads() }
                }
                // Long enough for a whole question or error. The rest is one click away.
                Text(matter.pull.map { "\($0.repo) #\($0.number) · \($0.state ?? "Open")" } ?? matter.note).font(Face.small).foregroundStyle(matter.color == Ink.fail || matter.rank == .question ? matter.color : Ink.soft).lineLimit(showAll || matter.rank == .question ? nil : 2)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 10).padding(.vertical, 12)
        .help("\(matter.title)\n\(matter.note)")
        .accessibilityElement(children: .combine)
    }
}

/// One click approves a pull request, if it waits for that, and merges it.
struct MergeButton: View {
    @EnvironmentObject var model: PassModel
    let pull: Sous.Pull
    var big = false

    var body: some View {
        let busy = model.merging.contains(pull.url)
        let action = busy ? "Merging…" : pull.waits == true ? "Approve & merge" : "Merge"
        if model.mergedHere.contains(pull.url) {
            Text("Merged").font(Face.strong).foregroundStyle(Ink.good)
        } else {
            Group {
                if big {
                    Button(action) { model.merge(pull) }.buttonStyle(KeyStyle(color: busy ? Ink.work : Ink.good))
                } else if pull.ready != true && pull.waits != true {
                    Button("Review") { model.show(.pull(pull.url)) }.buttonStyle(ConsoleKey())
                } else {
                    Button { model.merge(pull) } label: {
                        Text(action).padding(.horizontal, 9).padding(.vertical, 2)
                            .overlay { Rectangle().strokeBorder((busy ? Ink.work : Ink.calm).opacity(0.7), lineWidth: 1) }
                    }
                    .buttonStyle(LinkStyle(color: busy ? Ink.work : Ink.calm, font: Face.strong))
                }
            }
            .disabled(busy).fixedSize()
            .help(!big && pull.ready != true && pull.waits != true ? "Review the changes before merging" : pull.waits == true ? "Approves it, waits for GitHub, then merges the commit shown here" : "Merges the commit shown here")
        }
    }
}

/// Which machine a thread is on.
struct Host: View {
    let machine: String?
    var body: some View {
        Text(Say.host(machine)).font(Face.make(10, 650)).foregroundStyle(machine == nil ? Ink.soft : Brand.frost)
            .padding(.horizontal, 5).padding(.vertical, 1)
            .overlay { RoundedRectangle(cornerRadius: 2).strokeBorder((machine == nil ? Ink.soft : Brand.frost).opacity(0.45), lineWidth: 1) }
            .fixedSize()
    }
}

/// How full an agent's context is. Yellow once it is close to being cut down.
struct Fill: View {
    let context: [Double]
    var word = true

    var body: some View {
        let part = share(context), full = part >= 0.8
        HStack(spacing: 6) {
            Bar(part: part, color: full ? Ink.look : Ink.calm, height: 4).frame(width: 44)
            Text(Say.percent(part) + (word ? " context" : "")).font(Face.small).foregroundStyle(full ? Ink.look : Ink.soft)
        }
        .fixedSize()
        .help("\(Say.tokens(context.first ?? 0)) of \(Say.tokens(context.last ?? 0)) tokens")
        .accessibilityElement(children: .combine)
    }
}
