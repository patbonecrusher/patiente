import Foundation

/// Two decks in ten columns. Build down in any suit, but only a run of one suit moves together; a full run from king
/// to ace leaves the table.
public struct Spider: Rules {
    public let suits: Int
    public var kind: GameKind { .spider }

    // Piles: 0–7 finished runs, 8–17 columns, 18 stock.
    static let foundations = 0..<8, columns = 8..<18, stock = 18
    public let kinds: [PileKind] = Array(repeating: .foundation, count: 8) + Array(repeating: .tableau, count: 10) + [.stock]

    public init(suits: Int) { self.suits = suits }

    public func deal(seed: UInt64) -> GameState {
        let used: [Suit] = switch suits {
        case 1: [.spades]
        case 2: [.spades, .hearts]
        default: Suit.allCases
        }
        var deck = Deck.shuffled(seed: seed, decks: 2, suits: used)
        var piles = [[Card]](repeating: [], count: 19)
        for c in 0..<10 {
            let count = c < 4 ? 6 : 5
            for row in 0..<count { piles[8 + c].append(deck.removeLast().flipped(row == count - 1)) }
        }
        piles[Self.stock] = deck
        return GameState(piles: piles, seed: seed)
    }

    public func layout(wide: Bool) -> TableLayout {
        Layouts.classic(kinds: kinds, left: [.init(stacked: Array(Self.foundations))], right: [.init(Self.stock)],
                        columns: Array(Self.columns), wide: wide, sideColumns: 1, minHeight: 4.2)
    }

    public func canLift(_ state: GameState, pile: Int, index: Int) -> Bool {
        kinds[pile] == .tableau && Building.sameSuit.isRun(state.piles[pile][index...])
    }

    public func canDrop(_ state: GameState, from: Int, index: Int, to: Int) -> Bool {
        guard kinds[to] == .tableau else { return false }
        guard let target = state.top(to) else { return true }
        return Building.anySuit.fits(state.piles[from][index], on: target)
    }

    /// Dealing needs every column to have a card.
    public func canUseStock(_ state: GameState) -> Bool {
        !state.piles[Self.stock].isEmpty && Self.columns.allSatisfy { !state.piles[$0].isEmpty }
    }

    public func useStock(_ state: inout GameState) {
        for c in Self.columns {
            guard let card = state.piles[Self.stock].popLast() else { break }
            state.piles[c].append(card.flipped())
        }
    }

    public func settle(_ state: inout GameState) {
        removeFinishedRuns(&state, columns: Self.columns, foundations: Self.foundations)
        flipTops(&state, kinds: [.tableau])
    }

    public func isWon(_ state: GameState) -> Bool { Self.foundations.allSatisfy { state.piles[$0].count == 13 } }

    public func progress(_ state: GameState) -> Double {
        var score = Double(Self.foundations.count { !state.piles[$0].isEmpty }) * 150
        for c in Self.columns {
            let pile = state.piles[c]
            score -= Double(pile.count { !$0.faceUp }) * 6
            if pile.isEmpty { score += 12 }
            // Cards sitting in order on the card above them, best when of the same suit.
            for (a, b) in zip(pile, pile.dropFirst()) where a.faceUp && b.rank == a.rank - 1 {
                score += a.suit == b.suit ? 4 : 1
            }
        }
        return score - Double(state.piles[Self.stock].count) * 0.5
    }

    public func searchMoves(_ state: GameState) -> [Move] {
        legalMoves(state).filter { move in
            guard case let .move(from, index, to) = move else { return true }
            let pile = state.piles[from]
            if index == 0 { return !state.piles[to].isEmpty }
            let below = pile[index - 1]
            // Leaving a run on a card it already sits on in order, of the same suit, undoes good work.
            if below.faceUp && below.rank == pile[index].rank + 1 && below.suit == pile[index].suit { return false }
            if below.faceUp && below.rank == pile[index].rank + 1, let target = state.top(to), target.suit != pile[index].suit { return false }
            return true
        }
    }
}

/// Moves every run of king down to ace in one suit, at the top of a column, onto an empty foundation.
func removeFinishedRuns(_ state: inout GameState, columns: Range<Int>, foundations: Range<Int>) {
    for c in columns {
        let pile = state.piles[c]
        guard pile.count >= 13, pile.last?.rank == 1 else { continue }
        let run = pile[(pile.count - 13)...]
        guard run.first?.rank == 13, Building.sameSuit.isRun(run), let target = foundations.first(where: { state.piles[$0].isEmpty }) else { continue }
        state.piles[target] = Array(run)
        state.piles[c].removeLast(13)
    }
}
