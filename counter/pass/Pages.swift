import SwiftUI

// What each tab shows. The Agents and Pulls pages fill the window and scroll in two parts. The others scroll as one.

struct PageView: View {
    @EnvironmentObject var model: PassModel
    let room: CGSize

    var body: some View {
        switch model.page {
        case .agents: AgentsPage(room: room)
        case .pulls: PullsPage(room: room)
        default:
            ScrollView {
                VStack(spacing: 4) { scrolled }
                    .padding(.horizontal, 8).padding(.bottom, 6)
                    .background { GeometryReader { page in Color.clear.onAppear { PassView.tall = page.size.height }.onChange(of: page.size.height) { PassView.tall = $1 } } }
            }
            .id(model.page)             // Each page starts at its top.
        }
    }

    @ViewBuilder private var scrolled: some View {
        switch model.page {
        case .grill: GrillPage(width: room.width)
        case .kitchen: KitchenPage(width: room.width)
        case .counter: CounterPage(width: room.width)
        case .tailnet: TailnetPage(width: room.width)
        case .sous: SousPage(width: room.width)
        default: HomePage(width: room.width)
        }
    }
}

/// The first page: what waits for the user, and what is under way right now.
struct HomePage: View {
    @EnvironmentObject var model: PassModel
    let width: CGFloat

    var body: some View {
        GrillStrip(width: width)
        PantryStrip(width: width)
        if width >= 980 {
            HStack(alignment: .top, spacing: 5) {
                NeedsPlate()
                CPUPlate()
                WorkingPlate()
            }
            .fixedSize(horizontal: false, vertical: true)
        } else if width >= 650 {
            HStack(alignment: .top, spacing: 5) {
                NeedsPlate()
                VStack(spacing: 5) { CPUPlate(); WorkingPlate() }
            }
            .fixedSize(horizontal: false, vertical: true)
        } else {
            NeedsPlate()
            CPUPlate()
            WorkingPlate()
        }
    }
}

struct CPUJob: Identifiable {
    let host, name: String
    let cores: Double
    var source = "activity"
    var id: String { "\(host)/\(name)" }
}

extension PassModel {
    /// Half a core catches single-threaded jobs even on a large machine.
    var heavy: [CPUJob] {
        var jobs: [CPUJob] = []
        if stale("processes") == nil {
            for app in processes?.cpu ?? [] where app.cpu >= 0.5 {
                jobs.append(CPUJob(host: "Counter", name: app.name, cores: app.cpu, source: "processes"))
            }
        }
        if stale("activity") == nil {
            for machine in activity?.machines ?? [] where machine.state == "on" {
                for app in machine.apps {
                    jobs.append(CPUJob(host: Say.machine(machine.host), name: app.name, cores: app.cpu))
                }
            }
        }
        // Proxmox can still see a busy VM when SSH cannot name its processes.
        if stale("kitchen") == nil {
            for vm in kitchen?.guests ?? [] where vm.state == "running" && vm.cpu * vm.cores >= 0.5 {
                let host = Say.machine(vm.name)
                if !jobs.contains(where: { $0.host == host }) {
                    jobs.append(CPUJob(host: host, name: "VM total", cores: vm.cpu * vm.cores, source: "kitchen"))
                }
            }
            if let node = kitchen?.nodes?.first, node.cpu >= 0.5 {
                jobs.append(CPUJob(host: "Kitchen", name: "Host including VMs", cores: node.cpu * node.cores, source: "kitchen"))
            }
        }
        return jobs.sorted { $0.cores > $1.cores }
    }
}

private struct CPUPlate: View {
    @EnvironmentObject var model: PassModel

    var body: some View {
        Plate(cut: 3, lit: Lit(hue: Ink.calm)) {
            VStack(spacing: 10) {
                HStack {
                    Text("CPU jobs").font(Face.name).foregroundStyle(Ink.ink)
                    Spacer()
                    Button("Machines →") { model.page = .kitchen }.buttonStyle(LinkStyle())
                }
                rows.glass()
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
        }
    }

    private var rows: some View {
        let jobs = model.heavy, machines = model.activity?.machines ?? []
        let missing = machines.filter { $0.state == "silent" }.map { Say.machine($0.host) }
        let checking = model.processes == nil || model.activity == nil
        return VStack(alignment: .leading, spacing: 0) {
            if jobs.isEmpty {
                Text(checking ? "Checking CPU usage…" : "No jobs using half a core or more").foregroundStyle(Ink.soft).padding(12)
            }
            ForEach(jobs) { job in
                Button {
                    model.page = job.host == "Counter" ? .counter : job.host == "Grill" ? .grill : .kitchen
                } label: {
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(job.name).font(Face.strong).foregroundStyle(Ink.ink).lineLimit(2).truncationMode(.middle)
                            Text(job.host).foregroundStyle(Ink.soft)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        let samples = model.cpuHistory[job.id] ?? []
                        if samples.count >= 2 {
                            MiniPlot(samples: samples, color: Ink.calm, seconds: 600, gap: job.source == "processes" ? 12 : 32)
                                .frame(width: 70, height: 26)
                        }
                        Text(Say.cores(job.cores)).font(Face.smallStrong).foregroundStyle(Ink.calm).fixedSize()
                    }
                    .padding(12).multilineTextAlignment(.leading)
                }
                .buttonStyle(RowStyle()).help("\(job.name) on \(job.host) · CPU usage over the last 10 minutes")
                if job.id != jobs.last?.id { Divider() }
            }
            if model.stale("kitchen") == nil {
                ForEach((model.kitchen?.tasks ?? []).filter { $0.state == "running" }) { task in
                    Fact(name: task.name, value: "Kitchen · \(Say.span(Date().timeIntervalSince1970 - task.started))", color: Ink.work).padding(10)
                }
            }
            if model.stale("activity") != nil || model.stale("processes") != nil {
                Text("Some CPU readings are out of date").foregroundStyle(Ink.look).padding(10)
            } else if !missing.isEmpty {
                Text("CPU unavailable on \(missing.joined(separator: ", "))").foregroundStyle(Ink.look).padding(10)
            }
        }
        .font(Face.small).frame(maxWidth: .infinity, alignment: .leading)
    }
}
