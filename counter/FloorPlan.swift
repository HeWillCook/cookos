import AppKit
import SwiftUI

/// One window as AeroSpace describes it, plus its size on screen when macOS reports one.
struct PlanWindow {
    let id: Int
    let pid: Int32
    let app: String
    let layout: String
    let fullscreen: Bool
    var frame: CGRect?

    var isTiled: Bool { layout.hasSuffix("_tiles") || layout.hasSuffix("_accordion") }
}

struct PlanTile: Identifiable {
    let id: Int
    let pid: Int32
    let app: String
    /// Position inside the workspace, from 0 to 1, with the origin at the top left.
    var rect: CGRect
    var expanded = false
}

/// How a workspace is split. Hidden workspaces keep their window sizes but lose their
/// positions, so positions are remembered from the last visit and rebuilt otherwise.
struct FloorPlan {
    var tiles: [PlanTile] = []
    var floating: [PlanTile] = []
    var stacked = false

    var isEmpty: Bool { tiles.isEmpty && floating.isEmpty }

    init() {}

    init(windows: [PlanWindow], root: String, visible: Bool, remembered: [Int: CGRect], screen: CGSize) {
        let tiled = windows.filter(\.isTiled).sorted { $0.id < $1.id }
        floating = windows.filter { $0.layout == "floating" }.map {
            PlanTile(id: $0.id, pid: $0.pid, app: $0.app, rect: CGRect(x: 0, y: 0, width: 1, height: 1))
        }
        stacked = root.hasSuffix("_accordion") && tiled.count > 1
        let rects = stacked
            ? [:]
            : Self.arrange(tiled, vertical: root.hasPrefix("v_"), visible: visible, remembered: remembered, screen: screen)
        tiles = tiled.map {
            PlanTile(id: $0.id, pid: $0.pid, app: $0.app,
                     rect: rects[$0.id] ?? CGRect(x: 0, y: 0, width: 1, height: 1),
                     expanded: $0.fullscreen && tiled.count > 1)
        }
    }

    static func arrange(_ windows: [PlanWindow], vertical: Bool, visible: Bool,
                        remembered: [Int: CGRect], screen: CGSize) -> [Int: CGRect] {
        guard windows.count > 1 else {
            return Dictionary(uniqueKeysWithValues: windows.map { ($0.id, CGRect(x: 0, y: 0, width: 1, height: 1)) })
        }
        if visible, let exact = measured(windows) { return exact }

        let known = windows.allSatisfy { remembered[$0.id] != nil } && remembered.count == windows.count
        let ordered = known ? windows.sorted { a, b in
            let p = remembered[a.id]!, q = remembered[b.id]!
            let along = vertical ? (p.minY, q.minY) : (p.minX, q.minX)
            if abs(along.0 - along.1) > 0.02 { return along.0 < along.1 }
            return vertical ? p.minX < q.minX : p.minY < q.minY
        } : cookGridColumns(windows).flatMap { $0 }
        if let rebuilt = packed(ordered, vertical: vertical, screen: screen) { return rebuilt }
        return known ? remembered : evenGrid(windows, vertical: vertical)
    }

    /// Exact positions, available while the workspace is on screen.
    static func measured(_ windows: [PlanWindow]) -> [Int: CGRect]? {
        guard windows.allSatisfy({ !$0.fullscreen && $0.frame != nil }) else { return nil }
        let frames = windows.map { $0.frame! }
        let all = frames.dropFirst().reduce(frames[0]) { $0.union($1) }
        guard all.width > 0, all.height > 0 else { return nil }
        // Mid-move frames overlap or leave holes. A settled split covers its own bounds.
        let covered = frames.reduce(0) { $0 + $1.width * $1.height } / (all.width * all.height)
        guard covered > 0.93, covered < 1.03 else { return nil }
        return Dictionary(uniqueKeysWithValues: zip(windows, frames).map { window, f in
            (window.id, CGRect(x: (f.minX - all.minX) / all.width, y: (f.minY - all.minY) / all.height,
                               width: f.width / all.width, height: f.height / all.height))
        })
    }

    /// Rebuilds columns (or rows, for a vertical root) from window sizes alone.
    static func packed(_ windows: [PlanWindow], vertical: Bool, screen: CGSize) -> [Int: CGRect]? {
        // A fullscreen window hides its own share, so take it from the window beside it.
        if windows.count == 2, windows.filter(\.fullscreen).count == 1 {
            let other = windows.first { !$0.fullscreen }!, full = windows.first { $0.fullscreen }!
            guard let small = other.frame, let whole = full.frame else { return nil }
            let share = vertical ? small.height / whole.height : small.width / whole.width
            guard share > 0.05, share < 0.95 else { return nil }
            return slices(windows.map { [$0] }, across: windows.map { $0.fullscreen ? 1 - share : share },
                          along: [[1], [1]], vertical: vertical)
        }
        guard windows.allSatisfy({ !$0.fullscreen && $0.frame != nil }) else { return nil }
        func across(_ w: PlanWindow) -> CGFloat { vertical ? w.frame!.height : w.frame!.width }
        func along(_ w: PlanWindow) -> CGFloat { vertical ? w.frame!.width : w.frame!.height }
        // Without the screen size, four quarters would look like four short columns.
        let full = max(windows.map(along).max()!, vertical ? screen.width : screen.height)

        var groups: [[PlanWindow]] = []
        var rest = windows
        while let first = rest.first {
            let candidates = rest.dropFirst().filter { abs(across($0) - across(first)) < 12 }
            guard let mates = fill(full - along(first), from: Array(candidates), size: along) else { return nil }
            let group = [first] + mates
            groups.append(group)
            rest.removeAll { w in group.contains { $0.id == w.id } }
        }
        let total = groups.reduce(0) { $0 + across($1[0]) }
        guard total > 0 else { return nil }
        return slices(groups, across: groups.map { across($0[0]) / total },
                      along: groups.map { g in g.map { along($0) / g.reduce(0) { $0 + along($1) } } },
                      vertical: vertical)
    }

    /// Picks windows whose sizes add up to the space left in a column.
    private static func fill(_ space: CGFloat, from windows: [PlanWindow],
                             size: (PlanWindow) -> CGFloat) -> [PlanWindow]? {
        if abs(space) < 24 { return [] }
        guard space > 0, windows.count <= 10 else { return nil }
        for (i, window) in windows.enumerated() where size(window) <= space + 24 {
            if let more = fill(space - size(window), from: Array(windows[(i + 1)...]), size: size) {
                return [window] + more
            }
        }
        return nil
    }

    /// The columns `cook grid` makes: the first window on the left, then right, right, left, right.
    private static func cookGridColumns(_ windows: [PlanWindow]) -> [[PlanWindow]] {
        guard windows.count > 2 else { return windows.map { [$0] } }
        var columns: [[PlanWindow]] = [[], []]
        for (i, window) in windows.enumerated() {
            columns[i == 0 || (i >= 3 && i % 2 == 1) ? 0 : 1].append(window)
        }
        return columns
    }

    static func evenGrid(_ windows: [PlanWindow], vertical: Bool) -> [Int: CGRect] {
        let groups = cookGridColumns(windows)
        return slices(groups, across: groups.map { _ in 1 / CGFloat(groups.count) },
                      along: groups.map { g in g.map { _ in 1 / CGFloat(g.count) } },
                      vertical: vertical && windows.count == 2)
    }

    private static func slices(_ groups: [[PlanWindow]], across: [CGFloat], along: [[CGFloat]],
                               vertical: Bool) -> [Int: CGRect] {
        var result: [Int: CGRect] = [:]
        var x: CGFloat = 0
        for (g, group) in groups.enumerated() {
            var y: CGFloat = 0
            for (i, window) in group.enumerated() {
                let r = CGRect(x: x, y: y, width: across[g], height: along[g][i])
                result[window.id] = vertical ? CGRect(x: r.minY, y: r.minX, width: r.height, height: r.width) : r
                y += along[g][i]
            }
            x += across[g]
        }
        return result
    }

    /// Window bounds by window number. macOS shares these without any permission.
    static func windowFrames() -> [Int: CGRect] {
        let list = CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        var frames: [Int: CGRect] = [:]
        for info in list {
            guard let number = info[kCGWindowNumber as String] as? Int,
                  let bounds = info[kCGWindowBounds as String] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: bounds) else { continue }
            frames[number] = rect
        }
        return frames
    }
}

private enum AppIcons {
    static var cache: [Int32: NSImage] = [:]
    static func icon(_ pid: Int32) -> NSImage? {
        if let hit = cache[pid] { return hit }
        let icon = NSRunningApplication(processIdentifier: pid)?.icon
        cache[pid] = icon
        return icon
    }
}

/// A small drawing of one workspace: a block per window, where that window sits.
struct FloorPlanView: View {
    let plan: FloorPlan
    let current: Bool
    var size = CGSize(width: 112, height: 70)

    private let block = Color(red: 0.137, green: 0.157, blue: 0.188)
    private let inset: CGFloat = 3
    private let gap: CGFloat = 2

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 7)
                .fill(plan.isEmpty ? Color.clear : Color(red: 0.039, green: 0.047, blue: 0.055))
            if plan.stacked {
                stack
            } else {
                ForEach(plan.tiles) { tile in
                    let r = place(tile.rect)
                    label(tile, in: r.size)
                        .frame(width: r.width, height: r.height)
                        .background(block, in: RoundedRectangle(cornerRadius: 4))
                        .offset(x: r.minX, y: r.minY)
                }
            }
            if !plan.floating.isEmpty { floating }
            RoundedRectangle(cornerRadius: 7)
                .strokeBorder(current ? Forge.scarlet : Forge.border, lineWidth: current ? 2 : 1)
        }
        .frame(width: size.width, height: size.height)
    }

    private func place(_ r: CGRect) -> CGRect {
        let w = size.width - inset * 2 + gap, h = size.height - inset * 2 + gap
        return CGRect(x: inset + r.minX * w, y: inset + r.minY * h,
                      width: max(r.width * w - gap, 4), height: max(r.height * h - gap, 4))
    }

    private func label(_ tile: PlanTile, in space: CGSize) -> some View {
        let named = space.width >= 88 && space.height >= 44
        let side = min(named ? 24 : 22, space.width - 4, space.height - 4)
        return VStack(spacing: 3) {
            icon(tile, side: max(side, 8))
            if named {
                Text(shortName(tile.app))
                    .font(.system(size: 10))
                    .foregroundStyle(Forge.ink.opacity(0.85))
                    .lineLimit(1)
                    .padding(.horizontal, 4)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .topTrailing) {
            if tile.expanded {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 7, weight: .bold))
                    .foregroundStyle(Forge.steel)
                    .padding(3)
            }
        }
    }

    @ViewBuilder private func icon(_ tile: PlanTile, side: CGFloat) -> some View {
        if let image = AppIcons.icon(tile.pid) {
            Image(nsImage: image).resizable().interpolation(.high).frame(width: side, height: side)
        } else {
            Text(String(tile.app.prefix(1)))
                .font(.system(size: side * 0.6, weight: .semibold))
                .foregroundStyle(Forge.steel)
        }
    }

    /// Stacked windows share one spot, so draw the edges behind and every icon in front.
    private var stack: some View {
        let behind = min(plan.tiles.count - 1, 2)
        let step: CGFloat = 6
        return ZStack(alignment: .topLeading) {
            ForEach(Array((0...behind).reversed()), id: \.self) { i in
                RoundedRectangle(cornerRadius: 4)
                    .fill(i == 0 ? block : block.opacity(i == 1 ? 0.65 : 0.4))
                    .frame(width: size.width - inset * 2 - step * CGFloat(behind),
                           height: size.height - inset * 2 - CGFloat(i) * 8)
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.black.opacity(0.35), lineWidth: 1))
                    .offset(x: inset + step * CGFloat(i), y: inset + CGFloat(i) * 4)
            }
            HStack(spacing: 4) {
                ForEach(plan.tiles.prefix(3)) { icon($0, side: 20) }
                if plan.tiles.count > 3 {
                    Text("+\(plan.tiles.count - 3)").font(.system(size: 10)).foregroundStyle(Forge.muted)
                }
            }
            .frame(width: size.width - inset * 2 - step * CGFloat(behind), height: size.height - inset * 2)
            .offset(x: inset, y: inset)
        }
    }

    private var floating: some View {
        HStack(spacing: 3) {
            ForEach(plan.floating.prefix(2)) { icon($0, side: 15) }
            if plan.floating.count > 2 {
                Text("+\(plan.floating.count - 2)").font(.system(size: 9)).foregroundStyle(Forge.muted)
            }
        }
        .padding(3)
        .background(Color(red: 0.2, green: 0.225, blue: 0.265), in: RoundedRectangle(cornerRadius: 5))
        .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.black.opacity(0.5), lineWidth: 1))
        .frame(width: size.width - 12, height: size.height - 12, alignment: .bottomTrailing)
        .offset(x: 6, y: 6)
    }
}

/// "T3 Code (Nightly)" reads as "T3 Code" where space is short.
func shortName(_ app: String) -> String {
    app.replacingOccurrences(of: #"\s*\(.*\)$"#, with: "", options: .regularExpression)
}
