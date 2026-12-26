import Foundation

/// Three peaks of cards. Play any uncovered card one higher or lower than the waste card; turn the stock when stuck.
public struct TriPeaks: Rules {
    public var kind: GameKind { .tripeaks }

    // Piles: 0–27 the peaks (rows of 3, 6, 9 and 10 cards, top row first); 28 stock, 29 waste.
    static let slots = 0..<28, stock = 28, waste = 29
    public let kinds: [PileKind] = Array(repeating: .slot, count: 28) + [.stock, .waste]

    public init() {}

    /// The two cards that overlap this one.
    static func covering(_ slot: Int) -> [Int] {
        switch slot {
        case 0..<3: return [3 + 2 * slot, 4 + 2 * slot]
        case 3..<9: let k = slot - 3; return [9 + k + k / 2, 10 + k + k / 2]
        case 9..<18: let k = slot - 9; return [18 + k, 19 + k]
        default: return []
        }
    }

    public func deal(seed: UInt64) -> GameState {
        var deck = Deck.shuffled(seed: seed)
        var piles = [[Card]](repeating: [], count: 30)
        for s in Self.slots { piles[s] = [deck.removeLast().flipped(s >= 18)] }
        piles[Self.waste] = [deck.removeLast().flipped()]
        piles[Self.stock] = deck
        return GameState(piles: piles, seed: seed)
    }

    public func layout(wide: Bool) -> TableLayout {
        var spots = kinds.map { PileSpot($0, x: 0, y: 0) }
        func place(_ slot: Int, x: Double, row: Int) { spots[slot] = PileSpot(.slot, x: 0.05 + x, y: 0.03 + Double(row) * 0.5, outline: false) }
        let w = 1.0, gap = 0.0
        for p in 0..<3 { place(p, x: 1.5 * w + Double(p) * 3 * w, row: 0) }
        for k in 0..<6 { place(3 + k, x: 1.0 * w + Double(k / 2) * 3 * w + Double(k % 2) * w, row: 1) }
        for k in 0..<9 { place(9 + k, x: 0.5 * w + Double(k) * w + gap, row: 2) }
        for k in 0..<10 { place(18 + k, x: Double(k) * w, row: 3) }
        let y = 3.0
        spots[Self.stock] = PileSpot(.stock, x: 3.0, y: y)
        spots[Self.waste] = PileSpot(.waste, x: 6.0, y: y)
        return TableLayout(spots: spots, width: 10.1, height: y + 1.05)
    }

    func isFree(_ state: GameState, _ slot: Int) -> Bool {
        !state.piles[slot].isEmpty && Self.covering(slot).allSatisfy { state.piles[$0].isEmpty }
    }

    public func canLift(_ state: GameState, pile: Int, index: Int) -> Bool { kinds[pile] == .slot && isFree(state, pile) }

    public func canDrop(_ state: GameState, from: Int, index: Int, to: Int) -> Bool {
        guard to == Self.waste, let target = state.top(Self.waste) else { return false }
        let diff = abs(state.piles[from][index].rank - target.rank)
        return diff == 1 || diff == 12
    }

    public func canUseStock(_ state: GameState) -> Bool { !state.piles[Self.stock].isEmpty }
    public func useStock(_ state: inout GameState) {
        if let card = state.piles[Self.stock].popLast() { state.piles[Self.waste].append(card.flipped()) }
    }

    /// A card turns face up once nothing overlaps it.
    public func settle(_ state: inout GameState) {
        for s in Self.slots where isFree(state, s) && !state.piles[s][0].faceUp { state.piles[s][0].faceUp = true }
    }

    public func isWon(_ state: GameState) -> Bool { Self.slots.allSatisfy { state.piles[$0].isEmpty } }

    public func progress(_ state: GameState) -> Double {
        Double(Self.slots.count { state.piles[$0].isEmpty }) * 10 + Double(state.piles[Self.stock].count) * 2
    }
}

/// Seven columns of five. Play the top cards to the waste one higher or lower, until the columns are empty.
public struct Golf: Rules {
    public var kind: GameKind { .golf }

    // Piles: 0–6 columns, 7 stock, 8 waste.
    static let columns = 0..<7, stock = 7, waste = 8
    public let kinds: [PileKind] = Array(repeating: .tableau, count: 7) + [.stock, .waste]

    public init() {}

    public func deal(seed: UInt64) -> GameState {
        var deck = Deck.shuffled(seed: seed)
        var piles = [[Card]](repeating: [], count: 9)
        for c in Self.columns { for _ in 0..<5 { piles[c].append(deck.removeLast().flipped()) } }
        piles[Self.waste] = [deck.removeLast().flipped()]
        piles[Self.stock] = deck
        return GameState(piles: piles, seed: seed)
    }

    public func layout(wide: Bool) -> TableLayout {
        var spots = kinds.map { PileSpot($0, x: 0, y: 0) }
        for c in Self.columns { spots[c] = PileSpot(.tableau, x: 0.05 + Double(c) * 1.1, y: 0.03, fan: .down, bottom: 3.3) }
        spots[Self.stock] = PileSpot(.stock, x: 1.15, y: 3.5)
        spots[Self.waste] = PileSpot(.waste, x: 3.35, y: 3.5, fan: .topRight(3))
        return TableLayout(spots: spots, width: 7.7, height: 4.55)
    }

    public func canLift(_ state: GameState, pile: Int, index: Int) -> Bool {
        kinds[pile] == .tableau && index == state.piles[pile].count - 1
    }

    public func canDrop(_ state: GameState, from: Int, index: Int, to: Int) -> Bool {
        guard to == Self.waste, let target = state.top(Self.waste) else { return false }
        return abs(state.piles[from][index].rank - target.rank) == 1
    }

    public func canUseStock(_ state: GameState) -> Bool { !state.piles[Self.stock].isEmpty }
    public func useStock(_ state: inout GameState) {
        if let card = state.piles[Self.stock].popLast() { state.piles[Self.waste].append(card.flipped()) }
    }

    public func isWon(_ state: GameState) -> Bool { Self.columns.allSatisfy { state.piles[$0].isEmpty } }

    public func progress(_ state: GameState) -> Double {
        var score = Double(state.piles[Self.stock].count) * 2
        for c in Self.columns { score -= Double(state.piles[c].count) * 10 }
        return score
    }
}
