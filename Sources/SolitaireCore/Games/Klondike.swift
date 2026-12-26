import Foundation

/// Seven columns, built down in alternating colours; a stock turned one or three cards at a time.
public struct Klondike: Rules {
    public let draw: Int
    public var kind: GameKind { .klondike }

    // Piles: 0–3 foundations, 4–10 columns, 11 stock, 12 waste.
    static let foundations = 0..<4, columns = 4..<11, stock = 11, waste = 12
    public let kinds: [PileKind] = Array(repeating: .foundation, count: 4) + Array(repeating: .tableau, count: 7) + [.stock, .waste]

    public init(draw: Int) { self.draw = draw }
    public var passesMatter: Bool { false }

    public func deal(seed: UInt64) -> GameState {
        var deck = Deck.shuffled(seed: seed)
        var piles = [[Card]](repeating: [], count: 13)
        for c in 0..<7 {
            for row in 0...c { piles[4 + c].append(deck.removeLast().flipped(row == c)) }
        }
        piles[Self.stock] = deck
        return GameState(piles: piles, seed: seed)
    }

    public func layout(wide: Bool) -> TableLayout {
        Layouts.classic(kinds: kinds,
                        left: [.init(Self.stock, label: "↻"), .init(Self.waste, fan: draw == 3 ? .topRight(3) : .none, sideFan: draw == 3 ? .topDown(3) : Fan.none)],
                        right: Self.foundations.map { .init($0, label: "A") },
                        columns: Array(Self.columns), wide: wide, columnLabel: "K")
    }

    public func canLift(_ state: GameState, pile: Int, index: Int) -> Bool {
        let cards = state.piles[pile]
        switch kinds[pile] {
        case .waste, .foundation: return index == cards.count - 1
        case .tableau: return Building.alternateColors.isRun(cards[index...])
        default: return false
        }
    }

    public func canDrop(_ state: GameState, from: Int, index: Int, to: Int) -> Bool {
        let card = state.piles[from][index]
        switch kinds[to] {
        case .foundation:
            return index == state.piles[from].count - 1 && kinds[from] != .foundation && buildsUp(card, on: state.piles[to])
        case .tableau:
            guard let target = state.top(to) else { return card.rank == 13 }
            return Building.alternateColors.fits(card, on: target)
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

    public func isWon(_ state: GameState) -> Bool { Self.foundations.allSatisfy { state.piles[$0].count == 13 } }

    public func safeAutoMove(_ state: GameState) -> Move? {
        autoMoveToFoundations(state, from: Array(Self.columns) + [Self.waste], foundations: Self.foundations, building: .alternateColors, safeOnly: true)
    }

    public func canAutoFinish(_ state: GameState) -> Bool {
        state.piles[Self.stock].isEmpty && state.piles[Self.waste].count <= 1 && Self.columns.allSatisfy { state.piles[$0].allSatisfy(\.faceUp) }
    }

    public func progress(_ state: GameState) -> Double {
        var score = Double(Self.foundations.reduce(0) { $0 + state.piles[$1].count }) * 10
        for c in Self.columns {
            score -= Double(state.piles[c].count { !$0.faceUp }) * 5
            if state.piles[c].isEmpty { score += 2 }
        }
        return score - Double(state.piles[Self.stock].count + state.piles[Self.waste].count) * 0.5
    }

    public func searchMoves(_ state: GameState) -> [Move] {
        legalMoves(state).filter { move in
            guard case let .move(from, index, to) = move else { return true }
            if kinds[from] == .foundation { return false }
            if kinds[from] == .tableau, kinds[to] == .tableau {
                return usefulColumnMove(state, from: from, index: index, to: to, foundations: Self.foundations)
            }
            return true
        }
    }
}

/// Whether moving a run between columns can help: it empties a column, turns up a card, or uncovers a card that
/// can go to a foundation. Shuffling a run from one face-up card to another just goes round in circles.
func usefulColumnMove(_ state: GameState, from: Int, index: Int, to: Int, foundations: Range<Int>) -> Bool {
    let pile = state.piles[from]
    if index == 0 { return !state.piles[to].isEmpty }
    let exposed = pile[index - 1]
    if !exposed.faceUp { return true }
    return foundationFor(exposed, state: state, foundations: foundations) != nil
}

/// The first move to a foundation, from the tops of `from`, that is safe (or any, when `safeOnly` is off).
func autoMoveToFoundations(_ state: GameState, from piles: [Int], foundations: Range<Int>, building: Building, safeOnly: Bool) -> Move? {
    let found = foundations.map { state.piles[$0] }
    for pile in piles {
        guard let card = state.top(pile), card.faceUp, let target = foundationFor(card, state: state, foundations: foundations) else { continue }
        if !safeOnly || isSafeForFoundation(card, foundations: found, building: building) {
            return .move(from: pile, index: state.piles[pile].count - 1, to: target)
        }
    }
    return nil
}
