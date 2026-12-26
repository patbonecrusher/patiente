import Foundation

/// Two decks, ten columns of four, built down in suit one card at a time. Hard: few deals come out.
public struct FortyThieves: Rules {
    public var kind: GameKind { .fortyThieves }

    // Piles: 0–7 foundations, 8–17 columns, 18 stock, 19 waste.
    static let foundations = 0..<8, columns = 8..<18, stock = 18, waste = 19
    public let kinds: [PileKind] = Array(repeating: .foundation, count: 8) + Array(repeating: .tableau, count: 10) + [.stock, .waste]

    public init() {}

    public func deal(seed: UInt64) -> GameState {
        var deck = Deck.shuffled(seed: seed, decks: 2)
        var piles = [[Card]](repeating: [], count: 20)
        for c in Self.columns { for _ in 0..<4 { piles[c].append(deck.removeLast().flipped()) } }
        piles[Self.stock] = deck
        return GameState(piles: piles, seed: seed)
    }

    public func layout(wide: Bool) -> TableLayout {
        Layouts.classic(kinds: kinds, left: [.init(Self.stock), .init(Self.waste, fan: .topRight(3), sideFan: .topDown(3))],
                        right: wide ? Self.foundations.map { .init($0, label: "A") } : [],
                        columns: Array(Self.columns), wide: wide, minHeight: 4.0)
            .withFoundationRow(Self.foundations, wide: wide, after: 3)
    }

    public func canLift(_ state: GameState, pile: Int, index: Int) -> Bool {
        let cards = state.piles[pile]
        switch kinds[pile] {
        case .waste: return index == cards.count - 1
        case .tableau: return Building.sameSuit.isRun(cards[index...])
        default: return false
        }
    }

    public func canDrop(_ state: GameState, from: Int, index: Int, to: Int) -> Bool {
        let cards = state.piles[from], card = cards[index], count = cards.count - index
        switch kinds[to] {
        case .foundation: return count == 1 && buildsUp(card, on: state.piles[to])
        case .tableau:
            // One card at a time; a longer run moves only as far as empty columns let it go card by card.
            var empty = Self.columns.count { state.piles[$0].isEmpty }
            if state.piles[to].isEmpty { empty -= 1 }
            guard count <= 1 << max(empty, 0) else { return false }
            guard let target = state.top(to) else { return true }
            return Building.sameSuit.fits(card, on: target)
        default: return false
        }
    }

    public func canUseStock(_ state: GameState) -> Bool { !state.piles[Self.stock].isEmpty }
    public func useStock(_ state: inout GameState) {
        if let card = state.piles[Self.stock].popLast() { state.piles[Self.waste].append(card.flipped()) }
    }

    public func isWon(_ state: GameState) -> Bool { Self.foundations.allSatisfy { state.piles[$0].count == 13 } }

    public func safeAutoMove(_ state: GameState) -> Move? {
        autoMoveToFoundations(state, from: Array(Self.columns) + [Self.waste], foundations: Self.foundations, building: .sameSuit, safeOnly: true)
    }

    public func canAutoFinish(_ state: GameState) -> Bool {
        state.piles[Self.stock].isEmpty && state.piles[Self.waste].count <= 1 && Self.columns.allSatisfy { Building.sameSuit.isRun(state.piles[$0][...]) }
    }

    public func progress(_ state: GameState) -> Double {
        var score = Double(Self.foundations.reduce(0) { $0 + state.piles[$1].count }) * 10
        for c in Self.columns {
            let pile = state.piles[c]
            if pile.isEmpty { score += 8 }
            for (a, b) in zip(pile, pile.dropFirst()) where Building.sameSuit.fits(b, on: a) { score += 2 }
        }
        return score
    }

    public func searchMoves(_ state: GameState) -> [Move] {
        legalMoves(state).filter { move in
            guard case let .move(from, index, to) = move else { return true }
            if kinds[from] == .tableau, kinds[to] == .tableau {
                if index == 0 { return !state.piles[to].isEmpty }
            }
            if kinds[to] == .tableau, state.piles[to].isEmpty, to != Self.columns.first(where: { state.piles[$0].isEmpty }) { return false }
            return true
        }
    }
}

extension TableLayout {
    /// For two-deck games in a tall table: the eight foundations along the top row after the first `after` places,
    /// overlapping a little if they need to.
    func withFoundationRow(_ foundations: Range<Int>, wide: Bool, after: Int) -> TableLayout {
        guard !wide else { return self }
        var layout = self
        let start = 0.05 + Double(after) * Layouts.pitch + 0.1
        let room = layout.width - start
        let step = min(Layouts.pitch, (room - 1) / Double(foundations.count - 1))
        for (i, f) in foundations.enumerated() {
            layout.spots[f] = PileSpot(.foundation, x: start + Double(i) * step, y: 0.03, label: "A")
        }
        return layout
    }
}
