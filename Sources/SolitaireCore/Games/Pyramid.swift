import Foundation

/// Clear a pyramid of 28 cards by removing pairs that add up to 13. Kings go on their own.
public struct Pyramid: Rules {
    public var kind: GameKind { .pyramid }

    // Piles: 0–27 the pyramid, row by row from the top; 28 stock, 29 waste, 30 discard.
    static let slots = 0..<28, stock = 28, waste = 29, discard = 30
    /// Three times through the stock.
    static let passes = 2
    public let kinds: [PileKind] = Array(repeating: .slot, count: 28) + [.stock, .waste, .discard]
    public var tapNeedsSingleTarget: Bool { true }

    public init() {}

    static func row(_ slot: Int) -> (row: Int, column: Int) {
        var r = 0
        while (r + 1) * (r + 2) / 2 <= slot { r += 1 }
        return (r, slot - r * (r + 1) / 2)
    }

    /// The two cards below that overlap this one, if any.
    static func covering(_ slot: Int) -> [Int] {
        let (r, c) = row(slot)
        guard r < 6 else { return [] }
        let below = (r + 1) * (r + 2) / 2 + c
        return [below, below + 1]
    }

    public func deal(seed: UInt64) -> GameState {
        var deck = Deck.shuffled(seed: seed)
        var piles = [[Card]](repeating: [], count: 31)
        for s in Self.slots { piles[s] = [deck.removeLast().flipped()] }
        piles[Self.stock] = deck
        return GameState(piles: piles, seed: seed)
    }

    public func layout(wide: Bool) -> TableLayout {
        var spots = kinds.map { PileSpot($0, x: 0, y: 0) }
        // Seven cards wide at the bottom, each row half a card height below the one above.
        let left = wide ? 1.35 : 0.05
        for s in Self.slots {
            let (r, c) = Self.row(s)
            spots[s] = PileSpot(.slot, x: left + Double(6 - r) * 0.55 + Double(c) * 1.1, y: Double(r) * 0.5 + 0.03, outline: false)
        }
        if wide {
            spots[Self.stock] = PileSpot(.stock, x: 0.05, y: 0.03, label: "↻")
            spots[Self.waste] = PileSpot(.waste, x: 0.05, y: 1.25)
            spots[Self.discard] = PileSpot(.discard, x: left + 7.75, y: 0.03)
            return TableLayout(spots: spots, width: left + 8.75, height: 4.05)
        }
        spots[Self.stock] = PileSpot(.stock, x: 0.05, y: 4.25, label: "↻")
        spots[Self.waste] = PileSpot(.waste, x: 1.15, y: 4.25)
        spots[Self.discard] = PileSpot(.discard, x: 6.65, y: 4.25)
        return TableLayout(spots: spots, width: 7.7, height: 5.3)
    }

    func isFree(_ state: GameState, _ pile: Int) -> Bool {
        guard !state.piles[pile].isEmpty else { return false }
        switch kinds[pile] {
        case .slot: return Self.covering(pile).allSatisfy { state.piles[$0].isEmpty }
        case .waste: return true
        default: return false
        }
    }

    public func canLift(_ state: GameState, pile: Int, index: Int) -> Bool {
        index == state.piles[pile].count - 1 && isFree(state, pile)
    }

    public func canDrop(_ state: GameState, from: Int, index: Int, to: Int) -> Bool {
        let card = state.piles[from][index]
        if to == Self.discard { return card.rank == 13 }
        guard isFree(state, to), let other = state.top(to) else { return false }
        return card.rank + other.rank == 13
    }

    /// A pair leaves the table together.
    public func place(_ state: inout GameState, from: Int, index: Int, to: Int) {
        if let card = state.piles[from].popLast() { state.piles[Self.discard].append(card) }
        if to != Self.discard, let other = state.piles[to].popLast() { state.piles[Self.discard].append(other) }
    }

    public func canUseStock(_ state: GameState) -> Bool {
        !state.piles[Self.stock].isEmpty || (state.passes < Self.passes && !state.piles[Self.waste].isEmpty)
    }

    public func useStock(_ state: inout GameState) {
        if let card = state.piles[Self.stock].popLast() {
            state.piles[Self.waste].append(card.flipped())
        } else {
            state.piles[Self.stock] = state.piles[Self.waste].reversed().map { $0.flipped(false) }
            state.piles[Self.waste] = []
            state.passes += 1
        }
    }

    public func settle(_ state: inout GameState) {}

    public func isWon(_ state: GameState) -> Bool { Self.slots.allSatisfy { state.piles[$0].isEmpty } }

    public func progress(_ state: GameState) -> Double {
        var score = 0.0
        for s in Self.slots where state.piles[s].isEmpty { score += 10 + Double(6 - Self.row(s).row) * 2 }
        return score - Double(state.passes) * 8
    }
}
