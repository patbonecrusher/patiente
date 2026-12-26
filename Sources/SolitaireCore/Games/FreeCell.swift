import Foundation

/// Every card face up from the start, four free cells to park cards in. Almost every deal can be won.
public struct FreeCell: Rules {
    public var kind: GameKind { .freecell }

    // Piles: 0–3 free cells, 4–7 foundations, 8–15 columns.
    static let cells = 0..<4, foundations = 4..<8, columns = 8..<16
    public let kinds: [PileKind] = Array(repeating: .cell, count: 4) + Array(repeating: .foundation, count: 4) + Array(repeating: .tableau, count: 8)

    public init() {}

    public func deal(seed: UInt64) -> GameState {
        let deck = Deck.shuffled(seed: seed)
        var piles = [[Card]](repeating: [], count: 16)
        for (i, card) in deck.enumerated() { piles[8 + i % 8].append(card.flipped()) }
        return GameState(piles: piles, seed: seed)
    }

    public func layout(wide: Bool) -> TableLayout {
        Layouts.classic(kinds: kinds, left: Self.cells.map { .init($0) }, right: Self.foundations.map { .init($0, label: "A") },
                        columns: Array(Self.columns), wide: wide, sideColumns: 1, minHeight: 4.4)
    }

    public func canLift(_ state: GameState, pile: Int, index: Int) -> Bool {
        let cards = state.piles[pile]
        switch kinds[pile] {
        case .cell: return index == cards.count - 1
        case .tableau: return Building.alternateColors.isRun(cards[index...])
        default: return false
        }
    }

    /// How many cards can move at once, using the free cells and empty columns as stepping stones.
    func capacity(_ state: GameState, to: Int) -> Int {
        let free = Self.cells.count { state.piles[$0].isEmpty }
        var empty = Self.columns.count { state.piles[$0].isEmpty }
        if state.piles[to].isEmpty { empty -= 1 }
        return (free + 1) << max(empty, 0)
    }

    public func canDrop(_ state: GameState, from: Int, index: Int, to: Int) -> Bool {
        let cards = state.piles[from]
        let card = cards[index], count = cards.count - index
        switch kinds[to] {
        case .cell: return count == 1 && state.piles[to].isEmpty
        case .foundation: return count == 1 && buildsUp(card, on: state.piles[to])
        case .tableau:
            guard count <= capacity(state, to: to) else { return false }
            guard let target = state.top(to) else { return true }
            return Building.alternateColors.fits(card, on: target)
        default: return false
        }
    }

    public func canUseStock(_ state: GameState) -> Bool { false }
    public func useStock(_ state: inout GameState) {}

    public func isWon(_ state: GameState) -> Bool { Self.foundations.allSatisfy { state.piles[$0].count == 13 } }

    public func safeAutoMove(_ state: GameState) -> Move? {
        autoMoveToFoundations(state, from: Array(Self.cells) + Array(Self.columns), foundations: Self.foundations, building: .alternateColors, safeOnly: true)
    }

    public func canAutoFinish(_ state: GameState) -> Bool {
        Self.columns.allSatisfy { Building.alternateColors.isRun(state.piles[$0][...]) }
    }

    public func progress(_ state: GameState) -> Double {
        var score = Double(Self.foundations.reduce(0) { $0 + state.piles[$1].count }) * 10
        score += Double(Self.cells.count { state.piles[$0].isEmpty }) * 3
        for c in Self.columns {
            let pile = state.piles[c]
            if pile.isEmpty { score += 6; continue }
            // Low cards buried deep are what holds a FreeCell game back.
            for (depth, card) in pile.reversed().enumerated() where card.rank <= 3 { score -= Double(depth) * Double(4 - card.rank) * 0.6 }
            var ordered = 0
            for (a, b) in zip(pile, pile.dropFirst()) { ordered = Building.alternateColors.fits(b, on: a) ? ordered + 1 : 0 }
            score += Double(ordered)
        }
        return score
    }

    public func searchMoves(_ state: GameState) -> [Move] {
        var moves = legalMoves(state).filter { move in
            guard case let .move(from, index, to) = move else { return true }
            if kinds[from] == .tableau, kinds[to] == .tableau {
                if index == 0 { return !state.piles[to].isEmpty }
                let below = state.piles[from][index - 1]
                if Building.alternateColors.fits(state.piles[from][index], on: below) { return false }
            }
            // One empty free cell is as good as another.
            if kinds[to] == .cell, to != Self.cells.first(where: { state.piles[$0].isEmpty }) { return false }
            if kinds[from] == .cell, kinds[to] == .tableau, state.piles[to].isEmpty,
               to != Self.columns.first(where: { state.piles[$0].isEmpty }) { return false }
            if kinds[to] == .tableau, state.piles[to].isEmpty,
               to != Self.columns.first(where: { state.piles[$0].isEmpty }) { return false }
            return true
        }
        // Into a free cell last: it is the move that most often leads nowhere.
        moves.sort { a, b in
            func rank(_ m: Move) -> Int {
                guard case let .move(_, _, to) = m else { return 1 }
                return kinds[to] == .foundation ? 0 : kinds[to] == .cell ? 2 : 1
            }
            return rank(a) < rank(b)
        }
        return moves
    }
}
