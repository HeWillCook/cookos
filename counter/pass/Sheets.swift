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
            let words = VStack(alignment: .leading, spacing: 4) {
                Text(one.text).lineSpacing(2).foregroundStyle(done || one.answered ? Ink.soft : Ink.ink).strikethrough(done).multilineTextAlignment(.leading)
                if from {
                    HStack(spacing: 5) {
                        Glyph(sign: .maker(one.maker), size: 13)
                        if let group = one.group { Glyph(sign: .group(group), size: 12) }
                        Text("\(one.title), \(Say.moment(one.at))").font(Face.small).foregroundStyle(Ink.soft)
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
            if from { Button { model.show(.agent(one.thread)) } label: { words }.buttonStyle(RowStyle()) } else { words.textSelection(.enabled) }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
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
        _lines = State(initialValue: Log.tail(Pass.log(id), 250))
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
                    if job.machine == nil, let result = job.result { Button(job.changed == nil ? "Show results in Finder" : "Show what is there now") { Pass.reveal(result) }.buttonStyle(KeyStyle()) }
                    if job.bad, model.failures.contains(where: { $0.id == job.id }) { Button("Dismiss") { model.dismiss(job.id) }.buttonStyle(KeyStyle()) }
                    if job.machine == nil { Button("Open project folder") { NSWorkspace.shared.open(URL(fileURLWithPath: job.folder)) } }
                    CopyButton(title: (job.bad ? "Copy command to retry" : "Copy command") + (job.machine.map { " on \(Say.machine($0))" } ?? ""), text: "cd \(Say.quoted(job.folder)) && cook grill run \(job.name.contains(" ") ? "--name \(Say.quoted(job.name)) " : "")\(job.line)")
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
                Text(job.waiting ? "It leaves the line. If it starts before this reaches it, it goes on." : "The Grill ends it right away. Files it already made stay on the Grill and do not come back \(job.machine.map { "to \(Say.machine($0))" } ?? "here").")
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
                    .buttonStyle(RowStyle()).disabled(file.state == "gone" || job.machine != nil)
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
                        Button("Open that run") { model.show(.job(later.id)) }.buttonStyle(LinkStyle())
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
                    Text("\(one && !Say.files(job).contains(" in ") ? "That file was" : "\(changed) of those files \(changed == 1 ? "was" : "were")") written over\(job.since.map { " \(Say.when($0))" } ?? " since"), so what is there now is newer.\(job.preview?.isEmpty == false ? " The picture here is still from this job." : "")").foregroundStyle(Ink.look)
                }
            } else if job.stage == "stopped" {
                Text("Files it already made stayed on the Grill.").foregroundStyle(Ink.soft)
            } else if job.waiting {
                Text("\(model.turn(job)). \(Say.usual(job)).").font(Face.strong).foregroundStyle(Ink.ink)
            } else if let into = job.into {
                Text("Saves to \(into) in the project folder, once it is done.").foregroundStyle(Ink.soft)
            }
            if let machine = job.machine, let result = job.result { Text("Its files are on \(Say.machine(machine)), in \(result)").font(Face.small).foregroundStyle(Ink.ink).textSelection(.enabled).lineLimit(1).truncationMode(.middle).help(result) }
            Text(["\(Say.program(job)) on the Grill", job.machine.map { "from \(Say.machine($0))" } ?? "", job.ran.map { "started \(Say.when($0))" } ?? "", job.by.map { "sent by \($0)" } ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")).font(Face.small).foregroundStyle(Ink.soft)
            Text((job.folder as NSString).abbreviatingWithTildeInPath).font(Face.small).foregroundStyle(Ink.soft).lineLimit(1).truncationMode(.middle).textSelection(.enabled).help(job.folder)
            Text(job.line).font(Face.code).foregroundStyle(Ink.soft).textSelection(.enabled).lineLimit(2)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
