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
        if !model.running.isEmpty || !model.waiting.isEmpty { NowPlate(width: width) }
        let going = (model.moves ?? []).filter { $0.ended == nil }
        if !going.isEmpty {
            Plate(cut: 2) { VStack(spacing: 4) { ForEach(going) { MoveRow(move: $0) } }.padding(.horizontal, 18).padding(.vertical, 8) }
                .fixedSize(horizontal: false, vertical: true)
        }
        if width >= 900 {
            // Finished threads fill in under the column with less in it, so neither side is left empty.
            let under = model.matters.count <= model.all?.working?.count ?? 0
            HStack(alignment: .top, spacing: 4) {
                column { NeedsPlate(); if under { FinishedPlate() } }
                column { WorkingPlate(); if !under { FinishedPlate() } }
            }
            .fixedSize(horizontal: false, vertical: true)
        } else {
            column { NeedsPlate(); WorkingPlate(); FinishedPlate() }
        }
    }

    private func column(@ViewBuilder _ plates: () -> some View) -> some View {
        VStack(spacing: 4) { plates() }.fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity)
    }
}
