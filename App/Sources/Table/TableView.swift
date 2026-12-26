import SolitaireCore
import SwiftUI

/// The cards on the table. Tap a card to play it, or drag it where it should go.
struct TableView: View {
    let model: GameModel

    @Environment(AppSettings.self) private var settings
    @State private var drag: (pile: Int, index: Int)?
    @State private var translation: CGSize = .zero

    var body: some View {
        GeometryReader { proxy in
            let geometry = TableGeometry(rules: model.rules, state: model.state, size: proxy.size)
            ZStack(alignment: .topLeading) {
                spots(geometry)
                cards(geometry)
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
            .coordinateSpace(.named("table"))
        }
    }

    // MARK: Empty places

    private func spots(_ geometry: TableGeometry) -> some View {
        ForEach(geometry.layout.spots.indices, id: \.self) { pile in
            let spot = geometry.layout.spots[pile]
            if !spot.hidden && spot.outline {
                let frame = geometry.spotFrame(pile)
                EmptySpotView(size: frame.size, label: label(for: pile, spot: spot), highlighted: isHintTarget(pile) && model.state.piles[pile].isEmpty)
                    .position(x: frame.midX, y: frame.midY)
                    .onTapGesture { model.tap(pile: pile, index: nil) }
                    .accessibilityElement()
                    .accessibilityLabel(accessibilityName(of: pile))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { model.tap(pile: pile, index: nil) }
                    .accessibilityIdentifier("spot\(pile)")
            }
            if spot.kind == .stock, !model.state.piles[pile].isEmpty, ![.clock, .gaps].contains(model.variant.kind) {
                let frame = geometry.spotFrame(pile)
                Text("\(model.state.piles[pile].count)")
                    .font(.system(size: max(10, frame.width * 0.2), weight: .bold, design: .rounded).monospacedDigit())
                    .padding(.horizontal, frame.width * 0.08)
                    .background(.black.opacity(0.55), in: .capsule)
                    .foregroundStyle(.white)
                    .position(x: frame.maxX - frame.width * 0.12, y: frame.maxY - frame.width * 0.08)
                    .zIndex(9000)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }

    private func label(for pile: Int, spot: PileSpot) -> String? {
        if spot.kind == .stock {
            return model.rules.canUseStock(model.state) ? "↻" : nil
        }
        // Canfield's foundations start from the rank dealt first.
        if model.variant.kind == .canfield, spot.kind == .foundation { return Card.rankLabels.indices.contains(model.state.extra) ? Card.rankLabels[model.state.extra] : nil }
        if model.variant.kind == .calculation, spot.kind == .foundation { return nil }
        return spot.label
    }

    // MARK: Cards

    private struct Placed: Identifiable {
        let card: Card
        let pile: Int
        let index: Int
        let frame: CGRect
        var id: Int { card.id }
    }

    private func placed(_ geometry: TableGeometry) -> [Placed] {
        var result: [Placed] = []
        for (pile, cards) in model.state.piles.enumerated() where !geometry.layout.spots[pile].hidden {
            for (index, card) in cards.enumerated() {
                result.append(Placed(card: card, pile: pile, index: index, frame: geometry.frames[pile][index]))
            }
        }
        return result
    }

    private func cards(_ geometry: TableGeometry) -> some View {
        let slotGame = model.rules.kinds.contains(.slot) && model.variant.kind != .gaps
        return ForEach(placed(geometry)) { item in
            let dragging = drag.map { $0.pile == item.pile && item.index >= $0.index } ?? false
            let frame = dragging ? item.frame.offsetBy(dx: translation.width, dy: translation.height) : item.frame
            CardView(card: item.card, size: geometry.card, back: settings.back, fourColors: settings.fourColors,
                     selected: isSelected(item), hinted: isHinted(item),
                     dimmed: slotGame && model.rules.kinds[item.pile] == .slot && item.card.faceUp && !model.isPlayable(item.pile, item.index),
                     shadowed: dragging || item.index >= model.state.piles[item.pile].count - 1 || geometry.layout.spots[item.pile].fan != .none)
                .position(x: frame.midX, y: frame.midY)
                .zIndex(zIndex(item, geometry: geometry, dragging: dragging))
                .onTapGesture { model.tap(pile: item.pile, index: item.index) }
                .gesture(dragGesture(item, geometry: geometry))
                .accessibilityElement()
                .accessibilityLabel(accessibilityName(of: item.card))
                .accessibilityHint(model.isPlayable(item.pile, item.index) ? Text("Double-tap to play") : Text(""))
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { model.tap(pile: item.pile, index: item.index) }
                .accessibilityIdentifier("pile\(item.pile)-\(item.index)")
        }
    }

    private func zIndex(_ item: Placed, geometry: TableGeometry, dragging: Bool) -> Double {
        let spot = geometry.layout.spots[item.pile]
        var z = spot.y * 100 + Double(item.index) + Double(item.pile) * 0.01
        // A card on its way somewhere passes over the others.
        if model.recentlyMoved.contains(item.card.id) { z += 5000 }
        if dragging { z += 10000 }
        return z
    }

    private func isSelected(_ item: Placed) -> Bool {
        guard let s = model.selection else { return false }
        return s.pile == item.pile && item.index >= s.index
    }

    private func isHinted(_ item: Placed) -> Bool {
        switch model.hint {
        case let .move(from, index, to)?:
            if item.pile == from && item.index >= index { return true }
            return item.pile == to && item.index == model.state.piles[to].count - 1
        case .stock?:
            return model.rules.kinds[item.pile] == .stock && item.index == model.state.piles[item.pile].count - 1
        case nil:
            return false
        }
    }

    private func isHintTarget(_ pile: Int) -> Bool {
        switch model.hint {
        case let .move(_, _, to)?: return to == pile
        case .stock?: return model.rules.kinds[pile] == .stock
        case nil: return false
        }
    }

    private func dragGesture(_ item: Placed, geometry: TableGeometry) -> some Gesture {
        DragGesture(minimumDistance: 4, coordinateSpace: .named("table"))
            .onChanged { value in
                if drag == nil {
                    guard !model.autoplaying, !model.won, model.isPlayable(item.pile, item.index) else { return }
                    model.selection = nil
                    drag = (item.pile, item.index)
                }
                guard let d = drag, d.pile == item.pile, d.index == item.index else { return }
                translation = value.translation
            }
            .onEnded { value in
                guard let d = drag, d.pile == item.pile, d.index == item.index else { return }
                let frame = item.frame.offsetBy(dx: value.translation.width, dy: value.translation.height)
                let state = model.state, rules = model.rules
                let target = geometry.dropTarget(for: frame, from: d.pile) { rules.canDrop(state, from: d.pile, index: d.index, to: $0) }
                withAnimation(.smooth(duration: 0.25)) {
                    drag = nil
                    translation = .zero
                    if let target {
                        model.drop(from: d.pile, index: d.index, to: target)
                    } else if hypot(value.translation.width, value.translation.height) > geometry.card.width * 0.4 {
                        model.drop(from: d.pile, index: d.index, to: d.pile)
                    }
                }
            }
    }

    // MARK: VoiceOver

    private func accessibilityName(of card: Card) -> String {
        guard card.faceUp else { return String(localized: "Face-down card") }
        let rank = [String(localized: "Ace"), "2", "3", "4", "5", "6", "7", "8", "9", "10", String(localized: "Jack"), String(localized: "Queen"), String(localized: "King")][card.rank - 1]
        let suit = [String(localized: "spades"), String(localized: "hearts"), String(localized: "diamonds"), String(localized: "clubs")][card.suit.rawValue]
        return String(localized: "\(rank) of \(suit)")
    }

    private func accessibilityName(of pile: Int) -> String {
        switch model.rules.kinds[pile] {
        case .stock: String(localized: "Stock, empty")
        case .foundation: String(localized: "Empty foundation")
        case .cell: String(localized: "Empty free cell")
        default: String(localized: "Empty space")
        }
    }
}
