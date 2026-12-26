import AppKit
import SwiftUI

// The agents: what works now, on the first page, and on their own page what ran when and every thread, with the one picked beside the list.

/// The one thing to know about a thread now: its question, what it waits on, where it is in its plan, or the newest it said or did.
private func words(_ thread: Agents.Thread) -> String {
    if thread.asks, let question = thread.question, !question.isEmpty { return question }
    if thread.state == "waiting", let on = thread.on, !on.isEmpty { return "Waits on: \(on)" }
    if thread.state == nil, let why = thread.why, !why.isEmpty { return why }
    let said = [thread.step, thread.said, thread.act, thread.asked_for].compactMap { $0 }.first { !$0.isEmpty }
    return said ?? [thread.model, thread.project == "No project" ? "" : thread.project, thread.helper ? "a helper" : ""].filter { !$0.isEmpty }.joined(separator: ", ")
}

/// A thread in two lines. One that works says how long, one that finished says when.
struct ThreadRow: View {
    @EnvironmentObject var model: PassModel
    let thread: Agents.Thread
    var picked = false

    var body: some View {
        let new = model.all?.unread.contains { $0.id == thread.id } == true
        Button { model.show(.agent(thread.id)) } label: {
            HStack(alignment: .top, spacing: 8) {
                Key(sign: .maker(thread.maker), size: 22, lit: thread.active && (Say.quiet(thread) ?? 0) <= 180).padding(.top, 3)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        if new { Circle().fill(Ink.calm).frame(width: 6, height: 6).accessibilityLabel("Not opened yet") }
                        Text(thread.title).font(Face.strong).foregroundStyle(Ink.ink)
                        if let group = thread.group { Glyph(sign: .group(group), size: 11) }
                        Spacer(minLength: 6)
                        state
                    }
                    .lineLimit(1)
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(words(thread)).font(Face.small).foregroundStyle(thread.asks ? Ink.look : thread.failed ? Ink.fail : Ink.soft)
                            .lineLimit(thread.asks ? 3 : 1).truncationMode(.tail).multilineTextAlignment(.leading)
                        Spacer(minLength: 4)
                        Host(machine: thread.machine)

                    }
                }
            }
            .padding(.horizontal, 10).padding(.vertical, model.page == .needs ? 13 : 8)
            .background(picked ? Ink.calm.opacity(0.20) : .clear)
            .overlay(alignment: .leading) { if picked { Rectangle().fill(Ink.calm).frame(width: 3) } }
        }
        .buttonStyle(RowStyle())
        .help(more)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(picked ? .isSelected : [])
    }

    private var state: some View {
        let quiet = Say.quiet(thread) ?? 0
        let text = thread.asks ? "Waits for your answer" : thread.state != nil ? Say.agent(thread) : "\(Say.finish(thread) == "Finished" ? "" : Say.finish(thread) + " ")\(Say.moment(thread.at))"
        let color = thread.asks || quiet > 900 ? Ink.look : thread.state == nil ? thread.failed ? Ink.fail : Ink.soft : quiet > 180 || !thread.active ? Ink.soft : Ink.work
        return Text(text).font(Face.smallStrong).foregroundStyle(color).layoutPriority(1)
    }

    /// Everything else, for the pointer.
    private var more: String {
        let act = thread.act.flatMap { $0.isEmpty ? nil : $0 + (thread.act_at.map { ", \(Say.rough(max(1, Date().timeIntervalSince1970 - $0))) ago" } ?? "") }
        return [(thread.title, ""), (thread.parent, "For: "), (thread.group?.name, "Group: "), (thread.asked_for, "You asked: "), (thread.step, "Plan: "), (thread.said, "Said: "), (act, "Did: ")]
            .compactMap { text, name in text.flatMap { $0.isEmpty ? nil : name + $0 } }.joined(separator: "\n")
    }
}

private struct Rule: View { var body: some View { Rectangle().fill(Ink.line).frame(height: 1).padding(.horizontal, 10) } }

private struct Heading: View {
    let text: String
    var body: some View { Text(text).font(Face.smallStrong).foregroundStyle(Ink.soft).padding(.horizontal, 10).padding(.top, 8).padding(.bottom, 2) }
}

/// On the first page: each agent at work, then what the last ones finished with.
struct WorkingPlate: View {
    @EnvironmentObject var model: PassModel

    var body: some View {
        let all = model.all, working = all?.working ?? [], old = model.stale("agents")
        Plate(cut: 3, lit: Lit(hue: Brand.cobalt)) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Agents").font(Face.name).foregroundStyle(Ink.ink)
                    Spacer()
                    Button("All threads →") { model.show(.agents) }.buttonStyle(LinkStyle())
                }
                .padding(.bottom, 4)
                VStack(alignment: .leading, spacing: 0) {
                    if let old { say("This Mac's T3 Code last answered \(old) ago", Ink.look) }
                    else if model.agents != nil, model.agents?.working == nil { say("This Mac's T3 Code did not answer", Ink.look) }
                    else if working.isEmpty { say(model.agents == nil ? "Checking" : "No agent is working", Ink.soft) }
                    ForEach(model.missing, id: \.name) { say($0.why, Ink.look) }
                    ForEach(working) { thread in
                        ThreadRow(thread: thread)
                        if thread.id != working.last?.id { Rule() }
                    }
                }
                .padding(.bottom, 5)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).glass()
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
        }
    }

    private func say(_ text: String, _ color: Color) -> some View {
        Text(text).font(Face.small).foregroundStyle(color).padding(.horizontal, 10).padding(.vertical, 4)
    }
}

/// The Agents page: what ran when across the top, then every thread and the one picked, each scrolling on its own.
struct AgentsPage: View {
    @EnvironmentObject var model: PassModel
    let room: CGSize
    /// How tall the history is, so the threads get what is left of the window.
    @State private var above: CGFloat = 44
    @State private var showHistory = false
    /// How many of the older threads to list.
    @State private var most = 40

    var body: some View {
        let wide = room.width >= 900, left = min(480, max(340, room.width * 0.34))
        ScrollView {
            VStack(spacing: 4) {
                VStack(spacing: 4) {
                    HStack(spacing: 12) {
                        Text("Agent threads").font(Face.name).foregroundStyle(Ink.ink)
                        Text(model.light(.agents).say).foregroundStyle(model.light(.agents).color)
                        Spacer(minLength: 0)
                        if room.width >= 730, !showHistory, model.record != nil {
                            ThreadActivity(lanes: model.lanes)
                        }
                        HistoryToggle(title: "Activity history", expanded: $showHistory)
                    }
                    .padding(.horizontal, 16).padding(.vertical, 4)
                    if showHistory { WorkPlate(width: room.width - 16).fixedSize(horizontal: false, vertical: true) }
                }
                .background { GeometryReader { box in Color.clear.onAppear { above = box.size.height }.onChange(of: box.size.height) { above = $1 } } }
                if wide {
                    HStack(alignment: .top, spacing: 4) {
                        list.frame(width: left)
                        detail
                    }
                    .frame(height: max(440, room.height - above - 10))
                } else {
                    list.frame(height: min(320, max(180, room.height * 0.42)))
                    detail.frame(height: 560)
                }
            }
            .padding(.horizontal, 8).padding(.bottom, 6)
        }
        // Whichever shows at first stays, however the threads change places later.
        .onChange(of: shown?.id, initial: true) { if model.picked == nil { model.picked = $1 } }
    }

    /// The thread shown beside the list: the one picked, or the first that works, or the newest that finished.
    private var shown: Agents.Thread? {
        let all = model.all
        let words = model.find.split(separator: " ")
        if let id = model.picked, let thread = all?.every.first(where: { $0.id == id }) ?? model.index.first(where: { $0.id == id }),
           here(thread.machine), matches(thread, words) { return thread }
        if !words.isEmpty { return model.index.first { here($0.machine) && matches($0, words) } }
        return all?.every.first { here($0.machine) } ?? model.index.first { here($0.machine) }
    }

    // MARK: The list

    private var list: some View {
        Plate(right: false, cut: 1, lit: Lit(hue: Brand.cobalt)) {
            VStack(alignment: .leading, spacing: 6) {
                search
                ScrollView { rows.padding(.bottom, 6) }.glass()
                if !model.missing.isEmpty { Note(text: model.missing.map(\.why).joined(separator: " · ")) }
            }
            .padding(.leading, 16).padding(.trailing, 8).padding(.vertical, 8)
        }
    }

    private var search: some View {
        VStack(spacing: 4) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(Ink.soft)
                TextField("Search threads, projects, models or groups", text: $model.find).textFieldStyle(.plain).foregroundStyle(Ink.ink)
                if !model.find.isEmpty { Button("Clear") { model.find = "" }.buttonStyle(LinkStyle()) }
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .glass()
            HStack(spacing: 0) {
                chip("All", model.host == nil) { model.host = nil }
                chip("Counter", model.host == "") { model.host = "" }
                ForEach(PassModel.machines, id: \.self) { name in chip(Say.machine(name), model.host == name) { model.host = name } }
            }
            .glass()
        }
    }

    private func chip(_ name: String, _ on: Bool, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Text(name).font(Face.smallStrong).foregroundStyle(on ? Ink.ink : Ink.soft).frame(maxWidth: .infinity).padding(.vertical, 5)
                .background(on ? Ink.calm.opacity(0.28) : .clear)
        }
        .buttonStyle(RowStyle())
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func here(_ machine: String?) -> Bool { model.host == nil || model.host == machine ?? "" }

    /// Every word must be somewhere in what is known about it.
    private func matches(_ thread: Agents.Thread, _ words: [Substring]) -> Bool {
        let about = [thread.title, thread.project, thread.model, thread.group?.name ?? "", Say.host(thread.machine), thread.state ?? Say.finish(thread), thread.archived == true ? "archived" : ""].joined(separator: " ")
        return words.allSatisfy { about.localizedCaseInsensitiveContains($0) }
    }

    @ViewBuilder private var rows: some View {
        let words = model.find.split(separator: " "), picked = shown?.id
        LazyVStack(alignment: .leading, spacing: 0) {
            if !words.isEmpty {
                let found = model.index.filter { here($0.machine) && matches($0, words) }
                Heading(text: found.isEmpty ? "No thread matches" : found.count == 1 ? "1 thread" : "\(found.count) threads")
                some(found, picked)
            } else {
                let all = model.all, working = (all?.working ?? []).filter { here($0.machine) }, unread = (all?.unread ?? []).filter { here($0.machine) }
                let recent = (all?.recent ?? []).filter { one in here(one.machine) && !unread.contains { $0.id == one.id } }
                let owed = model.owed.filter { here($0.machine) }, answered = model.left.filter { $0.answered && here($0.machine) }
                Heading(text: working.isEmpty ? all?.working == nil ? "T3 Code did not answer" : "No agent is working" : "Working")
                ForEach(working) { ThreadRow(thread: $0, picked: $0.id == picked) }
                if !owed.isEmpty { Heading(text: "Left for you") }
                ForEach(owed) { Todo(one: $0, from: true) }
                if !answered.isEmpty { Heading(text: "Left for you, but you wrote there since") }
                ForEach(answered) { Todo(one: $0, from: true) }
                if !unread.isEmpty { Heading(text: "Finished, not opened yet") }
                ForEach(unread) { ThreadRow(thread: $0, picked: $0.id == picked) }
                if !recent.isEmpty { Heading(text: "Finished lately") }
                ForEach(recent) { ThreadRow(thread: $0, picked: $0.id == picked) }
                let listed = Set((working + unread + recent).map(\.id)), rest = model.index.filter { here($0.machine) && !listed.contains($0.id) }
                if !rest.isEmpty {
                    Heading(text: "Every other thread, \(rest.count)")
                    some(rest, picked)
                }
            }
        }
    }

    @ViewBuilder private func some(_ threads: [Agents.Thread], _ picked: String?) -> some View {
        ForEach(threads.prefix(most)) { ThreadRow(thread: $0, picked: $0.id == picked) }
        if threads.count > most { Button("Show more, \(threads.count - most) left") { most += 100 }.buttonStyle(LinkStyle()).padding(12) }
    }

    // MARK: The one picked

    private var detail: some View {
        let one = shown
        return Plate(left: false, cut: 4, lit: Lit(hue: Brand.cobalt)) {
            VStack(alignment: .leading, spacing: 6) {
                let header = room.width < 660 ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 10))
                header {
                    HStack {
                        if let one { Key(sign: .maker(one.maker), size: 22) }
                        Text(one?.title ?? "No matching thread").font(Face.name).foregroundStyle(Ink.ink).lineLimit(2)
                        Spacer(minLength: 8)
                    }
                    HStack(spacing: 10) {
                        if let one {
                            Text(Self.state(one)).font(Face.strong).foregroundStyle(Self.color(one)).lineLimit(2)
                            CopyButton(title: "Copy title", text: one.title).help("Search for this title in T3 Code.")
                        }
                        Button("Open T3 Code") { Pass.agents() }.buttonStyle(LinkStyle())
                    }
                }
                ScrollView {
                    if let one { ThreadDetail(thread: one) } else { Note(text: "Try a different search or machine.").padding(14).frame(maxWidth: .infinity, alignment: .leading) }
                }
                .id(one?.id)            // Another thread starts at its top.
                .glass()
            }
            .padding(.leading, 8).padding(.trailing, 16).padding(.vertical, 8)
        }
    }

    static func state(_ thread: Agents.Thread) -> String {
        if thread.asks { return "Waits for your answer" }
        switch thread.state {
        case "running": return Say.agent(thread)
        case "waiting": return "Waiting"
        case "starting": return "Starting"
        case "queued": return "Queued"
        default: return "\(Say.finish(thread)) \(Say.when(thread.at))" + (thread.archived == true ? ", archived" : "")
        }
    }

    static func color(_ thread: Agents.Thread) -> Color { thread.asks ? Ink.look : thread.failed ? Ink.fail : thread.state != nil ? Ink.work : thread.end?.isEmpty == false ? Ink.soft : Ink.good }
}

/// Everything about one thread: what it was asked, what it does, and all of what it said last.
struct ThreadDetail: View {
    @EnvironmentObject var model: PassModel
    let thread: Agents.Thread

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Host(machine: thread.machine)
                Belongs(group: thread.group)
                Text([thread.model, thread.place == thread.group?.name ? "" : thread.place, thread.parent.map { "helps \($0)" } ?? "", thread.state == nil ? "" : "asked \(Say.when(thread.at))"].filter { !$0.isEmpty }.joined(separator: ", ")).font(Face.small).foregroundStyle(Ink.soft)
                if let context = thread.context { Fill(context: context) }
            }
            if let question = thread.question, !question.isEmpty { part("It asks you", question, Ink.look) }
            let left = (model.all?.owed ?? []).filter { $0.thread == thread.id }
            if !left.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text(left.contains(where: \.answered) ? "Left for you, but you wrote there since" : "Left for you").font(Face.smallStrong).foregroundStyle(Ink.soft)
                    ForEach(left) { Todo(one: $0) }.padding(.horizontal, -12)
                }
            }
            if let why = thread.why, !why.isEmpty { part("Why it stopped", why, Ink.fail) }
            if thread.state == "waiting", let on = thread.on, !on.isEmpty { part("Waits on", on) }
            if let told = thread.asked_for, !told.isEmpty { part("You asked", told, Ink.soft) }
            if let step = thread.step, !step.isEmpty { part("Where it is in its plan", step) }
            if thread.state != nil, let act = thread.act, !act.isEmpty { part("Newest action" + (thread.act_at.map { ", \(Say.rough(Date().timeIntervalSince1970 - $0)) ago" } ?? ""), act) }
            if let said = thread.whole, !said.isEmpty { part(thread.state == nil ? "How it ended" : "What it said last", said, markdown: true) }
            if thread.whole == nil { Note(text: "It is not among the threads of the last two days, so only its name and state are kept here.") }
            let jobs = model.jobs?.filter { $0.thread == thread.id } ?? []
            if !jobs.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text(jobs.count == 1 ? "The job it sent to the Grill" : "The \(jobs.count) jobs it sent to the Grill").font(Face.smallStrong).foregroundStyle(Ink.soft)
                    ForEach(jobs) { job in Button { model.show(.job(job.id)) } label: { JobRow(job: job, wide: true).padding(4) }.buttonStyle(RowStyle()) }
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: 820, alignment: .leading)           // A longer line is hard to read.
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
    }

    private func part(_ name: String, _ text: String, _ color: Color = Ink.ink, markdown: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(name).font(Face.smallStrong).foregroundStyle(Ink.soft)
            Text(markdown ? Say.styled(text) : AttributedString(text)).foregroundStyle(color).lineSpacing(3).textSelection(.enabled)
        }
    }
}

extension Say {
    /// Markdown with its line breaks, as agents and pull requests write it. Links to files on this Mac open nothing here, so they are only words.
    static func styled(_ text: String) -> AttributedString {
        let clean = text.replacingOccurrences(of: "\r", with: "")
            .replacingOccurrences(of: #"(?m)^\s*#+\s+(.+)$"#, with: "**$1**", options: .regularExpression)
            .replacingOccurrences(of: #"(?m)^(\s*)[-*] "#, with: "$1• ", options: .regularExpression)
        var out = (try? AttributedString(markdown: clean, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(text)
        for run in out.runs {
            if let link = run.link, link.scheme != "https" { out[run.range].link = nil } else if run.link != nil { out[run.range].foregroundColor = Ink.calm }
        }
        return out
    }
}


/// Each thread counts once in every five-minute interval it worked in.
private struct ThreadActivity: View {
    let lanes: [Lane]

    var body: some View {
        let end = Date().timeIntervalSince1970
        let counts = (0..<12).map { index in
            let start = end - Double(12 - index) * 300
            return lanes.filter { lane in
                lane.spans.contains { $0.from < start + 300 && $0.to > start }
            }.count
        }
        let peak = CGFloat(max(1, counts.max() ?? 0))
        HStack(alignment: .bottom, spacing: 3) {
            Text("Last hour").font(Face.small).foregroundStyle(Ink.soft).padding(.trailing, 5)
            ForEach(counts.indices, id: \.self) { i in
                Rectangle().fill(counts[i] == 0 ? Ink.soft.opacity(0.3) : Brand.cobalt)
                    .frame(width: 9, height: max(1, 21 * CGFloat(counts[i]) / peak))
                    .help("\((12 - i) * 5)–\((11 - i) * 5) min ago · \(counts[i]) active threads")
            }
        }
        .frame(height: 22, alignment: .bottom)
    }
}
