import AppKit
import SwiftUI

// Pull requests, read and merged here: the list on the left, and all of the one picked beside it, with its diff.

/// Opens a page on the web. Nothing else is opened from what GitHub says.
private func visit(_ link: String) { if let url = URL(string: link), url.scheme == "https" { NSWorkspace.shared.open(url) } }

/// "+1554 −511", green and red.
private struct Counts: View {
    let additions, deletions: Int
    var font = Face.small

    var body: some View {
        HStack(spacing: 5) {
            Text("+\(additions.formatted())").foregroundStyle(Ink.good)
            Text("−\(deletions.formatted())").foregroundStyle(Ink.fail)
        }
        .font(font).fixedSize()
    }
}

private struct Heading: View {
    let text: String
    var body: some View { Text(text).font(Face.smallStrong).foregroundStyle(Ink.soft).padding(.horizontal, 10).padding(.top, 8).padding(.bottom, 2) }
}

struct PullsPage: View {
    @EnvironmentObject var model: PassModel
    let room: CGSize

    var body: some View {
        let wide = room.width >= 900, shown = model.shownPull
        let layout = wide ? AnyLayout(HStackLayout(alignment: .top, spacing: 4)) : AnyLayout(VStackLayout(spacing: 4))
        layout {
            list(shown).frame(width: wide ? min(420, max(300, room.width * 0.28)) : nil, height: wide ? nil : min(240, room.height * 0.34))
            Plate(left: !wide, cut: 4, lit: model.light(on: .pulls)) {
                Group {
                    if let shown { PullView(url: shown, compact: room.width < 620 || room.height < 520).id(shown) } else {
                        Note(text: model.troubles["pulls"] != nil ? "Couldn’t refresh pull requests. Check GitHub sign-in and try again." : model.pullList == nil ? "Checking the pull requests" : model.pullList?.pulls == nil ? "The pull requests are not known. Is gh signed in?" : "No open pull requests, and none merged lately.")
                            .padding(14).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).glass()
                    }
                }
                .padding(.leading, wide ? 8 : 16).padding(.trailing, 16).padding(.vertical, 8)
            }
        }
        .padding(.horizontal, 8).padding(.bottom, 6)
        // Whichever shows at first stays, however the list is sorted later.
        .onChange(of: shown, initial: true) { if model.reading != $1 { model.reading = $1 } }
    }

    private func list(_ shown: String?) -> some View {
        let open = model.pullList?.pulls ?? [], yours = open.filter(\.yours), rest = open.filter { !$0.yours }, done = model.pullList?.done ?? []
        return Plate(right: false, cut: 1, lit: model.light(on: .pulls)) {
            VStack(alignment: .leading, spacing: 6) {
                Title(text: "Pull requests", note: model.stale("pulls").map { "Checked \($0) ago" } ?? (model.pullList?.pulls == nil ? "" : "\(model.pullList?.open ?? open.count) open"),
                      color: model.stale("pulls") == nil ? Ink.soft : Ink.look, sign: Place.pulls.sign) {
                    Button { model.reloadPulls() } label: { Image(systemName: "arrow.clockwise") }
                        .buttonStyle(LinkStyle()).disabled(model.refreshingPulls).help("Refresh pull requests").accessibilityLabel("Refresh pull requests").keyboardShortcut("r")
                }
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        if !yours.isEmpty { Heading(text: "Review and merge") }
                        ForEach(yours) { row($0, shown) }
                        if !rest.isEmpty { Heading(text: "Open") }
                        ForEach(rest) { row($0, shown) }
                        if open.isEmpty, model.pullList?.pulls != nil { Note(text: "No open pull requests.").padding(10) }
                        if !done.isEmpty { Heading(text: "Merged lately") }
                        ForEach(done) { row($0, shown, merged: true) }
                    }
                    .padding(.bottom, 6)
                }
                .glass()
            }
            .padding(.leading, 16).padding(.trailing, 8).padding(.vertical, 8)
        }
    }

    private func row(_ pull: Sous.Pull, _ shown: String?, merged: Bool = false) -> some View {
        let here = pull.url == shown, gone = merged || model.mergedHere.contains(pull.url)
        let state = gone ? pull.closed > 0 ? "Merged \(Say.when(pull.closed))" : "Merged" : model.unmerged[pull.url] != nil ? "Not merged" : pull.draft ? "Draft" : pull.blocked?.isEmpty == false ? pull.blocked! : pull.state ?? "Open"
        let color = gone ? Ink.soft : model.unmerged[pull.url] != nil || pull.needs?.isEmpty == false ? Ink.fail : pull.yours ? Ink.calm : Ink.soft
        return Button { model.show(.pull(pull.url)) } label: {
            HStack(alignment: .top, spacing: 8) {
                Key(sign: gone ? .merged : pull.draft ? .draft : .pull, size: 20).padding(.top, 2)
                VStack(alignment: .leading, spacing: 1) {
                    Text(pull.title).font(Face.strong).foregroundStyle(Ink.ink).lineLimit(2).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        Text("\(pull.repo) #\(pull.number)").foregroundStyle(Ink.soft).layoutPriority(1)
                        Spacer(minLength: 4)
                        if let add = pull.additions, let cut = pull.deletions { Counts(additions: add, deletions: cut) }
                    }
                    Text(state).foregroundStyle(color)
                }
                .font(Face.small).lineLimit(1)
            }
            .padding(.horizontal, 10).padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(here ? Ink.calm.opacity(0.20) : .clear)
            .overlay(alignment: .leading) { if here { Rectangle().fill(Ink.calm).frame(width: 3) } }
        }
        .buttonStyle(RowStyle())
        .accessibilityAddTraits(here ? .isSelected : [])
    }
}

/// One line of a diff, with its number before the change and after.
struct DiffLine: Identifiable {
    enum Kind { case same, add, cut, hunk }
    let id: Int
    let kind: Kind
    var old, new: Int?
    let text: String

    static func read(_ patch: String) -> [DiffLine] {
        guard !patch.isEmpty else { return [] }
        var out: [DiffLine] = [], old = 0, new = 0
        for (i, raw) in patch.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
            let line = raw.replacingOccurrences(of: "\t", with: "    ").replacingOccurrences(of: "\r", with: "")
            if line.hasPrefix("@@") {
                let numbers = line.split(separator: " ").dropFirst().prefix(2).map { Int($0.dropFirst().prefix { $0 != "," }) ?? 0 }
                if numbers.count == 2 { (old, new) = (numbers[0], numbers[1]) }
                out.append(DiffLine(id: i, kind: .hunk, text: line))
            } else if line.hasPrefix("+") {
                out.append(DiffLine(id: i, kind: .add, new: new, text: String(line.dropFirst()))); new += 1
            } else if line.hasPrefix("-") {
                out.append(DiffLine(id: i, kind: .cut, old: old, text: String(line.dropFirst()))); old += 1
            } else if !line.hasPrefix("\\") {
                out.append(DiffLine(id: i, kind: .same, old: old, new: new, text: String(line.dropFirst()))); old += 1; new += 1
            }
        }
        return out
    }
}

extension Review.File {
    /// Nobody reads a lock file, and a very long diff should not bury the ones after it. Both open with a click.
    var folded: Bool {
        let name = (path as NSString).lastPathComponent
        return ["package-lock.json", "bun.lock", "bun.lockb", "yarn.lock", "pnpm-lock.yaml", "Cargo.lock", "uv.lock", "Package.resolved"].contains(name)
            || [".min.js", ".min.css", ".svg", ".map"].contains { name.hasSuffix($0) } || additions + deletions > 600
    }
}

/// All of one pull request.
struct PullView: View {
    @EnvironmentObject var model: PassModel
    let url: String
    let compact: Bool
    /// The files that were opened or closed by hand, against how they started.
    @State private var turned: Set<String> = []

    var body: some View {
        let listed = model.pulls.first { $0.url == url }, review = model.reviews[url]
        VStack(alignment: .leading, spacing: 6) {
            head(listed, review)
            if let review {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                        about(review)
                        ForEach(review.files) { file in
                            let open = file.folded == turned.contains(file.path)
                            Section {
                                if open { diff(file, review.head) }
                            } header: {
                                title(file, open)
                            }
                        }
                        if review.more > 0 { Note(text: "\(review.more) more files are not listed here. Open it on GitHub for those.").padding(12) }
                    }
                }
                .glass()
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Note(text: model.unread[url].map { "It could not be read: \($0)" } ?? "Reading the pull request")
                    if model.unread[url] != nil { Button("Try again") { model.read(url) }.buttonStyle(KeyStyle()) }
                }
                .padding(14).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).glass()
            }
        }
    }

    /// What stays in view while the diff scrolls: what it is, how its checks are, and the button.
    private func head(_ listed: Sous.Pull?, _ review: Review?) -> some View {
        let merged = model.mergedHere.contains(url) || review?.state == "merged" || listed.map { $0.closed > 0 } == true
        // New commits since it was read: the diff on screen is not what a merge would take.
        let moved = review.map { review in listed?.head.map { !$0.isEmpty && $0 != review.head } ?? false } ?? false
        let closed = review?.state == "closed"
        let reason: String? = {
            if merged || closed { return nil }
            if listed?.draft == true || review?.draft == true { return "Draft. Mark it ready for review on GitHub." }
            if let error = model.unread[url] { return review == nil ? "Couldn’t load the changes." : "Refresh failed. \(error)" }
            if moved { return "New commits arrived. Refreshing the diff…" }
            guard let listed else { return "Refresh the list to check merge eligibility." }
            guard listed.yours else { return listed.blocked ?? listed.state ?? "Checking merge requirements…" }
            return review == nil ? "Loading changes before merge…" : nil
        }()
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(review?.title ?? listed?.title ?? url).font(compact ? Face.name : Face.big).foregroundStyle(Ink.ink).lineLimit(2).textSelection(.enabled)
                    if let listed {
                        Text("\(listed.repo) #\(listed.number)" + (review.map { ", \($0.branch) into \($0.base), by \($0.by), opened \(Say.when($0.opened))" } ?? ""))
                            .font(Face.small).foregroundStyle(Ink.soft).lineLimit(1).truncationMode(.middle).textSelection(.enabled)
                    }
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 6) {
                    if merged {
                        Text("Merged").font(Face.name).foregroundStyle(Ink.good)
                    } else if closed {
                        Text("Closed").font(Face.name).foregroundStyle(Ink.soft)
                    } else if let listed, reason == nil {
                        MergeButton(pull: listed, big: true)
                    } else {
                        Button("Merge") {}.buttonStyle(KeyStyle()).disabled(true)
                    }
                    Button("Open on GitHub") { visit(url) }.buttonStyle(LinkStyle())
                }
                .padding(.trailing, 6)         // Clear of the screw in the corner.
            }
            if let reason { Text(reason).font(Face.strong).foregroundStyle(Ink.look).fixedSize(horizontal: false, vertical: true) }
            if let review {
                HStack(spacing: 10) {
                    Counts(additions: review.additions, deletions: review.deletions, font: Face.strong)
                    Text("\(review.changed) file\(review.changed == 1 ? "" : "s"), \(review.commit_count) commit\(review.commit_count == 1 ? "" : "s")").foregroundStyle(Ink.ink)
                    if !merged, !closed, reason == nil, let listed {
                        Text(listed.state ?? "").foregroundStyle(Ink.soft)
                    }
                }
                .font(Face.small).lineLimit(1)
                let total = review.additions + review.deletions
                if total > 0 {
                    Bar(part: Double(review.additions) / Double(total), color: Ink.good, height: 4)
                        .background(Ink.fail).clipShape(Capsule())
                }
                if !review.checks.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) { ForEach(review.checks) { check($0) } }
                    }
                }
            }
            if let failed = model.unmerged[url] { Text("Not merged: \(failed)").font(Face.strong).foregroundStyle(Ink.fail).textSelection(.enabled) }
        }
    }

    private func check(_ one: Review.Check) -> some View {
        let (mark, color): (String, Color) = ["passed": ("checkmark", Ink.good), "failed": ("xmark", Ink.fail), "running": ("circle.dotted", Ink.work),
                                              "waiting": ("hand.raised.fill", Ink.look)][one.state] ?? ("minus", Ink.soft)
        return Button { visit(one.url) } label: {
            HStack(spacing: 5) {
                Image(systemName: mark).font(.system(size: 10, weight: .bold)).foregroundStyle(color)
                Text(one.name).foregroundStyle(Ink.ink)
                Text(one.state == "waiting" ? "waits for you" : one.state).foregroundStyle(color)
            }
            .font(Face.small).padding(.horizontal, 7).padding(.vertical, 3).fixedSize()
        }
        .buttonStyle(RowStyle()).slot().disabled(!one.url.hasPrefix("https://"))
    }

    /// What its author says, what others said, and its commits.
    private func about(_ review: Review) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if review.body.isEmpty { Note(text: "No description.") } else { Prose(text: review.body) }
            if !review.notes.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Conversation").font(Face.card).foregroundStyle(Ink.ink)
                    ForEach(Array(review.notes.enumerated()), id: \.offset) { _, note in
                        VStack(alignment: .leading, spacing: 3) {
                            Text("\(note.who) \(note.what)" + (note.path.map { " on \($0)" + (note.line.map { ", line \($0)" } ?? "") } ?? "") + ", \(Say.when(note.at))")
                                .font(Face.smallStrong).foregroundStyle(note.what == "asked for changes" ? Ink.look : note.what == "approved" ? Ink.good : Ink.soft)
                            if !note.body.isEmpty { Prose(text: note.body) }
                        }
                        .padding(8).frame(maxWidth: .infinity, alignment: .leading).slot()
                    }
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(review.commit_count == 1 ? "1 commit" : "\(review.commit_count) commits").font(Face.card).foregroundStyle(Ink.ink)
                ForEach(review.commits) { commit in
                    HStack(spacing: 10) {
                        Text(commit.id).font(Face.code).foregroundStyle(Ink.calm)
                        Text(commit.title).foregroundStyle(Ink.ink)
                        Spacer(minLength: 4)
                        Text(Say.moment(commit.at)).foregroundStyle(Ink.soft)
                    }
                    .font(Face.small).lineLimit(1)
                }
            }
            .frame(maxWidth: 820, alignment: .leading)
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
    }

    private func title(_ file: Review.File, _ open: Bool) -> some View {
        Button { if turned.contains(file.path) { turned.remove(file.path) } else { turned.insert(file.path) } } label: {
            HStack(spacing: 8) {
                Image(systemName: open ? "chevron.down" : "chevron.right").font(.system(size: 10, weight: .bold)).foregroundStyle(Ink.soft).frame(width: 12)
                Text(file.from.map { "\($0) → \(file.path)" } ?? file.path).font(Face.strong).foregroundStyle(Ink.ink).lineLimit(1).truncationMode(.head)
                if file.status != "modified" { Text(file.status.capitalized).font(Face.smallStrong).foregroundStyle(file.status == "added" ? Ink.good : file.status == "removed" ? Ink.fail : Ink.calm) }
                Spacer(minLength: 8)
                Counts(additions: file.additions, deletions: file.deletions)
            }
            .padding(.horizontal, 10).padding(.vertical, 5)
            .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .background(Color(hex: 0x1A1E28))
        .overlay(alignment: .bottom) { Rectangle().fill(Ink.rim).frame(height: 1) }
        .padding(.top, 1)
    }

    /// Read once, not every time the screen is drawn.
    private static var kept: [String: [DiffLine]] = [:]
    private static func lines(_ file: Review.File, _ head: String) -> [DiffLine] {
        let key = "\(head) \(file.path)"
        if let known = kept[key] { return known }
        if kept.count > 600 { kept = [:] }
        let made = DiffLine.read(file.patch ?? "")
        kept[key] = made
        return made
    }

    @ViewBuilder private func diff(_ file: Review.File, _ head: String) -> some View {
        if file.patch == nil && file.cut == 0 {
            Note(text: file.additions + file.deletions == 0 ? "Nothing to show: a picture or other binary file, or only its name changed." : "GitHub does not send a diff this large.").padding(10)
        }
        ForEach(Self.lines(file, head)) { line in
            HStack(alignment: .top, spacing: 0) {
                number(line.old)
                number(line.new)
                Text(line.kind == .add ? "+" : line.kind == .cut ? "−" : " ").foregroundStyle(line.kind == .add ? Ink.good : Ink.fail).frame(width: 16)
                Text(line.text.isEmpty ? " " : line.text).foregroundStyle(line.kind == .hunk ? Ink.soft : Ink.ink).textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
            }
            .font(Face.code)
            .padding(.vertical, line.kind == .hunk ? 3 : 0.5)
            .background(line.kind == .add ? Ink.good.opacity(0.13) : line.kind == .cut ? Ink.fail.opacity(0.14) : line.kind == .hunk ? Ink.calm.opacity(0.09) : .clear)
        }
        if file.cut > 0 { Note(text: "\(file.cut.formatted()) more lines are not shown here. Open it on GitHub for those.").padding(10) }
    }

    private func number(_ value: Int?) -> some View {
        Text(value.map(String.init) ?? "").foregroundStyle(Ink.soft.opacity(0.6)).frame(width: 38, alignment: .trailing)
    }
}

/// Markdown as people write it on GitHub: text, and blocks of code set apart. Pictures and hidden comments are left out.
struct Prose: View {
    let text: String

    var body: some View {
        let clean = text.replacingOccurrences(of: #"(?s)<!--.*?-->"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"!\[[^\]]*\]\([^)]*\)|<img[^>]*>"#, with: "(picture)", options: .regularExpression)
        let parts = clean.components(separatedBy: "```")
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(parts.enumerated()), id: \.offset) { i, part in
                if i % 2 == 0 {
                    let words = part.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !words.isEmpty { Text(Say.styled(words)).foregroundStyle(Ink.ink).lineSpacing(3).textSelection(.enabled).fixedSize(horizontal: false, vertical: true) }
                } else {
                    // The first line names the language.
                    Text(part.drop { $0 != "\n" }.trimmingCharacters(in: .newlines)).font(Face.code).foregroundStyle(Ink.ink).textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true).padding(8).frame(maxWidth: .infinity, alignment: .leading).slot()
                }
            }
        }
        .frame(maxWidth: 820, alignment: .leading)          // A longer line is hard to read.
    }
}
