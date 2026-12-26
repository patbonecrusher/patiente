import Foundation

/// A reserve of thirteen cards to work through, foundations that start from whatever rank is dealt first, and
/// columns built down in alternating colours, turning the corner from ace to king.
public struct Canfield: Rules {
    public let draw: Int
    public var kind: GameKind { .canfield }

    // Piles: 0–3 foundations, 4–7 columns, 8 reserve, 9 stock, 10 waste. `extra` holds the foundations' base rank.
    static let foundations = 0..<4, columns = 4..<8, reserve = 8, stock = 9, waste = 10
    public let kinds: [PileKind] = Array(repeating: .foundation, count: 4) + Array(repeating: .tableau, count: 4) + [.reserve, .stock, .waste]

    public init(draw: Int) { self.draw = draw }
    public var passesMatter: Bool { false }

    public func deal(seed: UInt64) -> GameState {
        var deck = Deck.shuffled(seed: seed)
        var piles = [[Card]](repeating: [], count: 11)
        for i in 0..<13 { piles[Self.reserve].append(deck.removeLast().flipped(i == 12)) }
        let base = deck.removeLast().flipped()
        piles[0] = [base]
        for c in Self.columns { piles[c] = [deck.removeLast().flipped()] }
        piles[Self.stock] = deck
        return GameState(piles: piles, extra: base.rank, seed: seed)
    }

    public func layout(wide: Bool) -> TableLayout {
        var layout = Layouts.classic(kinds: kinds,
                                     left: [.init(Self.stock, label: "↻"), .init(Self.waste, fan: draw == 3 ? .topRight(3) : .none, sideFan: draw == 3 ? .topDown(3) : Fan.none)],
                                     right: Self.foundations.map { .init($0) },
                                     columns: Array(Self.columns), wide: wide, minHeight: 4.2)
        // The reserve goes to the left of the columns, spread downwards so its size shows.
        let first = layout.spots[Self.columns.lowerBound]
        layout.spots[Self.reserve] = PileSpot(.reserve, x: first.x, y: first.y, fan: .down, bottom: first.y + 1.6)
        for (i, c) in Self.columns.enumerated() { layout.spots[c].x = first.x + Double(i + 1) * Layouts.pitch + 0.1 }
        if !wide {
            // Keep everything inside the width the top row needs.
            let shift = max(0, layout.spots[Self.columns.upperBound - 1].x + 1.05 - layout.width)
            for i in [Self.reserve] + Array(Self.columns) { layout.spots[i].x -= shift }
            if shift > 0 {
                layout.spots[Self.reserve].x = max(0.05, layout.spots[Self.reserve].x)
            }
        } else {
            let extra = Layouts.pitch + 0.1
            for i in Self.foundations { layout.spots[i].x += extra }
            layout.width += extra
        }
        return layout
    }

    func relativeRank(_ card: Card, base: Int) -> Int { (card.rank - base + 13) % 13 + 1 }

    public func canLift(_ state: GameState, pile: Int, index: Int) -> Bool {
        let cards = state.piles[pile]
        switch kinds[pile] {
        case .waste, .reserve: return index == cards.count - 1
        case .tableau: return Building.alternateColors.isRun(cards[index...], wrap: true)
        default: return false
        }
    }

    public func canDrop(_ state: GameState, from: Int, index: Int, to: Int) -> Bool {
        let card = state.piles[from][index], count = state.piles[from].count - index
        switch kinds[to] {
        case .foundation:
            guard count == 1 else { return false }
            guard let top = state.top(to) else {
                // Each suit gets one foundation.
                return card.rank == state.extra && !Self.foundations.contains { state.piles[$0].first?.suit == card.suit }
            }
            return top.suit == card.suit && relativeRank(card, base: state.extra) == relativeRank(top, base: state.extra) + 1
        case .tableau:
            guard let target = state.top(to) else {
                // An empty column fills itself from the reserve; once that is used up, the player fills it.
                return state.piles[Self.reserve].isEmpty
            }
            return Building.alternateColors.fits(card, on: target, wrap: true)
        default: return false
        }
    }

    public func canUseStock(_ state: GameState) -> Bool { !state.piles[Self.stock].isEmpty || !state.piles[Self.waste].isEmpty }

    public func useStock(_ state: inout GameState) {
        if state.piles[Self.stock].isEmpty {
            state.piles[Self.stock] = state.piles[Self.waste].reversed().map { $0.flipped(false) }
            state.piles[Self.waste] = []
            state.passes += 1
        } else {
            for _ in 0..<draw {
                guard let card = state.piles[Self.stock].popLast() else { break }
                state.piles[Self.waste].append(card.flipped())
            }
        }
    }

    public func settle(_ state: inout GameState) {
        for c in Self.columns where state.piles[c].isEmpty {
            guard let card = state.piles[Self.reserve].popLast() else { break }
            state.piles[c] = [card.flipped()]
        }
        flipTops(&state, kinds: [.reserve])
    }

    public func isWon(_ state: GameState) -> Bool { Self.foundations.allSatisfy { state.piles[$0].count == 13 } }

    public func safeAutoMove(_ state: GameState) -> Move? {
        for pile in Array(Self.columns) + [Self.reserve, Self.waste] {
            guard let card = state.top(pile), card.faceUp else { continue }
            let index = state.piles[pile].count - 1
            guard let target = Self.foundations.first(where: { canDrop(state, from: pile, index: index, to: $0) }) else { continue }
            let rank = relativeRank(card, base: state.extra)
            let others = Self.foundations.filter { f in state.piles[f].first.map { $0.isRed != card.isRed } ?? false }
            let lowest = others.count < 2 ? 0 : others.map { state.piles[$0].count }.min() ?? 0
            if rank <= 2 || lowest >= rank - 1 { return .move(from: pile, index: index, to: target) }
        }
        return nil
    }

    public func canAutoFinish(_ state: GameState) -> Bool {
        state.piles[Self.reserve].isEmpty && state.piles[Self.stock].isEmpty && state.piles[Self.waste].count <= 1
            && Self.columns.allSatisfy { Building.alternateColors.isRun(state.piles[$0][...], wrap: true) }
    }

    public func progress(_ state: GameState) -> Double {
        Double(Self.foundations.reduce(0) { $0 + state.piles[$1].count }) * 10 - Double(state.piles[Self.reserve].count) * 6
    }

    public func searchMoves(_ state: GameState) -> [Move] {
        legalMoves(state).filter { move in
            guard case let .move(from, index, to) = move else { return true }
            if kinds[from] == .tableau, kinds[to] == .tableau { return index == 0 ? !state.piles[to].isEmpty : false }
            return true
        }
    }
}
