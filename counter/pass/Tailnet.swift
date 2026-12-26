import AppKit
import SwiftUI

// The tailnet as this Mac sees it: every device on it, how it is reached, when its sign-in ends, and what this Mac serves to the others.

struct Tailnet: Decodable {
    struct Device: Decodable, Identifiable {
        let id, name, os: String
        let this, tagged, online, always, expired, new: Bool
        /// When it was last seen, when its sign-in ends, and how long a ping took.
        var seen, expires, ms: Double?
        /// local, direct, relay or peer, and which relay.
        var path, via: String?
        /// Its address on the tailnet, and the bytes to and from it.
        var address: String?
        var got, sent: Double?

        var title: String { this ? "Counter" : Say.machine(name) }
        var role: String {
            if this { return "This Mac" }
            if let known = ["grill": "Gaming PC", "kitchen": "Proxmox host"][name] ?? brigade.first(where: { $0.name == name })?.job { return known }
            if tagged { return "Tagged device" }
            return ["iOS": "Phone or tablet", "android": "Phone or tablet", "macOS": "Mac", "windows": "Windows PC", "linux": "Linux"][os] ?? os
        }
        /// The machines of CookOS in the order of the other plates, then anything else by name.
        var place: (Int, String) { (this ? 0 : (["grill", "kitchen", "stove", "pantry", "oven"].firstIndex(of: name) ?? 6) + 1, name) }
    }

    struct Served: Decodable, Identifiable {
        let url, to: String
        let `public`: Bool
        var id: String { url + to }
        /// What is behind it, by the ports CookOS knows.
        var name: String {
            let port = URL(string: to)?.port
            return port.flatMap { [3773: "T3 Code", 4317: "Usage dashboard"][$0] } ?? port.map { "Port \($0)" } ?? (to as NSString).lastPathComponent
        }
    }

    let state: String
    var note, version, newer: String?
    let devices: [Device]
    let serving: [Served]
    let health: [String]

    var tally: String { "\(devices.filter(\.online).count) of \(devices.count) on" }
}

extension PassModel {
    /// What about the tailnet the user should know, worst first once `health` has sorted it.
    func tailnetMatters() -> [Matter] {
        guard let net = tailnet, stale("tailnet") == nil else { return [] }
        if net.state == "starting" { return [] }
        if net.state != "on" {
            return [Matter(id: "tailnet off", title: net.state == "unreachable" ? "This Mac cannot reach Tailscale" : "Tailscale is not connected on this Mac",
                           note: net.note ?? "The other machines cannot be reached through it", rank: .failure,
                           go: .link(URL(fileURLWithPath: "/Applications/Tailscale.app")), short: "Not connected")]
        }
        var out: [Matter] = []
        let now = Date().timeIntervalSince1970, admin = Matter.Go.link(Pass.admin)
        // A restart takes a minute or two, and that is nothing to tell anyone.
        for device in net.devices where device.always && !device.online && !kitchenTells(device.name) && now - (device.seen ?? 0) > 180 {
            out.append(Matter(id: "tailnet gone \(device.id)", title: "\(device.title) dropped off the tailnet",
                              note: (device.seen.map { "Last seen \(Say.rough(now - $0)) ago. " } ?? "") + "It should always be on", rank: .failure, go: admin, short: "\(device.title) is off"))
        }
        for device in net.devices {
            guard let end = device.expires else { continue }
            let name = device.this ? "This Mac" : device.title
            if device.expired || end <= now {
                out.append(Matter(id: "tailnet expiry \(device.id)", title: "\(name)'s Tailscale sign-in has expired", note: "Sign in to Tailscale on it again", rank: .failure, go: admin, short: "Sign-in expired"))
            } else if end - now < 30 * 86_400 {
                out.append(Matter(id: "tailnet expiry \(device.id)", title: "\(name)'s Tailscale sign-in ends \(Say.day(end))",
                                  note: "Sign in again on it, or turn off key expiry for it in the admin console", rank: end - now < 7 * 86_400 ? .problem : .room, go: admin, short: "Sign-in ends soon"))
            }
        }
        for one in net.serving where one.public {
            out.append(Matter(id: "tailnet public \(one.url)", title: "\(one.name) is open to the public internet",
                              note: "Anyone can open \(one.url). To close it, run tailscale funnel reset", rank: .problem, short: "Open to the internet"))
        }
        for device in net.devices where device.new && !seen.contains("device \(device.id)") {
            out.append(Matter(id: "device \(device.id)", title: "New device on your tailnet: \(device.title)",
                              note: "\(device.role). If you did not add it, remove it in the admin console", rank: .problem, go: admin, short: "New device", dismiss: true))
        }
        for (at, line) in net.health.enumerated() {
            out.append(Matter(id: "tailnet health \(at)", title: "Tailscale reports a problem on this Mac", note: line, rank: .problem, short: "Tailscale problem"))
        }
        return out
    }

    /// The Kitchen's plate already says so, and one thing is not listed twice.
    private func kitchenTells(_ name: String) -> Bool {
        guard let kitchen, stale("kitchen") == nil else { return false }
        if ["off", "silent"].contains(kitchen.state) { return name == "kitchen" || brigade.contains { $0.name == name } }
        return kitchen.guests?.contains { $0.name.lowercased() == name && $0.state != "running" } ?? false
    }
}

struct TailnetPage: View {
    @EnvironmentObject var model: PassModel
    let width: CGFloat

    var body: some View {
        let net = model.tailnet, old = model.stale("tailnet")
        Plate(cut: 2, lit: model.light(on: .tailnet)) {
            VStack(alignment: .leading, spacing: 6) {
                Title(text: "Tailnet", note: old.map { "Last answer \($0) ago" } ?? (net?.state == "on" ? net!.tally : ""), sign: Place.tailnet.sign) {
                    Button("Admin console") { NSWorkspace.shared.open(Pass.admin) }.buttonStyle(LinkStyle())
                }
                if let net, net.state == "on" {
                    let layout = width >= 720 ? AnyLayout(HStackLayout(alignment: .top, spacing: 8)) : AnyLayout(VStackLayout(spacing: 8))
                    layout {
                        HStack(spacing: 12) {
                            let count = net.devices.filter(\.online).count
                            Dial(part: Double(count) / Double(max(1, net.devices.count)), value: "\(count)/\(net.devices.count)", color: Ink.good)
                            mac(net)
                        }
                        exposed(net)
                        served(net)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    table(net)
                } else {
                    Text(net.map { $0.note ?? "Connecting" } ?? "Checking").foregroundStyle(net == nil ? Ink.soft : Ink.look)
                        .padding(12).frame(maxWidth: .infinity, alignment: .leading).glass()
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    /// Room for where each is and how much went to it.
    private var wide: Bool { width >= 760 }

    private func card<Content: View>(_ name: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name).font(Face.small).foregroundStyle(Ink.soft)
            content()
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .slot()
    }

    private func mac(_ net: Tailnet) -> some View {
        card("This Mac") {
            Text("Connected").font(Face.strong).foregroundStyle(Ink.good)
            if let version = net.version {
                Text(net.newer.map { "\(version), \($0) is out" } ?? "Tailscale \(version)").font(Face.small).foregroundStyle(net.newer == nil ? Ink.soft : Ink.look)
            }
        }
    }

    private func exposed(_ net: Tailnet) -> some View {
        let open = net.serving.filter(\.public)
        return card("Open to the internet") {
            Text(open.isEmpty ? "Nothing" : open.map(\.name).joined(separator: ", ")).font(Face.strong).foregroundStyle(open.isEmpty ? Ink.good : Ink.look)
            Text(open.isEmpty ? "Funnel is off" : "Funnel is on").font(Face.small).foregroundStyle(Ink.soft)
        }
    }

    private func served(_ net: Tailnet) -> some View {
        card("Served from this Mac") {
            if net.serving.isEmpty { Text("Nothing").font(Face.strong).foregroundStyle(Ink.ink) }
            ForEach(net.serving) { one in
                Text(one.name).font(Face.strong).foregroundStyle(Ink.ink)
                HStack(spacing: 10) {
                    Text(one.public ? "Anyone" : "Tailnet only").font(Face.small).foregroundStyle(one.public ? Ink.look : Ink.soft)
                    if one.url.hasPrefix("http") { CopyButton(title: "Copy link", text: one.url).help(one.url) }
                }
            }
        }
    }

    private func table(_ net: Tailnet) -> some View {
        VStack(spacing: 0) {
            line { Text("Machine") } path: { Text("Connection") } more: { Text("Address") } traffic: { Text("Traffic since Tailscale started") } end: { Text("Sign-in ends") }
                .font(Face.small).foregroundStyle(Ink.soft)
            ForEach(net.devices.sorted { $0.place < $1.place }) { device in
                Rectangle().fill(Ink.line).frame(height: 1)
                row(device)
            }
        }
        .glass()
    }

    private func line<A: View, B: View, C: View, D: View, E: View>(@ViewBuilder _ name: () -> A, @ViewBuilder path: () -> B, @ViewBuilder more: () -> C, @ViewBuilder traffic: () -> D, @ViewBuilder end: () -> E) -> some View {
        HStack(spacing: 10) {
            name().frame(maxWidth: .infinity, alignment: .leading)
            path().frame(maxWidth: .infinity, alignment: .leading)
            if wide {
                more().frame(width: 190, alignment: .leading)
                if width >= 1040 { traffic().frame(width: 206, alignment: .leading) }
            }
            end().frame(width: 92, alignment: .trailing)
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
    }

    private func row(_ device: Tailnet.Device) -> some View {
        let now = Date().timeIntervalSince1970, new = device.new && !model.seen.contains("device \(device.id)")
        let off: Color = device.always ? Ink.fail : Ink.soft
        let time = device.ms.map { " · \($0 < 1 ? "under 1" : String(Int($0.rounded()))) ms" } ?? ""
        let path: (String, String, Color) = device.this ? ("This Mac", "", Ink.soft)
            : !device.online ? ("Off", device.seen.map { "Last seen \(Say.rough(max(60, now - $0))) ago" } ?? "", off)
            : device.path == "local" ? ("Direct", "Same network" + time, Ink.good)
            : device.path == "direct" ? ("Direct", "Over the internet" + time, Ink.good)
            : device.path == "relay" ? ("Relayed", "Through \(device.via ?? "a relay")" + time, Ink.ink)
            : device.path == "peer" ? ("Relayed", "Through one of your devices" + time, Ink.ink)
            : ("On", "Did not answer a ping", Ink.soft)
        let ends = device.expired ? "Expired" : device.expires.map(Say.day) ?? "Never"
        let soon = device.expires.map { $0 - now < 30 * 86_400 } ?? false
        return line {
            HStack(spacing: 8) {
                Rectangle().fill(device.online ? Ink.good : off).frame(width: 3, height: 22)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 8) {
                        Text(device.title).font(Face.strong).foregroundStyle(Ink.ink)
                        if new { Text("New").font(Face.smallStrong).foregroundStyle(Ink.look) }
                    }
                    Text(device.role).font(Face.small).foregroundStyle(Ink.soft)
                    if !wide, let address = device.address {
                        CopyButton(title: address, text: address).help("Copy \(address)")
                    }
                }
            }
        } path: {
            VStack(alignment: .leading, spacing: 1) {
                Text(path.0).font(Face.smallStrong).foregroundStyle(path.2)
                if !path.1.isEmpty { Text(path.1).font(Face.small).foregroundStyle(Ink.soft).lineLimit(2) }
                if device.online, let ms = device.ms {
                    Bar(part: ms / 100, color: ms >= 100 ? Ink.look : Ink.calm, height: 3)
                        .frame(maxWidth: 150).padding(.top, 3).help("Latency · 0–100 ms")
                }
            }
        } more: {
            HStack(spacing: 10) {
                if let address = device.address {
                    Text(address).font(Face.small).foregroundStyle(Ink.ink).textSelection(.enabled)
                    CopyButton(title: "Copy", text: address)
                }
            }
        } traffic: {
            let got = device.got ?? 0, sent = device.sent ?? 0
            Text(device.this || got + sent == 0 ? "—" : "\(Int64(got).formatted(.byteCount(style: .file))) in, \(Int64(sent).formatted(.byteCount(style: .file))) out")
                .font(Face.small).foregroundStyle(device.this || got + sent == 0 ? Ink.soft : Ink.ink)
        } end: {
            Text(ends).font(Face.small).foregroundStyle(device.expired ? Ink.fail : soon ? Ink.look : device.expires == nil ? Ink.soft : Ink.ink)
        }
        .lineLimit(1)
        .help(device.name)
        .accessibilityElement(children: .combine)
    }
}
