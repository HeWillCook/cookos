import AppKit
import SwiftUI
import UserNotifications

// What bin/cook-pass prints, part by part.

struct Job: Decodable, Identifiable, Equatable {
    let id, name, folder, stage, kind: String
    let command: [String]
    let started: Double
    var ran, ended, fraction, left, usual: Double?
    var code, count: Int?
    /// How many of its frames are done, and how many there are.
    var steps: [Int]?
    /// The loss of a model in training, oldest first.
    var curve: [Double]?
    var label, detail, last, error, image, preview: String?
    /// What it made in a few words, where that is, where a running job puts its pictures, and the agent that sent it.
    var made, result, into, by, thread: String?
    /// Whose model that agent uses, and the sidebar group it is in.
    var maker: String?
    var group: ThreadGroup?
    /// A mark that two runs share when they do exactly the same thing.
    var same: String?
    /// The step it failed in, and what its finish time is based on: its own progress, or how long it took last time.
    var during, basis: String?
    /// Seconds a frame takes, how long it has printed nothing, and the newest loss.
    var each, quiet, loss: Double?
    /// How many of its files something else has written over since, when, and how many are gone.
    var changed, gone: Int?
    var since: Double?
    /// Seconds its files took to come back last time.
    var back: Double?
    /// Which frame the picture shows, and the first error when the last one came from it.
    var shows, began: String?
    /// How many files `made` is about.
    var among: Int?
    /// How many other files came back, and how many of those are not as they were.
    var others, touched: Int?
    /// The graph of the loss leaves out the start of the run.
    var partial: Bool?
    /// The machine that sent it. nil is this Mac. Its paths are paths there, so nothing here opens them.
    var machine: String?
    /// Its files are here, but the connection broke before the Grill said how the program ended.
    var unsure: Bool { stage == "failed" && during == "returning" && (count ?? 0) > 0 }
    /// What became of them, in two words, or nil when they are all still as this job made them.
    var fate: String? {
        if let gone, let among { return gone >= among ? "deleted since" : "\(gone) of \(among) deleted" }
        guard let changed, let among else { return nil }
        return changed >= among ? "replaced since" : "\(changed) of \(among) replaced"
    }
    /// The error to act on.
    var why: String { began ?? error?.components(separatedBy: "\n")[0] ?? "" }

    var active: Bool { ["sending", "running", "returning"].contains(stage) }
    var waiting: Bool { stage == "waiting" }
    var over: Bool { !active && !waiting }
    var bad: Bool { stage == "failed" || stage == "lost" }
    var guess: Bool { basis == "last" }
    var log: URL { Pass.log(id) }
    var line: String { command.map(Say.quoted).joined(separator: " ") }
}

/// What a job brought back, and what became of it. Numbered files are one row.
struct Files: Decodable {
    struct Row: Decodable, Identifiable { let name, state: String; let count, touched: Int; var at: Double?; var id: String { name } }
    let files: [Row]
    let more: Int
}

struct Jobs: Decodable { let jobs: [Job] }

/// Another machine's jobs: "on", "off" or "silent", with what it said last, and its newest commits.
struct AwayJobs: Decodable, Equatable {
    let state: String
    var note: String?
    let jobs: [Job]
    let commits: [Counter.Commit]
}

struct GPU: Decodable {
    let name: String
    var memory: [Double]?
    var busy, heat, watts, limit, fan: Double?
}

struct Grill: Decodable {
    let state: String
    var note: String?
    /// Whether `cook grill run` would start a job now, by the same checks. nil when that cannot be known.
    var free: Bool?
    /// Why not: reserved, apps, game, or a sentence.
    var why: String?
    var gpu: GPU?
    var apps: [String]?
    var left: Double?
    var cpu, up: Double?
    var memory, disk: [Double]?
}

struct Activity: Decodable {
    struct App: Decodable { let name: String; let cpu: Double }
    struct Machine: Decodable { let host, state: String; let apps: [App] }
    let machines: [Machine]
}

/// Transfers to and from Pantry.
struct Moves: Decodable {
    struct Move: Decodable, Identifiable {
        let id, name, to, stage: String
        var incoming: Bool?
        var tool: String?
        /// Files and bytes of the stage it is in.
        let done, of: Int
        let bytes, size, started: Double
        var ended: Double?
        var note: String?
    }
    let moves: [Move]
}

struct Kitchen: Decodable {
    struct Node: Decodable { let name: String; let on: Bool; let cpu, cores: Double; let memory: [Double]; let up: Double }
    struct Guest: Decodable, Identifiable {
        let id: Int
        let name, state: String
        let cpu, cores, disk, up: Double
        let memory: [Double]
        var backup, allowed: Double?
        var offsite: Offsite?
        /// Off on purpose: it does not start with the Kitchen.
        var parked: Bool?
        /// The filesystems inside it, largest first. Only a running VM with its guest agent has any.
        var volumes: [Volume]?
        /// Older than its job's schedule allows, or two days when no job names it. When Proxmox lists none at all, nobody knows.
        var overdue: Bool { backup.map { Date().timeIntervalSince1970 - $0 > allowed ?? 172_800 } ?? false }
    }
    struct Volume: Decodable { let at: String; let disk: [Double] }
    struct Offsite: Decodable {
        let checked: Bool
        var at: Double?
        /// It runs every night, so a day and a half without one means a night was missed.
        var overdue: Bool { checked && (at.map { Date().timeIntervalSince1970 - $0 > 129_600 } ?? true) }
        var age: String { at.map { "\(Say.rough(Date().timeIntervalSince1970 - $0)) ago" } ?? (checked ? "None seen" : "Not checked") }
    }
    struct Latest: Decodable { let name: String; let at, took: Double }
    /// A physical disk. `life` is the percent an SSD has left.
    struct Drive: Decodable, Identifiable {
        let name, model, health, kind: String
        let size: Double
        var life: Double?
        var id: String { name }
        var failing: Bool { !["PASSED", "OK", "UNKNOWN"].contains(health) }
    }
    struct Schedule: Decodable, Identifiable { let id, of, when, to, keeps: String; var next: Double?; let on: Bool }
    struct Done: Decodable, Identifiable { let id, name, state: String; let at: Double; var took: Double? }
    struct Store: Decodable { let name: String; let disk: [Double] }
    struct Task: Decodable, Identifiable { let id, name, state, note: String; let started: Double; var ended: Double? }
    let state: String
    var note, link: String?
    var nodes: [Node]?
    var guests: [Guest]?
    var stores: [Store]?
    var tasks: [Task]?
    var latest: Latest?
    var cpu, version: String?
    var disks: [Drive]?
    var schedules: [Schedule]?
    var history: [Done]?
}

/// The Kitchen's last day: rows of [when, cpu, memory, bytes in a second, bytes out a second].
struct Trends: Decodable {
    struct Machine: Decodable, Identifiable { let name: String; let rows: [[Double?]]; var id: String { name } }
    let machines: [Machine]
}

struct Counter: Decodable {
    struct Disk: Decodable {
        let free, total: String
        let used_percent: Double
        var short: Bool { used_percent >= 85 || Say.gigabytes(free) ?? 99 < 25 }
    }
    struct Session: Decodable, Identifiable { let name: String; let windows: Int; let attached: Bool; var id: String { name } }
    struct Battery: Decodable { let percent: Double; let plugged: Bool; var left: String? }
    struct Commit: Decodable, Equatable { let title, repo, path: String; let at: Double; var machine: String? }
    /// The daily copy of this Mac to Pantry. Absent when it is off.
    struct Backup: Decodable {
        var at, since: Double?
        var error: String?
        /// Two days without one. A Mac that was asleep catches up within the hour.
        var overdue: Bool { Date().timeIntervalSince1970 - (at ?? since ?? 0) > 172_800 }
        var age: String { at.map { "\(Say.rough(Date().timeIntervalSince1970 - $0)) ago" } ?? "Not yet" }
    }
    var backup: Backup?
    /// What the last cook update could not bring up to date.
    var behind: [String]?
    let cores: Double
    var ram: [Double]?
    var battery: Battery?
    var commits: [Commit]?
    let load, uptime: String
    let disk: Disk
    let tmux: [Session]

    var loadNow: Double? { load.split(whereSeparator: { $0 == " " || $0 == "," }).first.flatMap { Double($0) } }
}

/// Work that exists only on this Mac, or only on another machine.
struct Unsaved: Decodable {
    struct Item: Decodable, Identifiable { let name, path, state: String; var machine: String?; var id: String { "\(machine ?? "") \(path)" } }
    let items: [Item]
    /// The other machines that could not be looked through, and why.
    var unchecked: [String]?
    var checked: Int?
    var at: Double?
}

/// What uses this Mac's processor and memory now. `cpu` is in cores.
struct Processes: Decodable {
    struct App: Decodable, Identifiable { let name: String; let cpu, memory: Double; let count: Int; var id: String { name } }
    let cpu, memory: [App]
}

/// The folders that take the most of this Mac's disk.
struct Space: Decodable {
    struct Item: Decodable, Identifiable { let path: String; let bytes: Double; var id: String { path } }
    let at: Double
    let items: [Item]
}

/// A month of AI use, as usage-dash counted it.
struct Usage: Decodable {
    struct Used: Decodable, Identifiable { let name: String; var provider: String?; let tokens, cost: Double; var id: String { name + (provider ?? "") } }
    struct Hit: Decodable, Identifiable { let id, provider, message: String; let at: Double; var resets: Double? }
    struct Machine: Decodable, Identifiable { let name: String; let tokens, cost: Double; let silent: Bool; var seen: Double?; var id: String { name } }
    let state: String
    var note: String?
    var tokens, cached, cost, unpriced, events: Double?
    var models, projects: [Used]?
    var machines: [Machine]?
    var hits: [Hit]?
}

/// All there is to read about a pull request before merging it.
struct Review: Decodable {
    struct Commit: Decodable, Identifiable { let id, title: String; let at: Double }
    struct Check: Decodable, Identifiable { let name, state, url: String; var id: String { name } }
    struct Remark: Decodable { let who, what, body: String; let at: Double; var path: String?; var line: Int? }
    struct File: Decodable, Identifiable {
        let path, status: String
        var from, patch: String?
        let additions, deletions, cut: Int
        var id: String { path }
    }
    let url, title, body, state, by, base, branch, head: String
    let draft: Bool
    let opened, merged: Double
    let additions, deletions, changed, commit_count, more: Int
    let commits: [Commit]
    let checks: [Check]
    let notes: [Remark]
    let files: [File]
}

struct Sous: Decodable {
    struct Limit: Decodable, Identifiable {
        let id, who, window: String
        let given, ends: Double?
        let exact: Bool
        /// Percent used an hour on average since the window began, and when that uses it up, if that is before it starts again.
        var pace, out: Double?
        /// When the window began, and [when, percent used] since then.
        var begins: Double?
        var line: [[Double]]?
        enum CodingKeys: String, CodingKey { case id, who, window, exact, at, pace, out, begins, line, given = "percent", ends = "resets" }
        /// It has started again since this answer, so the old number says nothing.
        private var past: Bool { ends.map { $0 <= Date().timeIntervalSince1970 } ?? false }
        /// How much is used. nil when its provider did not say.
        var percent: Double? { past ? nil : given }
        var resets: Double? { past ? nil : ends }
        /// When its provider said so, if that is known.
        var at: Double?
        /// What is left, rounded once, here, so the number, its color and its warning always agree. Nothing is left only when all of it is used.
        var left: Int? { percent.map { $0 >= 100 ? 0 : max(1, Int((100 - $0).rounded())) } }
        var low: Bool { left.map { $0 <= 20 } ?? false }
        var span: String {
            guard !window.isEmpty else { return "" }
            let trimmed = window.replacingOccurrences(of: "Rolling ", with: "", options: [.anchored, .caseInsensitive])
            return ["weekly", "monthly", "daily", "session"].contains(trimmed.lowercased()) ? trimmed.lowercased() : trimmed
        }
        var name: String { span.isEmpty ? who : "\(who), \(span)" }
        var amount: String { left.map { (exact ? "" : "~") + "\($0)%" } ?? "Unknown" }
        /// "~18% left this week" in as few words as there are: "weekly ~18% left".
        var brief: String {
            let when = resets.flatMap(Say.reset).map { ", resets \($0)" } ?? ""
            let early = out.map { ", runs out about \(Say.clock($0)) at this pace" } ?? ""
            return "\(span) \(left == 0 ? exact ? "used up" : "probably used up" : "\(amount) left")\(when)\(early)"
        }
    }
    struct Pull: Decodable, Identifiable {
        let repo, title, url: String
        let number: Int
        let draft: Bool
        let closed: Double
        var needs, state, head, blocked: String?
        var ready, waits, can: Bool?
        var opened: Double?
        var additions, deletions, files: Int?
        var id: String { url }
        /// Its commit, and how its review, checks and merge are.
        var standing: String { "\(head ?? "") \(state ?? "")" }
        /// Nothing stands between it and a merge but the user.
        var yours: Bool { can == true && !draft && closed == 0 && head?.isEmpty == false }
    }
    var limits: [Limit]?
    /// Why there are no limits.
    var why: String?
    var pulls: [Pull]?
    var open: Int?
    /// The last ones merged, newest first.
    var done: [Pull]?
}

/// What the agents in T3 Code are doing. `working` is nil when T3 Code cannot be read.
struct Agents: Decodable {
    struct Thread: Decodable, Identifiable {
        let id, title, project, model: String
        let helper, asks, failed: Bool
        let at: Double
        /// asks, waiting, starting or running. Then its question, and whose helper it is.
        var state, question, parent: String?
        /// What a waiting one waits for.
        var on: String?
        var maker: String?
        var group: ThreadGroup?
        /// The last thing it said, on one line and as it wrote it, what the user asked for, what it does now, and where it is in its plan.
        var said, whole, asked_for, act, step: String?
        var act_at, said_at: Double?
        /// What it left for the user to do, in its own words.
        var left: [String]?
        /// What ended its work, if that was an error.
        var why: String?
        /// "stopped", "interrupted" or "not started", when it did not simply finish.
        var end: String?
        /// How many tokens of its context are used, and how many fit.
        var context: [Double]?
        /// The machine it is on. nil is this Mac.
        var machine: String?
        var archived: Bool?
        /// It works now, not only later when something else is ready.
        var active: Bool { !asks && (state == "running" || state == "starting") }
        var moved: Double?
        var place: String { project == "No project" || project.isEmpty ? "" : project }
    }
    var working: [Thread]?
    var unread: [Thread]
    /// The newest finished ones, opened or not.
    var recent: [Thread]?
    /// Finished ones from before those that still have something for the user to do.
    var older: [Thread]?
    /// One thing an agent left for the user to do. `answered`: the user wrote in that thread since, so it may be settled.
    struct Left: Decodable, Identifiable { let id, thread, text, title: String; let at: Double; let answered: Bool; var maker: String?; var group: ThreadGroup?; var machine: String? }
    var owed: [Left]?
    var every: [Thread] {
        var out = (working ?? []) + unread
        for thread in (recent ?? []) + (older ?? []) where !out.contains(where: { $0.id == thread.id }) { out.append(thread) }
        return out
    }
}

/// One turn of an agent: when it ran, and whose model ran it.
struct Turn: Decodable { let from, to: Double; let maker: String; let live, failed: Bool }
/// A thread's turns of the last day.
struct Lane: Decodable, Identifiable { var id: String; let title: String; let helper: Bool; var machine: String?; let spans: [Turn] }
/// One UTC hour of one maker's work: seconds, tokens in all, and how many of those came from the cache.
struct Hour: Decodable { let at: Double; let maker: String; let seconds, tokens, cached: Double }
/// Every thread of this Mac, and what ran when.
struct Record: Decodable { var every: [Agents.Thread]; var runs: [Lane]; var hours: [Hour] }
/// Another machine's agents: "on", "off" or "silent", and all it said the last time it answered.
struct Elsewhere: Decodable {
    let state: String
    var note: String?
    var agents: Agents?
    var every: [Agents.Thread]?
    var runs: [Lane]?
    var hours: [Hour]?
}

/// What a machine said at one moment. The Grill: GPU, heat, power. The Counter: load, memory in use.
struct Reading {
    let at: Date
    let values: [Double?]
}

/// Something the user should know about, and where to go for it.
struct Matter: Identifiable {
    enum Go { case job(String), link(URL), agent(String), pull(String), page(Place), none }
    /// Worst first: a question holds up an agent, a failure means work is missing, and room that runs out can wait a little.
    /// Between them is what an agent left for the user to do.
    enum Rank: Int { case question, failure, left, problem, room, ready }
    let id, title, note: String
    let rank: Rank
    var go = Go.none
    /// The same in two or three words, for the plate of the machine it is about.
    var short = ""
    /// A pull request that can be merged from here.
    var pull: Sous.Pull?
    /// Something the user can put aside: a failed job, or a new device.
    var dismiss = false
    var color: Color { rank == .failure ? Ink.fail : rank == .ready ? Ink.calm : Ink.look }
}

enum Pass {
    static let jobs = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/state/cookos/jobs")
    /// Another machine's logs are copied into a folder of its own, so "oven:123" is oven/123.
    static func log(_ id: String) -> URL { jobs.appendingPathComponent("\(id.replacingOccurrences(of: ":", with: "/")).log") }
    static let window = "pass"
    /// An empty toolbar brings the window's buttons down to the height of the headline.
    @MainActor static func settle() {
        DispatchQueue.main.async {
            for window in NSApp.windows where window.identifier?.rawValue.hasPrefix(Pass.window) == true && window.toolbar == nil {
                window.toolbar = NSToolbar()
                window.toolbarStyle = .unifiedCompact
                window.titlebarSeparatorStyle = .none
            }
        }
    }

    /// The same as clicking the app in the Dock, which brings back a closed window.
    @MainActor static func front(_ what: Open?) {
        NSWorkspace.shared.open(Bundle.main.bundleURL)
        if let what { PassModel.shared.open = what }
    }

    static func reveal(_ path: String) { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)]) }

    /// T3 Code, where the agents are. It has no link to one thread.
    static func agents() {
        for id in ["com.t3tools.t3code"] {
            if let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) { NSWorkspace.shared.open(app); return }
        }
    }
    static let usage = URL(string: "http://127.0.0.1:4317")!
    static let admin = URL(string: "https://login.tailscale.com/admin/machines")!

    /// Run one of the CookOS commands this app carries.
    static func run(_ name: String, _ args: [String]) async -> (code: Int32, out: Data, error: String) {
        await withCheckedContinuation { done in
            DispatchQueue.global(qos: .utility).async {
                let bin = (Bundle.main.resourceURL ?? Bundle.main.bundleURL).appendingPathComponent("bin/\(name)")
                let p = Process(), out = Pipe(), err = Pipe()
                p.executableURL = bin
                p.arguments = args
                var env = ProcessInfo.processInfo.environment
                // Finder starts apps without the shell's PATH.
                env["PATH"] = NSHomeDirectory() + "/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
                p.environment = env
                p.standardInput = FileHandle.nullDevice
                p.standardOutput = out
                p.standardError = err
                do { try p.run() } catch { return done.resume(returning: (127, Data(), error.localizedDescription)) }
                // Errors are a line or two, so they fit in the pipe while this reads the rest.
                let data = out.fileHandleForReading.readDataToEndOfFile()
                let said = err.fileHandleForReading.readDataToEndOfFile()
                p.waitUntilExit()
                done.resume(returning: (p.terminationStatus, data,
                                        String(decoding: said, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)))
            }
        }
    }
}

@MainActor
final class PassModel: ObservableObject {
    static let shared = PassModel()
    @Published var open: Open?
    /// The page that shows.
    @Published var page = Place.needs
    /// The thread on the Agents page and the pull request on the Pulls page. nil picks the one that matters most.
    @Published var picked: String?
    @Published var reading: String?
    @Published var reviews: [String: Review] = [:]
    /// Why a pull request could not be read.
    @Published var unread: [String: String] = [:]
    // In-memory samples for the CPU rows. Stop drawing lines across gaps in collection.
    @Published private(set) var cpuHistory: [String: [Reading]] = [:]
    @Published var activity: Activity?
    @Published var processes: Processes?
    @Published var space: Space?
    @Published var usage: Usage?
    /// This Mac's jobs, and each other machine's. `jobs` has them all.
    @Published var mine: [Job]?
    @Published var theirs: [String: AwayJobs] = [:]
    @Published var grill: Grill?
    @Published var kitchen: Kitchen?
    @Published var moves: [Moves.Move]?
    @Published var counter: Counter?
    @Published var tailnet: Tailnet?
    @Published var unsaved: Unsaved?
    @Published var sous: Sous?
    @Published var pullList: Sous?
    /// This Mac's agents. `all` has every machine's.
    @Published var agents: Agents?
    @Published var away: [String: Elsewhere] = [:]
    @Published var record: Record?
    @Published var trends: Trends?
    /// What the list of all agents is searched for, and the one machine it shows, if not all. "" is this Mac.
    @Published var find = ""
    @Published var host: String?
    static let machines = ["oven"]
    @Published var past: [String: [Reading]] = [:]
    /// Failed jobs the user has dismissed.
    @Published var seen = UserDefaults.standard.stringArray(forKey: "seen") ?? []
    /// What was ticked or dismissed last, so a slip can be taken back.
    @Published var undo: String?
    @Published var waking = false
    @Published var wakeNote: String?
    /// What went wrong with the last look at each part. The old answer stays on screen, so it has to say how old it is.
    @Published var troubles: [String: String] = [:]
    /// Why a job could not be stopped, for a minute.
    @Published var refused: String?
    /// Pull requests being merged now, those that have been, and why the last try did not work.
    @Published var merging: Set<String> = []
    @Published var mergedHere: Set<String> = []
    @Published var unmerged: [String: String] = [:]

    /// When each job last got further, when it should be done, and the longest it took to get further so far.
    private var moved: [String: (mark: String, at: Date, due: Date?, seen: Bool, gap: Double?)] = [:]
    private var fresh: [String: Date] = [:]
    private var asked: [String: Date] = [:]
    private var busy: Set<String> = []
    private var readAt: [String: Date] = [:]
    /// How each pull request stood when it was last read.
    private var readAs: [String: String] = [:]
    private var heard: [String: Data] = [:]
    private var shown: [String: String] = [:]
    private var timer: Timer?
    private var light: Light?

    var jobs: [Job]? {
        mine.map { ($0 + Self.machines.flatMap { theirs[$0]?.jobs ?? [] }).sorted { $0.started > $1.started } }
    }

    /// The newest commits of every machine.
    var commits: [Counter.Commit] {
        let there = Self.machines.flatMap { name in (theirs[name]?.commits ?? []).map { var one = $0; one.machine = name; return one } }
        return Array(((counter?.commits ?? []) + there).sorted { $0.at > $1.at }.prefix(10))
    }

    /// Those still heard of come first, so one that went quiet never stands for what the Grill does now.
    var running: [Job] { let all = (jobs ?? []).filter(\.active); return all.filter { doubt($0) == nil } + all.filter { doubt($0) != nil } }
    /// First come, first served.
    var waiting: [Job] { (jobs ?? []).filter(\.waiting).reversed() }
    var over: [Job] { (jobs ?? []).filter(\.over).sorted { ($0.ended ?? 0) > ($1.ended ?? 0) } }
    /// Something is using the Grill that `cook grill run` did not send.
    var stranger: String? { running.isEmpty ? grill?.apps?.first : nil }

    /// Every machine's agents as one. One that cannot be asked keeps what it finished and left, but nothing of it counts as working.
    var all: Agents? {
        let there = Self.machines.compactMap { name in away[name].map { (name, $0) } }
        guard agents != nil || there.contains(where: { $0.1.agents != nil }) else { return nil }
        var out = agents ?? Agents(working: nil, unread: [], recent: [], older: [], owed: [])
        if stale("agents") != nil { out.working = out.working.map { _ in [] } }
        for (name, one) in there {
            guard let its = one.agents else { continue }
            if one.state == "on", stale(name) == nil, let working = its.working { out.working = (out.working ?? []) + working }
            out.unread += its.unread
            out.recent = (out.recent ?? []) + (its.recent ?? [])
            out.older = (out.older ?? []) + (its.older ?? [])
            out.owed = (out.owed ?? []) + (its.owed ?? [])
        }
        out.working?.sort { a, b in
            let order = { (t: Agents.Thread) in (t.asks ? 0 : 1, t.state == "waiting" || t.state == "queued" ? 1 : 0, t.helper ? 1 : 0, t.at) }
            return order(a) < order(b)
        }
        out.unread.sort { $0.at > $1.at }
        let recent = (out.recent ?? []).sorted { $0.at > $1.at }
        out.recent = Array(recent.prefix(8))
        out.older = recent.dropFirst(8) + (out.older ?? [])
        out.owed?.sort { $0.at > $1.at }
        return out
    }

    /// Every thread of every machine, newest first.
    var index: [Agents.Thread] { ((record?.every ?? []) + Self.machines.flatMap { away[$0]?.every ?? [] }).sorted { $0.at > $1.at } }
    var lanes: [Lane] { ((record?.runs ?? []) + Self.machines.flatMap { away[$0]?.runs ?? [] }).sorted { ($0.spans.map(\.to).max() ?? 0) > ($1.spans.map(\.to).max() ?? 0) } }
    var hours: [Hour] { (record?.hours ?? []) + Self.machines.flatMap { away[$0]?.hours ?? [] } }

    /// The other machines whose threads cannot be read right now, and why.
    var missing: [(name: String, why: String)] {
        Self.machines.compactMap { name in
            let title = Say.machine(name)
            if let old = stale(name) { return (name, "\(title) last answered \(old) ago") }
            guard let one = away[name], one.state != "on" else { return nil }
            return (name, one.state == "off" ? "\(title) is offline" : "\(title) did not answer\(one.note.map { ": \($0)" } ?? "")")
        }
    }

    func start() {
        guard timer == nil else { return }
        light = Light()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        tick()
    }

    private var visible: Bool {
        NSApp.windows.contains { $0.identifier?.rawValue.hasPrefix(Pass.window) == true && $0.occlusionState.contains(.visible) }
    }

    /// Seconds between questions. nil means do not ask.
    private func pace(_ part: String, visible: Bool) -> Double? {
        // Hidden, it still drives the menu bar and notifications. With no job to follow, a new one can take a few seconds to show.
        if part == "jobs" { return !visible ? 10 : running.isEmpty && waiting.isEmpty ? 5 : 2 }
        // Each look is an SSH connection. A Grill that is held by a job nobody has listed is probably held by one of theirs.
        if part.hasSuffix("-jobs") {
            let busy = running.contains { $0.machine != nil } || waiting.contains { $0.machine != nil } || grill?.why == "reserved" && running.isEmpty
            return busy ? 5 : visible ? 10 : 20
        }
        if part == "pulls" { return !visible ? 30 : page == .needs || page == .pulls ? 5 : 15 }
        if part == "history" { return heard[part] == nil ? 5 : nil }
        if part == "activity" { return visible && page == .needs ? 15 : nil }
        if part == "processes" { return visible && (page == .needs || page == .counter) ? 5 : nil }
        if part == "moves" { return asked[part] == nil ? 0 : !visible ? 60 : moves?.contains { $0.ended == nil } == true ? 2 : 5 }
        // What only one page shows is asked for while that page does.
        let only: [String: (Place, Double)] = ["space": (.counter, 600), "usage": (.sous, 300)]
        if let (place, every) = only[part] { return visible && page == place ? every : nil }
        if asked[part] == nil { return 0 }                  // Everything once, so a window that opens later has something to show.
        guard visible else {                                // The graphs go on while there is something to graph.
            return ["counter": 120, "tailnet": 300, "agents": 60, "oven": 120, "sous": 900][part] ?? (part == "grill" && !running.isEmpty ? 30 : nil)
        }
        switch part {
        case "grill":
            guard let grill, grill.state == "on" else { return grill == nil ? 0 : running.isEmpty ? 30 : 5 }
            return gaming ? 60 : 5                          // Leave a game alone.
        case "kitchen": return kitchen?.state == "on" ? 10 : 30
        case "agents": return 4
        case "oven": return 15                          // Each look is an SSH connection.
        case "record", "trends": return 60
        case "tailnet": return 30
        case "unsaved": return 600                          // Looks through every project, so not often.
        case "sous": return sous?.why != nil ? 20 : 120
        default: return 15
        }
    }

    /// Video memory in use, but neither a job of ours nor any other computing: probably a game.
    var gaming: Bool { grill?.why == "game" && running.isEmpty }

    private func tick() {
        let visible = visible
        if !running.isEmpty { light?.show(running) }        // Its last answer can get old without a new one.
        if visible, page == .pulls { refresh(shownPull) }
        readAhead()
        for part in ["jobs", "moves", "history", "grill", "kitchen", "trends", "counter", "tailnet", "agents", "record"] + Self.machines + Self.machines.map({ "\($0)-jobs" }) + ["pulls", "sous", "unsaved", "activity", "processes", "space", "usage"] {
            guard !busy.contains(part), let pace = pace(part, visible: visible),
                  Date().timeIntervalSince(asked[part] ?? .distantPast) >= pace else { continue }
            ask(part)
        }
    }

    private func ask(_ part: String) {
        if part == "pulls" { refreshingPulls = true }
        busy.insert(part)
        asked[part] = Date()
        Task {
            let said = await Pass.run("cook-pass", ["--json", part == "sous" ? "limits" : part])
            busy.remove(part)
            if part == "pulls" { refreshingPulls = false }
            do {
                guard said.code == 0 else { throw CocoaError(.fileReadUnknown) }
                try take(part, said.out)
                if troubles[part] != nil { troubles[part] = nil }
            } catch {
                let why = said.error.split(separator: "\n").last.map(String.init) ?? "It gave an answer The Pass could not read"
                if troubles[part] != why { troubles[part] = why }
            }
        }
    }

    func take(_ part: String, _ data: Data) throws {
        var read = true
        defer { if read { fresh[part] = Date() } }      // Only an answer it could read is news.
        // Everything on screen is drawn again when something is published, so an answer that says nothing new is dropped.
        if !["grill", "jobs", "processes", "activity"].contains(part), !part.hasSuffix("-jobs"), heard[part] == data { return }
        read = false
        let decoder = JSONDecoder()
        switch part {
        case "jobs":
            let next = try decoder.decode(Jobs.self, from: data).jobs
            announce(from: mine, to: next)
            if next != mine { mine = next }
            jobsChanged(next)
        case "oven-jobs":
            let next = try decoder.decode(AwayJobs.self, from: data)
            // A first answer that knows nothing is no list to compare with, or all of its history would be news.
            announce(from: theirs["oven"].flatMap { $0.state == "on" || !$0.jobs.isEmpty ? $0.jobs : nil }, to: next.jobs)
            if next != theirs["oven"] { theirs["oven"] = next }
            jobsChanged(next.state == "on" ? next.jobs : [])
        case "grill":
            let next = try decoder.decode(Grill.self, from: data)
            grill = next
            // On, but its GPU says nothing: the old numbers must not stay as if they were new.
            if next.state == "on" { note("grill", [next.gpu?.busy, next.gpu?.heat, next.gpu?.watts]) }
        case "history":
            for (name, rows) in try decoder.decode([String: [[Double?]]].self, from: data) {
                let old = rows.compactMap { row in row.first.flatMap { $0 }.map { Reading(at: Date(timeIntervalSince1970: $0), values: Array(row.dropFirst())) } }
                let live = past[name] ?? [], start = live.first?.at ?? .distantFuture
                past[name] = old.filter { $0.at < start } + live
            }
        case "kitchen": kitchen = try decoder.decode(Kitchen.self, from: data)
        case "moves": moves = try decoder.decode(Moves.self, from: data).moves
        case "unsaved": unsaved = try decoder.decode(Unsaved.self, from: data)
        case "tailnet": tailnet = try decoder.decode(Tailnet.self, from: data)
        case "agents": agents = try decoder.decode(Agents.self, from: data)
        case "record": record = try decoder.decode(Record.self, from: data)
        case "trends": trends = try decoder.decode(Trends.self, from: data)
        case "activity": activity = try decoder.decode(Activity.self, from: data)
        case "processes": processes = try decoder.decode(Processes.self, from: data)
        case "space": space = try decoder.decode(Space.self, from: data)
        case "usage": usage = try decoder.decode(Usage.self, from: data)
        case "pr":                                                      // Only a picture gives one this way.
            let next = try decoder.decode(Review.self, from: data)
            reviews[next.url] = next
            reading = next.url
        case "oven":
            var next = try decoder.decode(Elsewhere.self, from: data)
            if next.state != "on", let old = away[part] { (next.agents, next.every, next.runs, next.hours) = (old.agents, old.every, old.runs, old.hours) }
            away[part] = next
        case "sous":
            let next = try decoder.decode(Sous.self, from: data)
            sous = next
            if next.pulls != nil { pullList = next }  // Combined --json snapshots.
        case "pulls":
            let next = try decoder.decode(Sous.self, from: data)
            guard next.pulls != nil else { throw CocoaError(.fileReadUnknown) }
            pullList = next
        default:
            let next = try decoder.decode(Counter.self, from: data)
            counter = next
            note("counter", [next.loadNow, next.ram.map(share)])
        }
        if part == "processes" || part == "activity" || part == "kitchen" {
            let now = Date()
            var history = cpuHistory.filter { now.timeIntervalSince($0.value.last?.at ?? .distantPast) < 600 }
            for job in heavy where job.source == part {
                var series = history[job.id] ?? []
                series.append(Reading(at: now, values: [job.cores]))
                history[job.id] = series.filter { now.timeIntervalSince($0.at) < 600 }
            }
            cpuHistory = history
        }
        heard[part] = data
        read = true
    }

    /// Go to what was asked for. A job opens in front of the page, the rest has a page of its own.
    func show(_ what: Open) {
        switch what {
        case .job: open = what; return
        case .agent(let id):
            if page != .agents { find = ""; host = nil }
            picked = id
            page = .agents
        case .agents: page = .agents
        case .pull(let url): reading = url; page = .pulls
        }
        open = nil
    }

    /// The open and lately merged pull requests, the ones that wait for the user first.
    var pulls: [Sous.Pull] {
        let open = pullList?.pulls ?? []
        return open.filter(\.yours) + open.filter { !$0.yours } + (pullList?.done ?? [])
    }

    /// The pull request the Pulls page shows.
    var shownPull: String? {
        if let reading, pullList?.pulls == nil || pulls.contains(where: { $0.url == reading }) || merging.contains(reading) || mergedHere.contains(reading) { return reading }
        return pulls.first?.url
    }

    @Published private(set) var refreshingPulls = false

    func reloadPulls() {
        if !busy.contains("pulls") { ask("pulls") }
        if let url = shownPull { read(url) }
    }

    /// Read it again when it has new commits or new checks, or has not been read for a while.
    private func refresh(_ url: String?) {
        guard let url, !busy.contains("pr \(url)") else { return }
        let listed = pulls.first { $0.url == url }, known = reviews[url], age = -(readAt[url] ?? .distantPast).timeIntervalSinceNow
        let moved = listed.flatMap { pull in pull.head.map { head in known.map { $0.head != head && !head.isEmpty } ?? false } } ?? false
        let over = known.map { $0.state != "open" } ?? false
        guard unread[url] != nil ? age > 20 : known == nil || moved && age > 5 || !over && age > 90 || listed?.closed ?? 0 > 0 && !over && age > 5 else { return }
        read(url)
    }

    /// Read every pull request that may need a merge before it is clicked, also with the window closed, so it opens at once.
    /// One at a time, and the ones that can be merged first.
    private func readAhead() {
        guard stale("pulls") == nil, !busy.contains(where: { $0.hasPrefix("pr ") }) else { return }
        let next = pulls.first { pull in
            guard pull.closed == 0, !pull.draft, !mergedHere.contains(pull.url) else { return false }
            // It changed, or the last try did not get its newest commit.
            return readAs[pull.url] != pull.standing || reviews[pull.url]?.head != pull.head && -(readAt[pull.url] ?? .distantPast).timeIntervalSinceNow > 60
        }
        if let next { read(next.url, ahead: true) }
    }

    /// `ahead` is a read nobody asked for, so it fails quietly and is tried again when the pull request is opened.
    func read(_ url: String, ahead: Bool = false) {
        let key = "pr \(url)"
        guard busy.insert(key).inserted else { return }
        readAt[url] = Date()
        readAs[url] = pulls.first { $0.url == url }?.standing
        Task {
            let said = await Pass.run("cook-pass", ["pr", url])
            busy.remove(key)
            if said.code == 0, let next = try? JSONDecoder().decode(Review.self, from: said.out) {
                reviews[url] = next
                unread[url] = nil
            } else if !ahead {
                unread[url] = said.error.split(separator: "\n").last.map(String.init) ?? "It could not be read"
            }
        }
    }

    /// The newest reading always shows. Older ones are kept 15 seconds apart.
    private func note(_ name: String, _ values: [Double?]) {
        var rows = past[name] ?? []
        if rows.count > 1, rows[rows.count - 1].at.timeIntervalSince(rows[rows.count - 2].at) < 15 { rows.removeLast() }
        rows.append(Reading(at: Date(), values: values))
        past[name] = rows.filter { $0.at > Date().addingTimeInterval(-7200) }
    }

    func dismiss(_ id: String) {
        if !seen.contains(id) { seen = (seen + [id]).suffix(500) }
        undo = id
        UserDefaults.standard.set(seen, forKey: "seen")
    }

    func reopen(_ id: String) {
        seen.removeAll { $0 == id }
        undo = nil
        UserDefaults.standard.set(seen, forKey: "seen")
    }

    private func jobsChanged(_ next: [Job]) {
        follow(jobs ?? [])
        light?.show(running)
        next.filter(\.active).forEach(fetchPreview)
    }

    // MARK: Time

    /// A finish time holds still between two frames, and a job that stops getting further can be noticed.
    private func follow(_ next: [Job]) {
        for job in next where job.active {
            let mark = "\(job.stage) \(job.label ?? "") \(job.steps ?? []) \(job.guess ? 0 : job.fraction ?? 0)", old = moved[job.id]
            guard old?.mark != mark else { continue }
            // The first change may have been under way for a while, so it does not say how long one takes.
            let gap = old?.seen == true ? max(old?.gap ?? 0, Date().timeIntervalSince(old!.at)) : nil
            moved[job.id] = (mark, Date(), job.left.map { Date().addingTimeInterval($0) }, old != nil, gap)
        }
        moved = moved.filter { id, _ in next.contains { $0.id == id && $0.active } }
    }

    /// Why what is known about a running job may not be true any more, or nil.
    func doubt(_ job: Job) -> String? {
        guard job.active else { return nil }
        if let old = stale(job.machine.map { "\($0)-jobs" } ?? "jobs") { return "Last update \(old) ago" }
        if let machine = job.machine, theirs[machine].map({ $0.state != "on" }) == true { return "\(Say.machine(machine)) stopped answering" }
        // It has to have been asked after the job began: until then it may well have been off.
        guard let grill, grill.state != "on", let at = fresh["grill"]?.timeIntervalSince1970, at > job.ran ?? .infinity else { return nil }
        return "The Grill stopped answering"
    }

    /// Why nobody should trust the finish time any more, or nil. A job can print for ever and still get nowhere.
    func stalled(_ job: Job) -> String? {
        guard job.stage == "running", doubt(job) == nil, let last = moved[job.id] else { return nil }
        let still = Date().timeIntervalSince(last.at)
        if let each = job.each, still > max(120, each * 4) { return "No new frame for \(Say.rough(still))" }
        if job.each == nil, job.fraction != nil {
            let spent = last.at.timeIntervalSince1970 - (job.ran ?? job.started)
            if still > max(300, last.gap.map { $0 * 4 } ?? spent) { return "No progress for \(Say.rough(still))" }
        }
        if let quiet = job.quiet, quiet >= 300 { return "Printed nothing for \(Say.rough(quiet))" }
        return nil
    }

    /// When a job should be done. nil once that moment has clearly passed, because then the estimate was wrong.
    func due(_ job: Job) -> Double? {
        guard job.stage == "running", let left = job.left, doubt(job) == nil, stalled(job) == nil else { return nil }
        if job.guess { return Date().timeIntervalSince1970 + left }
        guard let due = moved[job.id]?.due?.timeIntervalSince1970 else { return nil }
        let now = Date().timeIntervalSince1970
        return now > due + max(45, (job.each ?? 0) * 2) ? nil : max(due, now)
    }

    /// It said when it would be done, and that was a while ago.
    func late(_ job: Job) -> Bool { job.stage == "running" && job.left != nil && due(job) == nil && doubt(job) == nil && stalled(job) == nil }

    /// "Done about 12:52 PM". Only the job's own progress makes it that sure.
    func ready(_ job: Job) -> String? {
        if let doubt = doubt(job) { return doubt }
        guard let due = due(job) else { return late(job) ? "Later than expected" : nil }
        return (job.guess ? "Maybe done " : "Done ") + (due - Date().timeIntervalSince1970 < 60 ? "in about a minute" : "about \(Say.clock(due))")
    }

    /// When the Grill is free again. The files of a job have to come back first, and only an earlier run says how long that takes.
    func release(_ job: Job) -> (at: Double, word: String)? { due(job).map { ($0 + (job.back ?? 0), job.guess ? "maybe about" : job.back == nil ? "after" : "about") } }

    /// When a waiting job should start: "Starts about 12:37 PM", or as much of that as is known.
    func turn(_ job: Job) -> String {
        guard let place = waiting.firstIndex(where: { $0.id == job.id }) else { return "" }
        // Each machine keeps its own line, so which of two goes first is not known.
        if Set(waiting.map(\.machine)).count > 1 { return "Starts when the Grill is free" }
        guard let first = running.first else { return place == 0 ? "Starts when the Grill is free" : "Starts after \(waiting[place - 1].name)" }
        let before = waiting[..<place].map(\.usual)
        if let free = release(first), !before.contains(where: { $0 == nil }) {
            return "Starts \(free.word) \(Say.clock(free.at + before.compactMap { $0 }.reduce(0, +)))"
        }
        return place > 0 ? "Starts after \(waiting[place - 1].name)" : first.stage == "returning" ? "Starts once the files are back" : "Starts after \(first.name)"
    }

    @Published var historyMinutes = 60
    var clock: Span {
        let now = Date()
        return Span(from: now.addingTimeInterval(-60 * Double(historyMinutes)), to: now)
    }

    // MARK: How things are

    /// Seconds after which an answer is too old to go by. Each is a few times longer than The Pass waits between two looks.
    private static let lasts = ["jobs": 30.0, "moves": 20, "activity": 35, "processes": 15, "grill": 100, "kitchen": 90, "counter": 150, "tailnet": 450, "agents": 90, "oven": 400, "oven-jobs": 90,
                                "record": 1500, "trends": 400, "pulls": 65, "sous": 1000, "unsaved": 1500]

    /// How old an answer is, once it is too old or a newer one could not be had.
    func stale(_ part: String) -> String? {
        guard let at = fresh[part] else { return nil }
        let age = Date().timeIntervalSince(at)
        return age > Self.lasts[part] ?? .infinity || troubles[part] != nil && age > 12 ? Say.rough(age) : nil
    }

    /// Whether the Grill would take a job now, in a few words.
    var opening: (say: String, color: Color) {
        guard let grill else { return (troubles["grill"] == nil ? "Checking" : "Can't tell", Ink.soft) }
        if let old = stale("grill") { return ("Can't tell, last answer \(old) ago", Ink.look) }
        if let job = running.first {
            if let old = stale("jobs") { return ("Can't tell, last job update \(old) ago", Ink.look) }
            if doubt(job) != nil { return ("Stopped answering during a job", Ink.look) }
            if let free = release(job) { return (free.word == "after" ? "Busy until \(Say.clock(free.at)) or later" : "Busy until \(free.word) \(Say.clock(free.at))", Ink.work) }
            return ("Busy with this job", Ink.work)
        }
        switch grill.state {
        case "off": return ("Offline", Ink.soft)
        case "on": break
        default: return ("Not answering", Ink.look)
        }
        switch grill.why {
        case "reserved": return ("Reserved by another job", Ink.work)
        case "game": return ("Maybe running a game", Ink.look)
        case "apps": return ("Busy with \(stranger?.capitalized ?? "another program")", Ink.work)
        default: return grill.free == true ? ("Available now", Ink.good) : ("Can't tell", Ink.look)
        }
    }

    static let parts = ["jobs": "Jobs", "moves": "Pantry transfers", "activity": "Remote CPU usage", "grill": "The Grill", "kitchen": "The Kitchen", "counter": "This Mac", "tailnet": "Tailscale", "agents": "T3 Code", "sous": "AI limits", "pulls": "Pull requests",
                        "record": "Agent history", "trends": "The Kitchen's past", "oven": "Oven's threads", "oven-jobs": "Oven's jobs",
                        "unsaved": "Unsaved work", "history": "The graphs' past", "processes": "What runs on this Mac", "space": "What fills the disk", "usage": "A month of AI use"]

    /// Everything that has no answer it can go by, so nobody takes silence for good news. The Grill may sleep, but it may not be silent.
    var unknown: [String] {
        let whole = [("jobs", jobs == nil), ("grill", grill == nil || grill?.state == "silent"), ("counter", counter == nil), ("agents", agents?.working == nil),
                     ("sous", sous == nil), ("pulls", pullList == nil), ("kitchen", kitchen == nil), ("tailnet", tailnet == nil), ("unsaved", unsaved == nil)]
        // A Kitchen that is not set up has nothing to say, however long ago that was.
        var out = whole.filter { $0.1 || stale($0.0) != nil && !($0.0 == "kitchen" && kitchen?.state == "unset") }.compactMap { Self.parts[$0.0] }
        if let grill, grill.state == "on", stale("grill") == nil {
            if grill.gpu == nil { out.append("the Grill's GPU") } else if grill.free == nil { out.append("whether the Grill is free") }
        }
        // One that is offline says so where the agents are. One that is on and says nothing is not known.
        for name in Self.machines where away[name].map({ $0.state == "silent" }) ?? true || stale(name) != nil { out.append("\(Say.machine(name))'s threads") }
        for name in Self.machines where theirs[name].map({ $0.state == "silent" }) ?? true || stale("\(name)-jobs") != nil { out.append("\(Say.machine(name))'s jobs") }
        if let sous, stale("sous") == nil {
            if sous.limits == nil { out.append("AI limits") } else if sous.why != nil { out.append("some AI limits") }
            for who in Set((sous.limits ?? []).filter { $0.percent == nil }.map(\.who)).sorted() { out.append("\(who)'s limit") }
        }
        return out
    }

    /// Failed jobs nobody has dismissed, and that the very same job did not make good later.
    var failures: [Job] {
        over.filter { job in
            job.bad && !seen.contains(job.id) && !over.contains { $0.stage == "done" && $0.same != nil && $0.same == job.same && $0.machine == job.machine && $0.folder == job.folder && ($0.ended ?? 0) > (job.ended ?? 0) }
        }
    }

    /// The first run of the same command that worked after this one failed, one with the same name if there is any. Its scripts were changed in between.
    func later(_ job: Job) -> Job? {
        let some = over.filter { $0.stage == "done" && $0.machine == job.machine && $0.folder == job.folder && $0.command == job.command && ($0.ended ?? 0) > (job.ended ?? 0) }
        return some.last { $0.name == job.name } ?? some.last
    }

    /// Whether that was a retry. The same command can make something else, and then its sender gives it another name.
    func retried(_ job: Job) -> Bool { later(job)?.name == job.name }

    /// What to say about that later run.
    func after(_ job: Job) -> String? {
        later(job).map { later in
            let when = "\(Say.span((later.ended ?? 0) - (job.ended ?? 0))) later"
            return later.name == job.name ? "It worked on a retry \(when), with changed scripts" : "Not retried. The same command worked \(when) for something else: \(later.name)"
        }
    }

    var unfixed: [Job] { failures.filter { !retried($0) } }

    /// Whether every reading of the last minutes was at least this high.
    private func held(_ machine: String, _ index: Int, _ least: Double, minutes: Double) -> Bool {
        // A reading here and there does not make it lasting. How far apart two may be depends on how often The Pass looks.
        let gap = !visible ? 135.0 : machine == "grill" && gaming ? 75 : 45, start = Date().addingTimeInterval(-minutes * 60)
        let rows = (past[machine] ?? []).filter { $0.at > start.addingTimeInterval(-gap) }
        guard rows.count > 2, rows[0].at <= start, zip(rows, rows.dropFirst()).allSatisfy({ $1.at.timeIntervalSince($0.at) <= gap }) else { return false }
        return rows.allSatisfy { $0.values.count > index && ($0.values[index] ?? 0) >= least }
    }

    static let full = 0.88, hot = 84.0

    /// What agents left for the user, until that is marked as done. Once the user wrote in that thread it may be settled, so then it only shows with the agents.
    var owed: [Agents.Left] { left.filter { !$0.answered } }
    var left: [Agents.Left] { (all?.owed ?? []).filter { !seen.contains($0.id) } }

    /// More processes wanted a core than this Mac has, the whole time.
    var strained: Bool { stale("counter") == nil && (counter.map { held("counter", 0, $0.cores, minutes: 5) } ?? false) }

    /// What is wrong with a machine, worst first. Its plate, its processor and the list of what needs the user all go by this.
    func health(_ machine: String) -> [Matter] {
        var out: [Matter] = []
        switch machine {
        case "grill":
            guard let grill, grill.state == "on", stale("grill") == nil else { return [] }
            if held("grill", 1, Self.hot, minutes: 3) {
                out.append(Matter(id: "grill heat", title: "The Grill is running hot", note: "Its GPU has been at \(Int(Self.hot))°C or more for 3 minutes", rank: .problem, short: "Running hot"))
            }
            if let disk = grill.disk, share(disk) >= Self.full {
                out.append(Matter(id: "grill disk", title: "Low disk space on the Grill", note: "\(Say.free(disk)). To delete a folder's copy there, run cook grill clean in it", rank: .room, short: "Low disk space"))
            }
        case "counter":
            guard let counter, stale("counter") == nil else { return [] }
            if let battery = counter.battery, !battery.plugged, battery.percent <= 20 {
                out.append(Matter(id: "battery", title: "Low battery on this Mac", note: "\(Int(battery.percent))%" + (battery.left.map { ", \(Say.uptime($0)) left" } ?? ""), rank: .problem, short: "Low battery"))
            }
            if held("counter", 1, 0.92, minutes: 5) {
                out.append(Matter(id: "memory", title: "Low memory on this Mac", note: "Over 92% has been in use for 5 minutes", rank: .problem,
                                  go: .link(URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app")), short: "Low memory"))
            }
            if let backup = counter.backup, backup.overdue {
                let why = backup.error?.split(separator: "\n").first.map { ". \($0)" } ?? ""
                out.append(Matter(id: "mac backup", title: "This Mac's backup is overdue", note: "Last one: \(backup.age)\(why). Run cook backup to see", rank: .problem, short: "Backup overdue"))
            }
            if let behind = counter.behind, !behind.isEmpty {
                out.append(Matter(id: "update", title: "CookOS is not up to date everywhere", note: "\(behind.joined(separator: ". ")). Run cook update to see", rank: .problem, short: "Update failed"))
            }
            if counter.disk.short {
                out.append(Matter(id: "disk", title: "Low disk space on this Mac", note: "\(Say.roomy(counter.disk.free)) of \(Say.roomy(counter.disk.total)) free", rank: .room,
                                  go: .link(URL(string: "x-apple.systempreferences:com.apple.settings.Storage")!), short: "Low disk space"))
            }
        case "tailnet":
            out = tailnetMatters()
        case "kitchen":
            guard let kitchen else { return [] }
            let go = kitchen.link.flatMap(URL.init).map(Matter.Go.link) ?? .none
            if ["off", "silent"].contains(kitchen.state) { return [Matter(id: "kitchen", title: "The Kitchen is not answering", note: kitchen.note ?? "It should always be on", rank: .failure, go: go, short: "Not answering")] }
            for node in kitchen.nodes ?? [] where !node.on {
                out.append(Matter(id: "node \(node.name)", title: "The Kitchen's host is offline", note: "Proxmox lists \(node.name) as offline", rank: .failure, go: go, short: "Host offline"))
            }
            for guest in kitchen.guests ?? [] where guest.state != "running" && guest.parked != true {
                out.append(Matter(id: "guest \(guest.id)", title: "\(Say.machine(guest.name)) is \(guest.state)", note: "A machine on the Kitchen", rank: .failure, go: go, short: "\(Say.machine(guest.name)) is \(guest.state)"))
            }
            for task in kitchen.tasks ?? [] where task.state == "failed" {
                out.append(Matter(id: task.id, title: "\(task.name) failed", note: "\(Say.moment(task.ended ?? task.started)). \(task.note.prefix(1).uppercased() + task.note.dropFirst())", rank: .failure, go: go, short: "\(task.name) failed"))
            }
            for task in kitchen.tasks ?? [] where task.state == "warned" {
                out.append(Matter(id: task.id, title: "\(task.name) had warnings", note: "\(Say.moment(task.ended ?? task.started)). It finished, but look at what it says in Proxmox", rank: .problem, go: go, short: "\(task.name) had warnings"))
            }
            let unseen = (kitchen.guests ?? []).filter { $0.backup == nil }
            if !unseen.isEmpty {
                out.append(Matter(id: "unseen backups", title: "No backup seen of \(unseen.map { Say.machine($0.name) }.joined(separator: ", "))", note: "Maybe there is one: Proxmox does not name the machines in a backup of several at once", rank: .room, go: go, short: "Backup not seen"))
            }
            let late = (kitchen.guests ?? []).filter { $0.overdue }
            if !late.isEmpty {
                out.append(Matter(id: "backups", title: late.count == 1 ? "\(Say.machine(late[0].name)) has no recent backup" : "\(late.count) machines have no recent backup",
                                  note: late.map { "\(Say.machine($0.name)): \($0.backup.map { "\(Say.rough(Date().timeIntervalSince1970 - $0)) ago" } ?? "none seen")" }.joined(separator: ", "), rank: .problem, go: go, short: "Backup overdue"))
            }
            for guest in kitchen.guests ?? [] where guest.offsite?.overdue == true {
                out.append(Matter(id: "offsite \(guest.id)", title: "\(Say.machine(guest.name))'s off-site copy is overdue",
                                  note: "Last one: \(guest.offsite!.age). On \(Say.machine(guest.name)), run journalctl --user -u cook-offsite to see why", rank: .problem, go: go, short: "Off-site overdue"))
            }
            for guest in kitchen.guests ?? [] {
                for volume in guest.volumes ?? [] where share(volume.disk) >= Self.full {
                    let name = Say.machine(guest.name)
                    out.append(Matter(id: "volume \(guest.id) \(volume.at)", title: "\(name)'s disk is \(Say.percent(share(volume.disk))) full",
                                      note: "\(Say.free(volume.disk)) on \(volume.at), inside the VM", rank: .room, go: go, short: "\(name)'s disk is nearly full"))
                }
            }
            for disk in kitchen.disks ?? [] where disk.failing {
                out.append(Matter(id: "drive \(disk.name)", title: "A disk in the Kitchen is failing", note: "\(disk.model) (\(disk.name)) says \(disk.health). Copy what is only on it", rank: .failure, go: go, short: "A disk is failing"))
            }
            for store in kitchen.stores ?? [] where share(store.disk) >= Self.full {
                out.append(Matter(id: "store \(store.name)", title: "\(store.name) is \(Say.percent(share(store.disk))) full", note: "Storage on the Kitchen", rank: .room, go: go, short: "\(store.name) is nearly full"))
            }
        default: break
        }
        return out.enumerated().sorted { ($0.element.rank.rawValue, $0.offset) < ($1.element.rank.rawValue, $1.offset) }.map(\.element)
    }

    /// Everything that needs the user, worst first.
    var matters: [Matter] {
        var all: [Matter] = []
        let every = self.all
        for thread in every?.working ?? [] where thread.asks {
            all.append(Matter(id: thread.id, title: thread.title, note: thread.question?.isEmpty == false ? "Asks: \(thread.question!)" : "Waits for your answer", rank: .question, go: .agent(thread.id)))
        }
        for job in unfixed {
            all.append(Matter(id: job.id, title: job.unsure ? "\(job.name): no word of its end" : "\(job.name) failed", note: "\(job.machine.map { "On \(Say.machine($0)), " } ?? "")\(Say.moment(job.ended ?? job.started)). \(Say.ending(job))" + (after(job).map { ". \($0)" } ?? ""), rank: .failure, go: .job(job.id), dismiss: true))
        }
        for thread in every?.unread ?? [] where thread.failed {
            all.append(Matter(id: thread.id, title: "\(thread.title) stopped", note: "\(Say.moment(thread.at)). \(thread.why?.isEmpty == false ? thread.why! : "This agent ended with an error")", rank: .failure, go: .agent(thread.id)))
        }
        for one in owed { all.append(Matter(id: one.id, title: one.text, note: "Left by \(one.title)", rank: .left, go: .agent(one.thread))) }
        for move in moves ?? [] where move.stage == "failed" && !seen.contains(move.id) {
            all.append(Matter(id: move.id, title: "\(move.name) transfer failed", note: move.note ?? "It stopped before it finished", rank: .failure, go: .page(.kitchen), dismiss: true))
        }
        for machine in ["kitchen", "grill", "counter", "tailnet"] { all += health(machine) }
        for pull in pullList?.pulls ?? [] where !mergedHere.contains(pull.url) {
            let yours = pull.yours, failed = unmerged[pull.url]
            guard pull.needs?.isEmpty == false || yours || failed != nil else { continue }
            let note = failed.map { "Not merged: \($0)" } ?? (yours ? pull.state ?? "Review changes" : pull.needs ?? "")
            var matter = Matter(id: pull.url, title: pull.title, note: "\(note). \(pull.repo) #\(pull.number)", rank: yours && failed == nil ? .ready : .problem, go: .pull(pull.url))
            if pull.can == true { matter.pull = pull }
            all.append(matter)
        }
        if let refused { all.append(Matter(id: "refused", title: "That job was not stopped", note: refused, rank: .problem)) }
        for (part, why) in troubles.sorted(by: { $0.key < $1.key }) {
            all.append(Matter(id: "trouble \(part)", title: "\(Self.parts[part] ?? part) could not be checked", note: (stale(part).map { "Last answer \($0) ago. " } ?? "") + why, rank: .problem))
        }
        // One line for each agent provider, however many of its limits are low.
        let low = (sous?.limits ?? []).filter(\.low)
        for who in low.map(\.who).reduce(into: [String](), { if !$0.contains($1) { $0.append($1) } }) {
            let its = low.filter { $0.who == who }.sorted { ($0.percent ?? 0) > ($1.percent ?? 0) }, note = its.map(\.brief).joined(separator: "; ")
            all.append(Matter(id: "limit \(who)", title: its[0].left == 0 ? "\(who) is used up" : "\(who) is running low", note: note.prefix(1).uppercased() + note.dropFirst(), rank: .room, go: .link(Pass.usage)))
        }
        for job in failures.filter(retried) {
            all.append(Matter(id: job.id, title: "\(job.name) failed, then worked", note: "\(Say.moment(job.ended ?? job.started)). \(after(job) ?? ""). \(Say.ending(job))", rank: .room, go: .job(job.id), dismiss: true))
        }
        return all.enumerated().sorted { ($0.element.rank.rawValue, $0.offset) < ($1.element.rank.rawValue, $1.offset) }.map(\.element)
    }

    /// The whole rack in one line: a decision first, then the Grill, then the agents.
    var headline: String {
        guard jobs != nil else { return "Checking the machines" }
        var said: [String] = []
        let all = matters, asks = all.filter { $0.rank == .question }.count, bad = all.filter { $0.rank == .failure }
        let transfers = (moves ?? []).filter { $0.ended == nil }
        if stale("moves") == nil, let first = transfers.first {
            said.append(transfers.count > 1 ? "\(transfers.count) Pantry transfers" : first.incoming == true ? "Restoring \(first.name) from Pantry" : "Sending \(first.name) to Pantry")
        }
        if asks > 0 { said.append(asks == 1 ? "1 agent needs your answer" : "\(asks) agents need your answer") }
        if bad.count == 1 { said.append(failures.contains { $0.id == bad[0].id } ? "1 job failed" : bad[0].title) } else if bad.count > 1 { said.append("\(bad.count) things failed") }
        if !owed.isEmpty { said.append(owed.count == 1 ? "1 thing left for you" : "\(owed.count) things left for you") }
        if let job = running.first {
            let doing = Say.doing(job).lowercased()
            said.append(doubt(job) != nil ? "\(doing), but \(doubt(job)!.prefix(1).lowercased() + doubt(job)!.dropFirst())" : stalled(job) != nil ? "\(doing), no recent progress" : late(job) ? "\(doing), later than expected" : due(job).map { "\(doing) until \(job.guess ? "maybe" : "about") \(Say.clock($0))" } ?? doing)
        } else if let grill, stale("grill") == nil {
            let now = opening.say
            said.append(grill.free == true ? "the Grill is available" : grill.state == "off" ? "the Grill is offline" : "the Grill: \(now.prefix(1).lowercased() + now.dropFirst())")
        }
        let busy = self.all?.working?.filter(\.active).count ?? 0
        if busy > 0, said.count < 4 { said.append("\(busy) agent\(busy == 1 ? "" : "s") working") }
        if said.count < 3, let first = health("counter").first ?? health("grill").first ?? health("tailnet").first { said.append(first.title.prefix(1).lowercased() + first.title.dropFirst()) }
        let line = said.prefix(3).joined(separator: "  ·  ")
        return line.prefix(1).uppercased() + line.dropFirst()
    }

    /// The Grill makes a small copy of each new frame. Only while someone is looking.
    private func fetchPreview(_ job: Job) {
        guard let image = job.image, shown[job.id] != image, visible, !busy.contains(job.id) else { return }
        busy.insert(job.id)
        Task {
            let said = await Pass.run("cook-pass", ["preview", job.id])
            if said.code == 0 { shown[job.id] = image }
            // A frame that cannot be read is tried again, but not every two seconds.
            try? await Task.sleep(for: .seconds(said.code == 0 ? 3 : 20))
            busy.remove(job.id)
        }
    }

    private func announce(from old: [Job]?, to new: [Job]) {
        guard Bundle.main.bundleIdentifier != nil, let old else { return }      // The first answer is old news.
        let center = UNUserNotificationCenter.current()
        if new.contains(where: \.active), !old.contains(where: \.active) {
            center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
        }
        // A short job can start and end between two looks, so this goes by what had not ended before.
        let before = Set(old.filter(\.over).map(\.id))
        for job in new where job.over && job.stage != "stopped" && !before.contains(job.id) {
            let note = UNMutableNotificationContent()
            note.title = job.stage == "done" ? "\(job.name) is done" : "\(job.name) failed"
            note.body = job.stage == "done" ? "\(Say.files(job)), took \(Say.took(job))" : Say.ending(job)
            note.sound = .default
            note.categoryIdentifier = job.result == nil || job.machine != nil ? "" : "result"
            center.add(UNNotificationRequest(identifier: job.id, content: note, trigger: nil))
        }
    }

    func wake() {
        waking = true
        wakeNote = nil
        Task {
            let said = await Pass.run("cook-wake", ["grill"])
            waking = false
            wakeNote = said.code == 0 ? nil : said.error
            asked["grill"] = nil
        }
    }

    /// Approve a pull request if it waits for that, and merge it, as it was when last looked at.
    func merge(_ pull: Sous.Pull) {
        guard pull.yours, let head = pull.head, !merging.contains(pull.url), !mergedHere.contains(pull.url) else { return }
        merging.insert(pull.url)
        unmerged[pull.url] = nil
        if page == .pulls { reading = pull.url }        // It stays in view once it moves down the list.
        Task {
            let said = await Pass.run("cook-pass", ["merge", pull.url, head])
            merging.remove(pull.url)
            if said.code == 0 { mergedHere.insert(pull.url) }
            else { unmerged[pull.url] = said.error.split(separator: "\n").last.map(String.init) ?? "It did not work" }
            asked["pulls"] = nil
            readAt[pull.url] = nil
        }
    }

    /// End a running job, or take a waiting one out of the line. One that starts at that very moment goes on.
    func stop(_ job: Job) {
        Task {
            let said = await Pass.run("cook-pass", [job.waiting ? "leave" : "stop", job.id])
            asked[job.machine.map { "\($0)-jobs" } ?? "jobs"] = nil
            guard said.code != 0 else { return }
            refused = said.error
            try? await Task.sleep(for: .seconds(60))
            refused = nil
        }
    }
}

/// Numbers and moments in words.
enum Say {
    /// One argument the way a shell needs it.
    static func quoted(_ text: String) -> String {
        text.range(of: #"^[\w@%+=:,./-]+$"#, options: .regularExpression) != nil ? text : "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    /// Which frame a picture is of, from its name.
    static func frame(_ name: String?) -> String? {
        guard let name, !name.isEmpty else { return nil }
        guard let digits = name.range(of: #"\d{2,}(?=\.\w+$)"#, options: .regularExpression), let number = Int(name[digits]) else { return name }
        return "Frame \(number)"
    }

    static func time(_ seconds: Double) -> String { Date(timeIntervalSince1970: seconds).formatted(date: .omitted, time: .shortened) }

    static func moment(_ seconds: Double) -> String {
        let date = Date(timeIntervalSince1970: seconds)
        return Calendar.current.isDateInToday(date) ? time(seconds) : date.formatted(.dateTime.month(.abbreviated).day())
    }

    /// The same inside a sentence: "at 1:26 AM", "on Dec 22".
    static func when(_ seconds: Double) -> String {
        (Calendar.current.isDateInToday(Date(timeIntervalSince1970: seconds)) ? "at " : "on ") + moment(seconds)
    }

    static func span(_ seconds: Double) -> String {
        let s = Int(max(0, seconds).rounded())
        if s < 60 { return "\(s) s" }
        if s < 3600 { return "\(s / 60) min" + (s < 600 && s % 60 > 0 ? " \(s % 60) s" : "") }
        if s < 86400 { return "\(s / 3600) h" + (s % 3600 >= 60 ? " \(s % 3600 / 60) min" : "") }
        return s < 172800 ? "1 day" : "\(s / 86400) days"
    }

    /// `uptime` says "2:02", "2 hrs" or "3 days, 4:05".
    static func uptime(_ text: String) -> String {
        text.replacingOccurrences(of: #"(\d+):0?(\d+)"#, with: "$1 h $2 min", options: .regularExpression)
            .replacingOccurrences(of: #" hrs?$"#, with: " h", options: .regularExpression)
            .replacingOccurrences(of: " mins", with: " min")
    }

    /// The machines of CookOS are names, so they start with a capital. Anything else keeps the name it has.
    static func machine(_ name: String) -> String { ["grill", "kitchen", "stove", "oven", "pantry"].contains(name.lowercased()) ? name.capitalized : name }

    /// A date that may be far off: "Apr 30, 2027".
    static func day(_ seconds: Double) -> String { Date(timeIntervalSince1970: seconds).formatted(.dateTime.month(.abbreviated).day().year()) }

    /// "3 min", "2 h": for how long ago something was.
    static func rough(_ seconds: Double) -> String { seconds < 60 ? span(seconds) : span((seconds / 60).rounded(.down) * 60) }

    /// How long an agent has done nothing at all.
    static func quiet(_ thread: Agents.Thread) -> Double? { thread.active ? thread.moved.map { Date().timeIntervalSince1970 - $0 } : nil }

    static func agent(_ thread: Agents.Thread) -> String {
        let now = Date().timeIntervalSince1970
        if thread.state == "starting" { return "Starting" }
        if thread.state == "waiting" { return "Waiting" }
        if thread.state == "queued" { return "Queued" }
        if let quiet = quiet(thread), quiet > 180 { return "Quiet for \(rough(quiet))" }
        return "Working \(rough(max(60, now - thread.at)))"
    }

    /// Where a thread is: the Mac goes by its name in The Pass.
    static func host(_ machine: String?) -> String { machine.map(Say.machine) ?? "Counter" }

    /// How a finished thread ended, in a word.
    static func finish(_ thread: Agents.Thread) -> String {
        thread.failed ? "Failed" : ["stopped": "Stopped", "interrupted": "Interrupted", "not started": "Not started"][thread.end ?? ""] ?? "Finished"
    }

    /// "1.2B", "540M", "12K".
    static func tokens(_ count: Double) -> String {
        for (size, unit) in [(1e9, "B"), (1e6, "M"), (1e3, "K")] where count >= size {
            return (count / size).formatted(.number.precision(.fractionLength(count / size < 10 ? 1 : 0))) + unit
        }
        return "\(Int(count))"
    }

    /// Bytes a second.
    static func rate(_ bytes: Double) -> String { Int64(bytes).formatted(.byteCount(style: .decimal)) + "/s" }

    static func doing(_ job: Job) -> String {
        switch job.stage {
        case "sending": return "Sending files"
        case "returning": return "Bringing files back"
        default: return ["render": "Rendering", "video": "Exporting video"][job.kind] ?? (job.curve == nil && job.loss == nil ? "Running a job" : "Training")
        }
    }

    /// A time to come: "11:28 AM", or "Thu 2:10 AM" when that is not today.
    static func clock(_ seconds: Double) -> String {
        let date = Date(timeIntervalSince1970: seconds)
        return (Calendar.current.isDateInToday(date) ? "" : date.formatted(.dateTime.weekday(.abbreviated)) + " ") + time(seconds)
    }

    /// How far a render is. The frames of a test are often far apart, so their number is not how many there are.
    static func label(_ job: Job) -> String {
        guard job.kind == "render", let steps = job.steps, steps.count == 2, let label = job.label else { return job.label ?? "" }
        let newest = frame(job.image).flatMap { Int($0.replacingOccurrences(of: "Frame ", with: "")) }
        return label + " saved" + (newest.map { abs($0 - steps[0]) < 2 ? "" : ", newest is \($0)" } ?? "")
    }

    static func files(_ job: Job) -> String {
        let count = job.count ?? 0
        if let made = job.made, !made.isEmpty { return made + (job.others.map { $0 > 0 ? " and \($0) more" : "" } ?? "") }
        return count == 0 ? "No new files" : count == 1 ? "1 file came back" : "\(count) files came back"
    }

    static func usual(_ job: Job) -> String { job.usual.map { "Took \(span($0)) last time" } ?? "No idea yet how long it takes" }

    static func took(_ job: Job) -> String { job.ended.map { span($0 - (job.ran ?? job.started)) } ?? "" }

    /// The program that does the work, for a line like "Blender on the Grill".
    static func program(_ job: Job) -> String {
        let tool = job.command.first?.split(whereSeparator: { $0 == "/" || $0 == "\\" }).last.map(String.init) ?? ""
        return job.kind == "render" ? "Blender" : job.kind == "video" ? "Video export" : tool.hasPrefix("py") || tool == "uv" ? "Python" : tool.contains(".") || tool == "cmd" ? "A script" : tool
    }

    static func ending(_ job: Job) -> String {
        let took = Say.took(job)
        switch job.stage {
        case "done": return "Done in \(took)"
        case "stopped": return "Stopped after \(took)"
        case "lost": return "Lost. This Mac ended the connection"
        default:
            let why = job.why
            if job.during == "sending" { return "Not started. \(why)" }
            if job.unsure { return "Its files are here, but the Grill did not say how it ended" }
            if job.during == "returning" { return why.isEmpty ? "It ran, but its files did not come back" : why }
            return why.isEmpty ? "It stopped with code \(job.code ?? 1) and did not say why" : why
        }
    }

    @MainActor static func brief(_ job: Job) -> String {
        [job.name, stage(job), PassModel.shared.stalled(job) ?? PassModel.shared.ready(job)].compactMap { $0 }.joined(separator: ", ")
    }

    /// A time to come with its day: "Sat, Dec 26 at 2:10 AM".
    static func away(_ seconds: Double) -> String { Date(timeIntervalSince1970: seconds).formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().hour().minute()) }

    static func reset(_ seconds: Double) -> String? {
        let date = Date(timeIntervalSince1970: seconds), away = date.timeIntervalSinceNow
        if away <= 0 { return nil }
        if away < 86_400 { return clock(seconds) }
        return (away < 6 * 86_400 ? date.formatted(.dateTime.weekday(.abbreviated)) : date.formatted(.dateTime.month(.abbreviated).day()))
    }

    static func stage(_ job: Job) -> String {
        switch job.stage {
        case "sending": return "Sending files"
        case "returning": return "Bringing files back"
        case "waiting": return "Waiting for the Grill"
        default: return job.label ?? "Running"
        }
    }

    /// Sizes the way df writes them: "41G".
    static func roomy(_ size: String) -> String {
        size.replacingOccurrences(of: "G", with: " GB").replacingOccurrences(of: "T", with: " TB")
    }
    static func gigabytes(_ size: String) -> Double? {
        guard let unit = size.first(where: \.isLetter), let scale = ["M": 0.001, "G": 1, "T": 1000][String(unit)] else { return nil }
        return Double(size.prefix { !$0.isLetter }).map { $0 * scale }
    }

    /// Memory counts in 1,024s and disks in 1,000s, the way each is sold.
    static func memory(_ pair: [Double]) -> String { of(pair, 1_073_741_824) }
    static func disk(_ pair: [Double]) -> String { of(pair, 1_000_000_000) }
    static func free(_ pair: [Double]) -> String { "\(Int(max(0, pair[1] - pair[0]) / 1_000_000_000).formatted()) GB free" }
    private static func of(_ pair: [Double], _ unit: Double) -> String {
        let used = pair[0] / unit, total = pair[1] / unit
        return "\(used.formatted(.number.precision(.fractionLength(used < 10 ? 1 : 0)))) of \(total.formatted(.number.precision(.fractionLength(0)))) GB"
    }

    static func cores(_ value: Double) -> String {
        if value > 0 && value < 0.01 { return "<0.01 cores" }
        return value == 1 ? "1 core" : "\(value.formatted(.number.precision(.fractionLength(0...2)))) cores"
    }

    static func percent(_ part: Double) -> String { "\(Int((part * 100).rounded()))%" }
    /// How far a job is. Always rounded down, so 411 of 412 frames is not yet 100%. The little extra keeps 0.29 from showing as 28%.
    static func done(_ part: Double) -> String { "\(Int((part * 100 + 1e-9).rounded(.down)))%" }
}
