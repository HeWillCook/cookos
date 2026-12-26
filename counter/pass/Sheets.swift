import AppKit
import SwiftUI

/// The frame of everything that opens in front of the rack. It never gets wider than the window it is on.
struct Sheet<Content: View, Side: View>: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let size: CGSize
    var sign: Sign?
    @ViewBuilder let side: Side
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 16) {
                if let sign { Key(sign: sign, size: 26).alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 6 }.padding(.trailing, -6) }
                Text(title).font(Face.name).foregroundStyle(Ink.ink).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                side
                Button("Close") { dismiss() }.buttonStyle(LinkStyle(font: Face.strong)).keyboardShortcut(.cancelAction)
            }
            content
        }
        .font(Face.text)
        .padding(20)
        .frame(width: size.width, height: size.height)
        .background(Ink.card)
    }
}

/// What every agent is doing, asks or finished, and every thread there ever was. T3 Code cannot be told to open one thread, so the title can be copied for its search.
struct AllAgents: View {
    @EnvironmentObject var model: PassModel
    let room: CGSize
    var only: String?
    /// How many of the older threads to list.
    @State private var most = 40

    var body: some View {
        // The list of all threads only has the basics, so one that is listed with more goes first.
        let one = only.flatMap { id in model.all?.every.first { $0.id == id } ?? model.index.first { $0.id == id } }
        Sheet(title: one?.title ?? (only == nil ? "Agents" : "That agent is not listed any more"), size: CGSize(width: min(one == nil ? 780 : 700, room.width), height: min(only == nil ? 720 : 560, room.height)), sign: one.map { .maker($0.maker) } ?? Place.agents.sign) {
            if let one { Text(Self.state(one)).font(Face.strong).foregroundStyle(Self.color(one)).fixedSize() }
        } content: {
            if only == nil { search }
            ScrollView {
                if let one { whole(one).frame(maxWidth: .infinity, alignment: .leading) } else { list }
            }
            .glass()
            HStack(spacing: 18) {
                if only != nil { Button("All agents") { model.open = .agents }.buttonStyle(KeyStyle()) }
                Button("Open T3 Code") { Pass.agents() }.buttonStyle(KeyStyle())
                if let one {
                    CopyButton(title: "Copy title", text: one.title)
                    Note(text: "Search for the title in T3 Code\(one.machine.map { ", on \(Say.machine($0))" } ?? "").")
                } else {
                    Note(text: (model.missing.map { "\($0.why). " }.joined()) + "The Grill's threads are not here: its cook account cannot read your files.")
                }
            }
        }
    }

    private var search: some View {
        HStack(spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(Ink.soft)
                TextField("Search every thread by title, project, model or group", text: $model.find).textFieldStyle(.plain).foregroundStyle(Ink.ink)
                if !model.find.isEmpty { Button("Clear") { model.find = "" }.buttonStyle(LinkStyle()) }
            }
            .padding(.horizontal, 10).padding(.vertical, 7)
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
            Text(name).font(Face.smallStrong).foregroundStyle(on ? Ink.ink : Ink.soft).padding(.horizontal, 10).padding(.vertical, 7)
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

    @ViewBuilder private var list: some View {
        let words = model.find.split(separator: " ")
        LazyVStack(alignment: .leading, spacing: 0) {
            if !words.isEmpty {
                let found = model.index.filter { here($0.machine) && matches($0, words) }
                head(found.isEmpty ? "No thread matches" : found.count == 1 ? "1 thread" : "\(found.count) threads")
                some(found)
            } else {
                let all = model.all, working = (all?.working ?? []).filter { here($0.machine) }, unread = (all?.unread ?? []).filter { here($0.machine) }
                let recent = (all?.recent ?? []).filter { one in here(one.machine) && !unread.contains { $0.id == one.id } }
                let owed = model.owed.filter { here($0.machine) }, answered = model.left.filter { $0.answered && here($0.machine) }
                if working.isEmpty { Note(text: all?.working == nil ? "T3 Code did not answer." : "No agent is working.").padding(12) }
                ForEach(working) { row($0) }
                if !owed.isEmpty { head("Left for you") }
                ForEach(owed) { Todo(one: $0, from: true) }
                if !answered.isEmpty { head("Left for you, but you wrote there since") }
                ForEach(answered) { Todo(one: $0, from: true) }
                if !unread.isEmpty { head("Finished, not opened yet") }
                ForEach(unread) { row($0) }
                if !recent.isEmpty { head("Finished lately") }
                ForEach(recent) { row($0) }
                let shown = Set((working + unread + recent).map(\.id)), rest = model.index.filter { here($0.machine) && !shown.contains($0.id) }
                if !rest.isEmpty {
                    head("Every other thread, \(rest.count)")
                    some(rest)
                }
            }
        }
    }

    @ViewBuilder private func some(_ threads: [Agents.Thread]) -> some View {
        ForEach(threads.prefix(most)) { row($0) }
        if threads.count > most { Button("Show more, \(threads.count - most) left") { most += 100 }.buttonStyle(LinkStyle()).padding(12) }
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

    private func head(_ text: String) -> some View { Text(text).font(Face.card).foregroundStyle(Ink.ink).padding(.horizontal, 12).padding(.top, 14).padding(.bottom, 2) }

    /// One of many: enough to know whether to open it.
    private func row(_ thread: Agents.Thread) -> some View {
        Button { model.open = .agent(thread.id) } label: {
            HStack(alignment: .top, spacing: 11) {
              Key(sign: .maker(thread.maker), size: 28).padding(.top, 1)
              VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(thread.title).font(Face.strong).foregroundStyle(Ink.ink)
                    if let group = thread.group { Glyph(sign: .group(group), size: 13) }
                    Spacer(minLength: 8)
                    Host(machine: thread.machine)
                    Text(Self.state(thread)).font(Face.small).foregroundStyle(thread.asks ? Ink.look : thread.failed ? Ink.fail : Ink.soft).layoutPriority(1)
                }
                .lineLimit(1)
                let on = thread.state == "waiting" ? thread.on.flatMap { $0.isEmpty ? nil : "Waits on: \($0)" } : nil
                if let words = [thread.question, thread.why, on, thread.said].compactMap({ $0 }).first(where: { !$0.isEmpty }) {
                    Text(words).foregroundStyle(thread.asks ? Ink.look : thread.failed ? Ink.fail : Ink.soft).lineLimit(2).multilineTextAlignment(.leading)
                } else {
                    Text([thread.model, thread.project == "No project" ? "" : thread.project, thread.helper ? "a helper" : ""].filter { !$0.isEmpty }.joined(separator: ", ")).font(Face.small).foregroundStyle(Ink.soft).lineLimit(1)
                }
                if let act = [thread.step, thread.act].compactMap({ $0 }).first(where: { !$0.isEmpty }) { Text(act).font(Face.small).foregroundStyle(Ink.soft).lineLimit(1).truncationMode(.middle) }
              }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12).padding(.vertical, 8)
        }
        .buttonStyle(RowStyle())
    }

    /// Everything about one: what it was asked, what it does, and all of what it said last.
    private func whole(_ thread: Agents.Thread) -> some View {
        VStack(alignment: .leading, spacing: 14) {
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
                    ForEach(jobs) { job in Button { model.open = .job(job.id) } label: { JobRow(job: job, wide: true).padding(4) }.buttonStyle(RowStyle()) }
                }
            }
            HStack(spacing: 12) {
              Host(machine: thread.machine)
              Belongs(group: thread.group)
              Text([thread.model, thread.place == thread.group?.name ? "" : thread.place, thread.parent.map { "helps \($0)" } ?? "", thread.state == nil ? "" : "asked \(Say.when(thread.at))"].filter { !$0.isEmpty }.joined(separator: ", ")).font(Face.small).foregroundStyle(Ink.soft)
              if let context = thread.context, thread.state != nil { Fill(context: context) }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
    }

    private func part(_ name: String, _ text: String, _ color: Color = Ink.ink, markdown: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(name).font(Face.smallStrong).foregroundStyle(Ink.soft)
            Text(markdown ? Self.styled(text) : AttributedString(text)).foregroundStyle(color).lineSpacing(3).textSelection(.enabled)
        }
    }

    /// An agent's Markdown with its line breaks. Links to files on this Mac open nothing here, so they are only words.
    private static func styled(_ text: String) -> AttributedString {
        let clean = text.replacingOccurrences(of: #"(?m)^\s*#+\s+(.+)$"#, with: "**$1**", options: .regularExpression)
            .replacingOccurrences(of: #"(?m)^(\s*)[-*] "#, with: "$1• ", options: .regularExpression)
        var out = (try? AttributedString(markdown: clean, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(text)
        for run in out.runs {
            if let link = run.link, link.scheme != "https" { out[run.range].link = nil } else if run.link != nil { out[run.range].foregroundColor = Ink.calm }
        }
        return out
    }
}

/// One thing an agent left for the user, with its own box to tick. Ticked by mistake, it can be opened again while its thread is.
struct Todo: View {
    @EnvironmentObject var model: PassModel
    let one: Agents.Left
    /// It is among those of other agents, so it says whose it is.
    var from = false

    var body: some View {
        let done = model.seen.contains(one.id)
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Button { done ? model.reopen(one.id) : model.dismiss(one.id) } label: {
                Image(systemName: done ? "checkmark.square" : "square").font(.system(size: 14, weight: .medium)).foregroundStyle(done ? Ink.good : one.answered ? Ink.soft : Ink.look)
            }
            .buttonStyle(RowStyle()).help(done ? "Put it back" : "Mark as done, or as nothing you have to do").accessibilityLabel(done ? "Done" : "Mark as done")
            let words = VStack(alignment: .leading, spacing: 1) {
                Text(one.text).foregroundStyle(done || one.answered ? Ink.soft : Ink.ink).strikethrough(done).multilineTextAlignment(.leading)
                if from {
                    HStack(spacing: 5) {
                        Glyph(sign: .maker(one.maker), size: 13)
                        if let group = one.group { Glyph(sign: .group(group), size: 12) }
                        Text("\(one.title), \(Say.moment(one.at))").font(Face.small).foregroundStyle(Ink.soft)
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
            if from { Button { model.open = .agent(one.thread) } label: { words }.buttonStyle(RowStyle()) } else { words.textSelection(.enabled) }
        }
        .padding(.horizontal, 12).padding(.vertical, 5)
    }
}

/// One job: what it made or why it failed, its files, and everything it has printed lately.
struct JobSheet: View {
    @EnvironmentObject var model: PassModel
    let id: String
    let room: CGSize
    @State private var lines: [String]
    @State private var files: Files?
    @State private var log: Bool?
    @State private var asking = false

    init(id: String, room: CGSize) {
        self.id = id
        self.room = room
        _lines = State(initialValue: Log.tail(Pass.jobs.appendingPathComponent("\(id).log"), 250))
    }

    var body: some View {
        if let job = model.jobs?.first(where: { $0.id == id }) {
            let picture = job.preview?.isEmpty == false, listed = files?.files.isEmpty == false, empty = lines.isEmpty && !listed && !picture
            Sheet(title: job.name, size: CGSize(width: min(empty ? 700 : 860, room.width), height: min(empty ? 260 : 580, room.height)), sign: .kind(job)) {
                Text(job.over ? (job.bad ? job.unsure ? "End not confirmed" : "Failed after \(Say.took(job))" : Say.ending(job)) : model.stalled(job) ?? model.ready(job) ?? Say.stage(job))
                    .font(Face.strong).foregroundStyle(job.bad ? Ink.fail : job.stage == "done" ? Ink.good : job.active ? Ink.work : Ink.soft).fixedSize()
            } content: {
                facts(job)
                if empty {
                    Note(text: !logged(job) ? "No log of it is on this Mac." : job.over ? "It printed nothing before that, and brought no files back." : job.waiting ? "It has not started, so it has printed nothing." : "It has not printed anything yet.")
                    Spacer(minLength: 0)
                } else {
                    HStack(spacing: 10) {
                        if picture {
                            Shot(path: job.preview, mark: job.image).overlay(alignment: .bottomLeading) { Caption(job: job) }.frame(width: min(300, room.width * 0.36)).glass()
                        }
                        // What it made says more than what it printed, unless it failed.
                        let logs = !listed || (log ?? (job.stage != "done"))
                        VStack(alignment: .leading, spacing: 6) {
                            if listed, let files {
                                HStack(spacing: 16) {
                                    Button("Files, \(job.count ?? files.files.count)") { log = false }.buttonStyle(LinkStyle(color: logs ? Ink.calm : Ink.ink))
                                    Button("What it printed") { log = true }.buttonStyle(LinkStyle(color: logs ? Ink.ink : Ink.calm))
                                }
                            }
                            if logs { printed(job) } else if let files { list(files, job) }
                        }
                    }
                }
                HStack(spacing: 18) {
                    if let result = job.result { Button(job.changed == nil ? "Show results in Finder" : "Show what is there now") { Pass.reveal(result) }.buttonStyle(KeyStyle()) }
                    if job.bad, model.failures.contains(where: { $0.id == job.id }) { Button("Dismiss") { model.dismiss(job.id) }.buttonStyle(KeyStyle()) }
                    Button("Open project folder") { NSWorkspace.shared.open(URL(fileURLWithPath: job.folder)) }
                    CopyButton(title: job.bad ? "Copy command to retry" : "Copy command", text: "cd \(Say.quoted(job.folder)) && cook grill run \(job.name.contains(" ") ? "--name \(Say.quoted(job.name)) " : "")\(job.line)")
                    Spacer()
                    if !job.over { Button(job.waiting ? "Stop waiting" : "Stop job") { asking = true }.buttonStyle(LinkStyle(color: Ink.fail)) }
                }
                .buttonStyle(LinkStyle())
            }
            .task(id: job.last) { lines = Log.tail(job.log, 250) }
            .task(id: "\(job.stage) \(job.changed ?? 0) \(job.gone ?? 0)") {
                guard job.over, (job.count ?? 0) > 0 else { return }
                let said = await Pass.run("cook-pass", ["files", job.id])
                files = try? JSONDecoder().decode(Files.self, from: said.out)
            }
            .confirmationDialog("Stop \(job.name)?", isPresented: $asking) {
                Button(job.waiting ? "Stop waiting" : "Stop job", role: .destructive) { model.stop(job) }
            } message: {
                Text(job.waiting ? "It leaves the line. If it starts before this reaches it, it goes on." : "The Grill ends it right away. Files it already made stay on the Grill and do not come back here.")
            }
        } else {
            // A job that stopped waiting leaves no record.
            Sheet(title: "This job is gone", size: CGSize(width: min(420, room.width), height: 150)) { EmptyView() } content: { Note(text: "It stopped waiting, or newer jobs took its place.") }
        }
    }

    private func logged(_ job: Job) -> Bool { FileManager.default.fileExists(atPath: job.log.path) }

    private func printed(_ job: Job) -> some View {
        ScrollView {
            Text(!lines.isEmpty ? lines.joined(separator: "\n") :  !logged(job) ? "No log of it is on this Mac." : job.over ? "It printed nothing." : "It has not printed anything yet.")
                .font(Face.code).foregroundStyle(lines.isEmpty ? Ink.soft : Ink.ink).textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .padding(12)
        }
        .defaultScrollAnchor(lines.count < 20 ? .top : .bottom)
        .glass()
    }

    /// Every file, and whether it is still the one this job made.
    private func list(_ files: Files, _ job: Job) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(files.files) { file in
                    let at = file.at.map { " \(Say.when($0))" } ?? ""
                    Button { Pass.reveal((job.folder as NSString).appendingPathComponent(file.name.components(separatedBy: " to ")[0])) } label: {
                        Fact(name: file.count > 1 ? "\(file.name), \(file.count) files" : file.name,
                             value: file.state == "same" ? "As it was" : file.state == "gone" ? "Moved or deleted" : file.count > 1 ? "\(file.touched) changed since" : "Written over\(at)",
                             color: file.state == "same" ? Ink.soft : Ink.look, keeps: .value).padding(.horizontal, 6).padding(.vertical, 3)
                    }
                    .buttonStyle(RowStyle()).disabled(file.state == "gone")
                }
                if files.more > 0 { Note(text: "\(files.more) more came back. Their names were not kept.").padding(6) }
            }
            .padding(6)
        }
        .glass()
    }

    @ViewBuilder private func facts(_ job: Job) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if job.bad {
                Text(Say.ending(job)).font(Face.strong).foregroundStyle(Ink.fail).textSelection(.enabled).lineLimit(3)
                if job.unsure { Text("\(job.count!) files came back: \(Say.files(job)). Look at them before you run it again. \(job.why)").foregroundStyle(Ink.look) }
                if job.began != nil, let last = job.error, !last.isEmpty { Text("Then, last of all: \(last)").foregroundStyle(Ink.soft).textSelection(.enabled).lineLimit(2) }
                if !job.unsure { Text((job.during.map { "It failed while \(["sending": "its files were sent", "returning": "its files came back"][$0] ?? "it ran"). " } ?? "")
                     + ((job.count ?? 0) == 0 ? "No files came back." : "\(job.count!) files came back before it failed: \(Say.files(job)).")).foregroundStyle(Ink.soft) }
                if let later = model.later(job) {
                    HStack(spacing: 10) {
                        Text("\(model.after(job) ?? ""). That made \(Say.files(later)).").foregroundStyle(model.retried(job) ? Ink.look : Ink.soft)
                        Button("Open that run") { model.open = .job(later.id) }.buttonStyle(LinkStyle())
                    }
                }
            } else if job.stage == "done" {
                let count = job.count ?? 0
                Text("Made \(Say.files(job))" + (count > 1 && job.others == nil && job.made?.isEmpty == false ? ". \(count) files came back in all" : "")).font(Face.strong).foregroundStyle(Ink.ink)
                if let touched = job.touched, job.result != nil { Text("\(touched) of its other files \(touched == 1 ? "is" : "are") not as this job left \(touched == 1 ? "it" : "them").").foregroundStyle(Ink.soft) }
                if job.result == nil, count > 0 {
                    Text(job.touched != nil && job.touched == job.others ? "All of that has been moved or deleted since." : "That has been moved or deleted since.").foregroundStyle(Ink.look)
                } else if let gone = job.gone, let among = job.among {
                    Text("\(gone) of those \(among) files \(gone == 1 ? "is" : "are") gone from the folder.").foregroundStyle(Ink.look)
                } else if let changed = job.changed {
                    let one = job.result.map { !$0.hasSuffix("/") && changed == 1 } ?? false
                    Text("\(one && !Say.files(job).contains(" in ") ? "That file was" : "\(changed) of those files \(changed == 1 ? "was" : "were")") written over\(job.since.map { " \(Say.when($0))" } ?? " since"), so Finder shows something newer.\(job.preview?.isEmpty == false ? " The picture here is still from this job." : "")").foregroundStyle(Ink.look)
                }
            } else if job.stage == "stopped" {
                Text("Files it already made stayed on the Grill.").foregroundStyle(Ink.soft)
            } else if job.waiting {
                Text("\(model.turn(job)). \(Say.usual(job)).").font(Face.strong).foregroundStyle(Ink.ink)
            } else if let into = job.into {
                Text("Saves to \(into) in the project folder, once it is done.").foregroundStyle(Ink.soft)
            }
            Text(["\(Say.program(job)) on the Grill", job.ran.map { "started \(Say.when($0))" } ?? "", job.by.map { "sent by \($0)" } ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")).font(Face.small).foregroundStyle(Ink.soft)
            Text((job.folder as NSString).abbreviatingWithTildeInPath).font(Face.small).foregroundStyle(Ink.soft).lineLimit(1).truncationMode(.middle).textSelection(.enabled).help(job.folder)
            Text(job.line).font(Face.code).foregroundStyle(Ink.soft).textSelection(.enabled).lineLimit(2)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
