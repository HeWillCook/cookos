import AppKit
import SwiftUI

/// The parts of the page, in the order they come. The strip at the top says how each is, and leads to it.
enum Place: Int, CaseIterable, Identifiable {
    case needs, agents, grill, kitchen, counter, tailnet, sous
    var id: Int { rawValue }
    var name: String { ["Needs you", "Agents", "Grill", "Kitchen", "Counter", "Tailnet", "Sous"][rawValue] }
}

extension PassModel {
    /// How a part is, in two or three words, and the color that goes with it everywhere else.
    func light(_ place: Place) -> (say: String, color: Color) {
        switch place {
        case .needs:
            guard let worst = matters.first else { return unknown.isEmpty ? ("Nothing", Ink.good) : ("Still checking", Ink.look) }
            return (tally, worst.color)
        case .agents:
            guard let all = self.all?.working, !all.isEmpty || stale("agents") == nil else { return (agents == nil ? "Checking" : "No answer", agents == nil ? Ink.soft : Ink.look) }
            let asks = all.filter(\.asks).count, busy = all.filter(\.active).count
            return asks > 0 ? ("\(asks) waiting for you", Ink.look) : busy > 0 ? ("\(busy) working", Ink.work) : all.isEmpty ? ("None working", Ink.soft) : ("\(all.count) waiting", Ink.soft)
        case .grill:
            if let job = running.first, doubt(job) == nil { return (Say.doing(job) + (job.stage == "running" ? job.fraction.map { ", \(Say.done($0))" } ?? "" : ""), stalled(job) == nil ? Ink.work : Ink.look) }
            return health("grill").first.map { ($0.short, $0.color) } ?? opening
        case .kitchen:
            guard let kitchen, stale("kitchen") == nil || kitchen.state == "unset" else { return (self.kitchen == nil ? "Checking" : "No answer", self.kitchen == nil ? Ink.soft : Ink.look) }
            if kitchen.state == "unset" { return ("Not set up yet", Ink.soft) }
            return health("kitchen").first.map { ($0.short, $0.color) } ?? ("All machines on", Ink.good)
        case .counter:
            if counter == nil || stale("counter") != nil { return (counter == nil ? "Checking" : "No answer", counter == nil ? Ink.soft : Ink.look) }
            return health("counter").first.map { ($0.short, $0.color) } ?? (strained ? ("Heavy load", Ink.look) : ("No warnings", Ink.good))
        case .tailnet:
            guard let tailnet, stale("tailnet") == nil else { return (self.tailnet == nil ? "Checking" : "No answer", self.tailnet == nil ? Ink.soft : Ink.look) }
            return health("tailnet").first.map { ($0.short, $0.color) } ?? (tailnet.state == "on" ? (tailnet.tally, Ink.good) : ("Connecting", Ink.look))
        case .sous: return allowance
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

/// What stays when the page scrolls: everything in one line, and how each part is.
struct TopBar: View {
    @EnvironmentObject var model: PassModel
    let width: CGFloat

    var body: some View {
        Plate(buttons: true) {
            VStack(alignment: .leading, spacing: 0) {
                Text(model.headline).font(Face.title).foregroundStyle(Ink.ink).lineLimit(1).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader)
                    .padding(.leading, 78).padding(.trailing, 18).frame(height: 32)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: width < 620 ? 3 : width < 1100 ? 4 : 7), spacing: 6) {
                    ForEach(Place.allCases) { place in
                        let light = model.light(place), lit = model.light(on: place)
                        Button { model.jump = place } label: {
                            HStack(spacing: width < 620 ? 6 : 9) {
                                Rectangle().fill(light.color).frame(width: 3)
                                Glyph(sign: place.sign, size: width < 620 ? 14 : 19).frame(width: width < 620 ? 17 : 24).opacity(0.7 + 0.3 * lit.glow)
                                    .shadow(color: lit.hue.opacity(0.9 * lit.glow), radius: 6)
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(place.name).font(Face.strong).foregroundStyle(Ink.ink)
                                    Text(light.say).font(Face.small).foregroundStyle(light.color).minimumScaleFactor(0.85)
                                }
                                Spacer(minLength: 0)
                            }
                            .lineLimit(1).frame(height: 38).padding(.trailing, 6)
                            .background(LinearGradient(colors: [lit.hue.opacity(0.30 * lit.glow), .clear], startPoint: .leading, endPoint: .trailing), ignoresSafeAreaEdges: [])
                            .animation(.easeInOut(duration: 1.2), value: lit)
                            .geometryGroup()
                        }
                        .buttonStyle(RowStyle()).glass()
                        .keyboardShortcut(KeyEquivalent(Character("\(place.rawValue + 1)")))
                        .help("Go to \(place.name), Command-\(place.rawValue + 1)")
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.horizontal, 22).padding(.bottom, 9)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// The name of a plate that is not a machine, with something to click beside it.
struct Title<Side: View>: View {
    let text: String
    var note = ""
    let sign: Sign
    @ViewBuilder let side: Side

    var body: some View {
        HStack(spacing: 10) {
            Key(sign: sign, size: 26)
            Text(text).font(Face.name).foregroundStyle(Ink.ink)
            Text(note).foregroundStyle(Ink.soft)
            Spacer(minLength: 0)
            side
        }
        .lineLimit(1)
    }
}

/// The name of one part of a list.
private struct Part: View {
    let text: String
    var body: some View { Text(text).font(Face.smallStrong).foregroundStyle(Ink.soft).padding(.horizontal, 12).padding(.top, 12).padding(.bottom, 3) }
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
                    let high: CGFloat = width < 1000 ? 236 : 330, card = width - 60 - (width >= 1000 && !waiting.isEmpty ? 340 : 0)
                    // The picture gets the shape of a frame, and the words get the rest.
                    ForEach(running) { Lead(job: $0, tall: width < 620, look: min(high * 16 / 9, card * 0.5), log: width >= 1000).frame(height: width < 620 ? nil : high) }
                }
                if !waiting.isEmpty {
                    line(waiting).frame(maxWidth: width >= 1000 && !running.isEmpty ? 330 : .infinity, maxHeight: width >= 1000 ? .infinity : nil, alignment: .topLeading).glass()
                }
            }
            .padding(.horizontal, 22).padding(.vertical, 12)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func line(_ waiting: [Job]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Part(text: waiting.count == 1 ? "Next on the Grill" : "\(waiting.count) jobs wait for the Grill")
            ForEach(Array(waiting.enumerated()), id: \.element.id) { i, job in
                Button { model.open = .job(job.id) } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("\(i + 1)").font(Face.card).foregroundStyle(Ink.soft)
                        Key(sign: .kind(job), size: 26).alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 5 }
                        VStack(alignment: .leading, spacing: 1) {
                            Text(job.name).font(Face.strong).foregroundStyle(Ink.ink)
                            Text(model.turn(job)).foregroundStyle(Ink.ink)
                            Text("\(Say.usual(job)). " + (job.by.map { "Sent by \($0), " } ?? "") + "\(job.by == nil ? "Has" : "has") waited \(Say.rough(Date().timeIntervalSince1970 - job.started))").font(Face.small).foregroundStyle(Ink.soft)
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
    @EnvironmentObject var model: PassModel

    var body: some View {
        let all = model.matters, unknown = model.unknown, silent = unknown.filter { name in !model.troubles.keys.contains { PassModel.parts[$0] == name } }
        let settled = model.left.filter(\.answered).count
        Plate(right: true, cut: 2, lit: model.light(on: .needs)) {
            VStack(alignment: .leading, spacing: 8) {
                Title(text: "Needs you", note: model.tally, sign: Place.needs.sign) {
                    if let last = model.undo { Button("Undo") { model.reopen(last) }.buttonStyle(LinkStyle()).help("Put back what you just ticked or dismissed") }
                }
                VStack(alignment: .leading, spacing: 0) {
                    if all.isEmpty {
                        Text(unknown.isEmpty ? "Nothing. No questions, failures, full disks or limits running out." : "Still checking").foregroundStyle(unknown.isEmpty ? Ink.soft : Ink.look).padding(12)
                    }
                    group("Waiting for your answer", all.filter { $0.rank == .question })
                    group("Failed", all.filter { $0.rank == .failure })
                    if !model.owed.isEmpty {
                        Part(text: "Left for you by agents")
                        ForEach(model.owed) { Todo(one: $0, from: true) }
                    }
                    if settled > 0 {
                        Button("\(settled) more in threads you wrote in since") { model.open = .agents }.buttonStyle(LinkStyle()).padding(.horizontal, 12).padding(.vertical, 4)
                    }
                    group("Worth a look", all.filter { [.problem, .room].contains($0.rank) })
                    group("Ready to merge", all.filter { $0.rank == .ready })
                    if !silent.isEmpty { Text("Not checked: \(silent.joined(separator: ", "))").font(Face.small).foregroundStyle(Ink.look).padding(12) }
                }
                .padding(.bottom, 10)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).glass()
            }
            .padding(.horizontal, 22).padding(.vertical, 12)
        }
    }

    @ViewBuilder private func group(_ name: String, _ some: [Matter]) -> some View {
        if !some.isEmpty {
            Part(text: name)
            ForEach(some) { row($0) }
        }
    }

    private func row(_ matter: Matter) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            if case .none = matter.go { face(matter) } else { Button { follow(matter.go) } label: { face(matter) }.buttonStyle(RowStyle()) }
            if let pull = matter.pull { MergeButton(pull: pull).padding(.trailing, 12) }
            if matter.dismiss { Button("Dismiss") { model.dismiss(matter.id) }.buttonStyle(LinkStyle()).padding(.trailing, 12) }
        }
    }

    private func follow(_ go: Matter.Go) {
        switch go {
        case .job(let id): model.open = .job(id)
        case .link(let url): NSWorkspace.shared.open(url)
        case .agent(let id): model.open = .agent(id)
        case .none: break
        }
    }

    private func face(_ matter: Matter) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Rectangle().fill(matter.color).frame(width: 3).padding(.vertical, 2)
            Key(sign: .matter(matter, model), size: 26).padding(.top, 3)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Text(matter.title).font(Face.strong).foregroundStyle(Ink.ink)
                    switch matter.go { case .none: EmptyView(); case .link: Leads(out: true); default: Leads() }
                }
                // Long enough for a whole question or error. The rest is one click away.
                Text(matter.note).foregroundStyle(matter.color == Ink.fail || matter.rank == .question ? matter.color : Ink.soft).lineLimit(5)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 12).padding(.vertical, 5)
        .accessibilityElement(children: .combine)
    }
}

/// One click approves a pull request, if it waits for that, and merges it.
struct MergeButton: View {
    @EnvironmentObject var model: PassModel
    let pull: Sous.Pull

    var body: some View {
        let busy = model.merging.contains(pull.url)
        if model.mergedHere.contains(pull.url) {
            Text("Merged").font(Face.strong).foregroundStyle(Ink.good)
        } else {
            Button { model.merge(pull) } label: {
                Text(busy ? "Merging…" : "Merge").padding(.horizontal, 12).padding(.vertical, 4)
                    .overlay { Rectangle().strokeBorder((busy ? Ink.work : Ink.calm).opacity(0.7), lineWidth: 1) }
            }
            .buttonStyle(LinkStyle(color: busy ? Ink.work : Ink.calm, font: Face.strong))
            .disabled(busy).fixedSize()
            .help(pull.waits == true ? "Approves it, waits for GitHub, then merges the commit shown here" : "Merges the commit shown here")
        }
    }
}

// MARK: Agents

/// What each agent was asked, where it is and what it just did, then what the last ones finished with.
struct AgentsPlate: View {
    @EnvironmentObject var model: PassModel

    var body: some View {
        let all = model.all, working = all?.working ?? [], recent = (all?.recent ?? []).prefix(working.count > 2 ? 5 : 8), old = model.stale("agents")
        // Past three, one card for each would push everything else off the screen. Only the ones with a question stay whole.
        let crowded = working.count > 3
        Plate(cut: 3, lit: model.light(on: .agents)) {
            VStack(alignment: .leading, spacing: 8) {
                Title(text: "Agents", note: working.isEmpty ? "" : model.light(.agents).say, sign: Place.agents.sign) {
                    if all != nil { Button("All agents") { model.open = .agents }.buttonStyle(LinkStyle()) }
                    Button("Open T3 Code") { Pass.agents() }.buttonStyle(LinkStyle())
                }
                VStack(alignment: .leading, spacing: 0) {
                    if let old { say("This Mac's T3 Code last answered \(old) ago", Ink.look) }
                    else if model.agents != nil, model.agents?.working == nil { say("This Mac's T3 Code did not answer", Ink.look) }
                    else if working.isEmpty { say(model.agents == nil ? "Checking" : "No agent is working", Ink.soft) }
                    ForEach(model.missing, id: \.name) { say($0.why, Ink.look, tight: true) }
                    ForEach(working) { thread in
                        Button { model.open = .agent(thread.id) } label: { if crowded && !thread.asks { short(thread) } else { busy(thread) } }.buttonStyle(RowStyle())
                        if thread.id != working.last?.id { Rectangle().fill(Ink.line).frame(height: 1).padding(.horizontal, 12) }
                    }
                    if !recent.isEmpty {
                        if !working.isEmpty { Rectangle().fill(Ink.line).frame(height: 1).padding(.top, 4) }
                        Part(text: "Finished lately")
                        ForEach(recent) { thread in Button { model.open = .agent(thread.id) } label: { over(thread) }.buttonStyle(RowStyle()) }
                    }
                }
                .padding(.bottom, 10)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).glass()
            }
            .padding(.horizontal, 22).padding(.vertical, 12)
        }
    }

    private func say(_ text: String, _ color: Color, tight: Bool = false) -> some View {
        Text(text).font(tight ? Face.small : Face.text).foregroundStyle(color).padding(.horizontal, 12).padding(.vertical, tight ? 4 : 12)
    }

    private func state(_ thread: Agents.Thread) -> some View {
        let quiet = Say.quiet(thread) ?? 0
        return Text(thread.asks ? "Waits for your answer" : Say.agent(thread)).font(Face.smallStrong)
            .foregroundStyle(thread.asks || quiet > 900 ? Ink.look : quiet > 180 || !thread.active ? Ink.soft : Ink.work).layoutPriority(1)
    }

    private func busy(_ thread: Agents.Thread) -> some View {
        let now = Date().timeIntervalSince1970
        return HStack(alignment: .top, spacing: 11) {
          Key(sign: .maker(thread.maker), size: 34, lit: thread.active && (Say.quiet(thread) ?? 0) <= 180).padding(.top, 1)
          VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text(thread.title).font(Face.strong).foregroundStyle(Ink.ink)
                Spacer(minLength: 6)
                state(thread)
                Leads()
            }
            .lineLimit(1)
            who(thread).padding(.bottom, 2)
            if let parent = thread.parent { fact("For", parent, 1) }
            if let on = thread.on, !on.isEmpty, thread.state == "waiting" { fact("Waits on", on, 2, Ink.ink) }
            if let told = thread.asked_for, !told.isEmpty { fact("You asked", told, 2) }
            if let step = thread.step, !step.isEmpty { fact("Plan", step, 2, Ink.ink) }
            if let said = thread.said, !said.isEmpty { fact("Said", said, 3, Ink.ink) }
            if let act = thread.act, !act.isEmpty { fact("Did", act + (thread.act_at.map { ", \(Say.rough(max(1, now - $0))) ago" } ?? ""), 1) }
          }
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
        .accessibilityElement(children: .combine)
    }

    /// The same in three lines: who and how, where, and the newest thing it said or did.
    private func short(_ thread: Agents.Thread) -> some View {
        HStack(alignment: .top, spacing: 11) {
          Key(sign: .maker(thread.maker), size: 28, lit: thread.active && (Say.quiet(thread) ?? 0) <= 180).frame(width: 34).padding(.top, 2)
          VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                Text(thread.title).font(Face.strong).foregroundStyle(Ink.ink)
                Spacer(minLength: 6)
                state(thread)
                Leads()
            }
            .lineLimit(1)
            who(thread)
            let waits = thread.state == "waiting" ? thread.on.flatMap { $0.isEmpty ? nil : "Waits on: \($0)" } : nil
            if let words = [waits, thread.act, thread.said, thread.asked_for].compactMap({ $0 }).first(where: { !$0.isEmpty }) {
                Text(words).font(Face.small).foregroundStyle(Ink.soft).lineLimit(1).truncationMode(.tail)
            }
          }
        }
        .padding(.horizontal, 12).padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }

    /// Its machine, its model, the group it has in the sidebar, and how full its context is.
    /// Narrow, the word "context" goes first, then the end of the group's name. The model stays whole.
    private func who(_ thread: Agents.Thread) -> some View {
        ViewThatFits(in: .horizontal) {
            who(thread, word: true)
            who(thread, word: false)
        }
    }

    private func who(_ thread: Agents.Thread, word: Bool) -> some View {
        HStack(spacing: 10) {
            Host(machine: thread.machine)
            Text(thread.model).font(Face.smallStrong).foregroundStyle(Ink.ink).layoutPriority(1)
            Belongs(group: thread.group)
            Spacer(minLength: 0)
            if let context = thread.context { Fill(context: context, word: word) }
        }
        .lineLimit(1)
    }

    private func fact(_ name: String, _ text: String, _ lines: Int, _ color: Color = Ink.soft) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(name).font(Face.small).foregroundStyle(Ink.soft).frame(width: 58, alignment: .leading)
            Text(text).foregroundStyle(color).lineLimit(lines).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    private func over(_ thread: Agents.Thread) -> some View {
        let new = model.all?.unread.contains { $0.id == thread.id } == true
        return HStack(alignment: .top, spacing: 11) {
          Key(sign: .maker(thread.maker), size: 28).frame(width: 34).padding(.top, 2)
          VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 8) {
                Text(thread.title).font(Face.strong).foregroundStyle(Ink.ink)
                if let group = thread.group { Glyph(sign: .group(group), size: 13) }
                if new { Text("Not opened yet").font(Face.smallStrong).foregroundStyle(Ink.calm) }
                Spacer(minLength: 6)
                Host(machine: thread.machine)
                Text("\(Say.finish(thread) == "Finished" ? "" : Say.finish(thread) + " ")\(Say.moment(thread.at))").font(Face.small).foregroundStyle(thread.failed ? Ink.fail : Ink.soft).layoutPriority(1)
                Leads()
            }
            .lineLimit(1)
            Text(thread.why?.isEmpty == false ? thread.why! : thread.said ?? "").foregroundStyle(Ink.soft).lineLimit(2).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
          }
        }
        .padding(.horizontal, 12).padding(.vertical, 5)
        .accessibilityElement(children: .combine)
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
