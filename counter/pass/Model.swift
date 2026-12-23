import AppKit
import SwiftUI
import UserNotifications

// What bin/cook-pass prints, part by part.

struct Job: Decodable, Identifiable, Equatable {
    let id, name, folder, stage, kind: String
    let command: [String]
    let started: Double
    var ran, ended, fraction, left: Double?
    var code, count: Int?
    var label, detail, last, error, image, preview: String?

    var active: Bool { ["sending", "running", "returning"].contains(stage) }
    var bad: Bool { stage == "failed" || stage == "lost" }
    var log: URL { Pass.jobs.appendingPathComponent("\(id).log") }
    var line: String { command.map { $0.contains(" ") ? "\"\($0)\"" : $0 }.joined(separator: " ") }
}

struct Jobs: Decodable { let jobs: [Job] }

struct GPU: Decodable {
    let name: String
    let memory: [Double]
    let busy: Double
    let free: Bool
    var heat, watts, limit, fan: Double?
}

struct Grill: Decodable {
    let state: String
    var note: String?
    var gpu: GPU?
    var apps: [String]?
    var left: Double?
    var cpu, up: Double?
    var memory, disk: [Double]?
}

struct Kitchen: Decodable {
    struct Node: Decodable { let name: String; let on: Bool; let cpu, cores: Double; let memory: [Double]; let up: Double }
    struct Guest: Decodable, Identifiable {
        let id: Int
        let name, state: String
        let cpu, cores, disk, up: Double
        let memory: [Double]
    }
    struct Store: Decodable { let name: String; let disk: [Double] }
    struct Task: Decodable, Identifiable { let id, name, state, note: String; let started: Double }
    let state: String
    var note: String?
    var nodes: [Node]?
    var guests: [Guest]?
    var stores: [Store]?
    var tasks: [Task]?
    var backup: Double?
}

struct Counter: Decodable {
    struct Disk: Decodable { let free, total: String; let used_percent: Double }
    struct Peer: Decodable, Identifiable { let name, os, state: String; let online, sometimes_on: Bool; var id: String { name } }
    struct Session: Decodable, Identifiable { let name: String; let windows: Int; let attached: Bool; var id: String { name } }
    struct Battery: Decodable { let percent: Double; let plugged: Bool; var left: String? }
    let cores: Double
    var battery: Battery?
    let load, uptime, memory: String
    let disk: Disk
    let tailscale: [Peer]
    let tmux: [Session]

    var memoryFree: Double? { memory.split(separator: "%").first.flatMap { Double($0) } }
    var loadNow: Double? { load.split(whereSeparator: { $0 == " " || $0 == "," }).first.flatMap { Double($0) } }
}

/// Work that exists only on this Mac.
struct Unsaved: Decodable {
    struct Item: Decodable, Identifiable { let name, path, state: String; var id: String { path } }
    let items: [Item]
}

struct Sous: Decodable {
    struct Limit: Decodable, Identifiable { let id, who, window: String; let percent: Double; var resets: Double?; let exact: Bool }
    struct Pull: Decodable, Identifiable { let repo, title, url: String; let number: Int; let draft: Bool; var id: String { url } }
    var limits: [Limit]?
    var pulls: [Pull]?
}

struct Sample: Identifiable {
    let at: Date
    let busy: Double
    var id: Date { at }
}

enum Pass {
    static let jobs = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/state/cookos/jobs")
    static let window = "pass"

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
    @Published var jobs: [Job]?
    @Published var grill: Grill?
    @Published var kitchen: Kitchen?
    @Published var counter: Counter?
    @Published var unsaved: Unsaved?
    @Published var sous: Sous?
    @Published var history: [Sample] = []
    @Published var waking = false
    @Published var wakeNote: String?
    @Published var trouble: String?

    private var asked: [String: Date] = [:]
    private var busy: Set<String> = []
    private var heard: [String: Data] = [:]
    private var shown: [String: String] = [:]
    private var timer: Timer?
    private var flame: Flame?

    var running: [Job] { (jobs ?? []).filter(\.active) }
    /// Something is using the Grill that `cook grill run` did not send.
    var stranger: String? { running.isEmpty ? grill?.apps?.first : nil }

    func start() {
        guard timer == nil else { return }
        flame = Flame()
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
        if part == "jobs" { return visible ? 2 : 10 }       // Hidden, it still drives the menu bar and notifications.
        guard visible else { return nil }
        switch part {
        case "grill":
            guard let grill, grill.state == "on" else { return grill == nil ? 0 : 30 }
            return gaming ? 60 : 5                          // Leave a game alone.
        case "kitchen": return kitchen?.state == "on" ? 10 : 30
        case "unsaved": return 600                          // Looks through every project, so not often.
        case "sous": return 120
        default: return 15
        }
    }

    /// Video memory in use, but neither a job of ours nor any other computing: probably a game.
    var gaming: Bool { grill?.gpu?.free == false && running.isEmpty && grill?.apps?.isEmpty != false }

    /// What the coals show, from 0 to 1.
    var heat: Double { grill?.state == "on" ? grill?.gpu?.busy ?? 0 : 0 }

    private func tick() {
        let visible = visible
        for part in ["jobs", "grill", "kitchen", "counter", "sous", "unsaved"] {
            guard !busy.contains(part), let pace = pace(part, visible: visible),
                  Date().timeIntervalSince(asked[part] ?? .distantPast) >= pace else { continue }
            ask(part)
        }
    }

    private func ask(_ part: String) {
        busy.insert(part)
        asked[part] = Date()
        Task {
            let said = await Pass.run("cook-pass", ["--json", part])
            busy.remove(part)
            do {
                guard said.code == 0 else { throw CocoaError(.fileReadUnknown) }
                try take(part, said.out)
                if trouble?.hasPrefix(part) == true { trouble = nil }
            } catch {
                trouble = "\(part): \(said.error.split(separator: "\n").last.map(String.init) ?? "gave an answer The Pass could not read")"
            }
        }
    }

    func take(_ part: String, _ data: Data) throws {
        // Everything on screen is drawn again when something is published, so an answer that says nothing new is dropped.
        if part != "grill", part != "jobs", heard[part] == data { return }
        let decoder = JSONDecoder()
        switch part {
        case "jobs":
            let next = try decoder.decode(Jobs.self, from: data).jobs
            announce(from: jobs, to: next)
            if next != jobs { jobs = next }
            flame?.show(running)
            next.filter(\.active).forEach(fetchPreview)
        case "grill":
            let next = try decoder.decode(Grill.self, from: data)
            grill = next
            if let gpu = next.gpu {
                history.append(Sample(at: Date(), busy: gpu.busy))
                history.removeAll { $0.at < Date().addingTimeInterval(-600) }
            }
        case "kitchen": kitchen = try decoder.decode(Kitchen.self, from: data)
        case "unsaved": unsaved = try decoder.decode(Unsaved.self, from: data)
        case "sous": sous = try decoder.decode(Sous.self, from: data)
        default: counter = try decoder.decode(Counter.self, from: data)
        }
        heard[part] = data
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
        guard Bundle.main.bundleIdentifier != nil else { return }
        let center = UNUserNotificationCenter.current()
        if new.contains(where: \.active), old?.contains(where: \.active) != true {
            center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
        }
        let before = Set((old ?? []).filter(\.active).map(\.id))
        for job in new where before.contains(job.id) && !job.active && job.stage != "stopped" {
            let note = UNMutableNotificationContent()
            note.title = job.stage == "done" ? "\(job.name) is done" : "\(job.name) failed"
            note.body = Say.ending(job)
            note.sound = .default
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

    func stop(_ job: Job) {
        Task {
            let said = await Pass.run("cook-pass", ["stop", job.id])
            if said.code != 0 { trouble = said.error }
            asked["jobs"] = nil
        }
    }
}

/// Numbers and moments in words.
enum Say {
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

    static func ready(_ job: Job) -> String? {
        guard job.stage == "running", let left = job.left else { return nil }
        return left < 60 ? "Ready in under a minute" : "Ready around \(time(Date().timeIntervalSince1970 + left))"
    }

    static func ending(_ job: Job) -> String {
        let took = job.ended.map { span($0 - (job.ran ?? job.started)) } ?? ""
        switch job.stage {
        case "done":
            let count = job.count ?? 0
            return "Done in \(took), " + (count == 0 ? "no\u{a0}new\u{a0}files" : count == 1 ? "1\u{a0}file\u{a0}back" : "\(count)\u{a0}files\u{a0}back")
        case "stopped": return "Stopped after \(took)"
        case "lost": return "Lost. This Mac ended the connection"
        default:
            if let error = job.error, !error.isEmpty { return error.components(separatedBy: "\n")[0] }
            return "Failed with code \(job.code ?? 1)"
        }
    }

    static func brief(_ job: Job) -> String {
        [job.name, stage(job), ready(job)].compactMap { $0 }.joined(separator: ", ")
    }

    /// The program and the file it works on. The whole command is on the detail sheet.
    static func what(_ job: Job) -> String {
        let words = job.command, tool = words.first ?? ""
        func file(_ word: String) -> String { word.split(whereSeparator: { $0 == "/" || $0 == "\\" }).last.map(String.init) ?? word }
        switch file(tool).lowercased().replacingOccurrences(of: ".exe", with: "") {
        case "blender":
            let engine = words.firstIndex(of: "-E").flatMap { words.indices.contains($0 + 1) ? words[$0 + 1] : nil }
            let name = ["CYCLES": "Blender Cycles", "BLENDER_EEVEE": "Blender Eevee", "BLENDER_EEVEE_NEXT": "Blender Eevee"][engine ?? ""] ?? "Blender"
            return ([name] + words.filter { $0.hasSuffix(".blend") }.prefix(1).map(file)).joined(separator: ", ")
        case "ffmpeg": return "ffmpeg" + (words.count > 1 ? ", \(file(words.last!))" : "")
        case "uv", "python", "python3", "py":
            return ([tool == "uv" ? "uv" : "Python"] + words.filter { $0.hasSuffix(".py") }.prefix(1).map(file)).joined(separator: ", ")
        default: return job.line
        }
    }

    static func reset(_ seconds: Double) -> String? {
        let date = Date(timeIntervalSince1970: seconds), away = date.timeIntervalSinceNow
        if away <= 0 { return nil }
        if away < 86_400 { return "resets \(time(seconds))" }
        return "resets " + (away < 6 * 86_400 ? date.formatted(.dateTime.weekday(.abbreviated)) : date.formatted(.dateTime.month(.abbreviated).day()))
    }

    static func stage(_ job: Job) -> String {
        switch job.stage {
        case "sending": return "Sending files"
        case "returning": return "Bringing files back"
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
    private static func of(_ pair: [Double], _ unit: Double) -> String {
        let used = pair[0] / unit, total = pair[1] / unit
        return "\(used.formatted(.number.precision(.fractionLength(used < 10 ? 1 : 0)))) of \(total.formatted(.number.precision(.fractionLength(0)))) GB"
    }

    static func percent(_ part: Double) -> String { "\(Int((part * 100).rounded()))%" }
}
