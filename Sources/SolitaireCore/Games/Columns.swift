import Foundation

/// Seven columns built down in suit, where any face-up card moves with everything on top of it. Build four runs
/// from king to ace.
public struct Scorpion: Rules {
    public var kind: GameKind { .scorpion }

    // Piles: 0–3 finished runs, 4–10 columns, 11 stock.
    static let foundations = 0..<4, columns = 4..<11, stock = 11
    public let kinds: [PileKind] = Array(repeating: .foundation, count: 4) + Array(repeating: .tableau, count: 7) + [.stock]

    public init() {}

    public func deal(seed: UInt64) -> GameState {
        var deck = Deck.shuffled(seed: seed)
        var piles = [[Card]](repeating: [], count: 12)
        for c in 0..<7 {
            for row in 0..<7 { piles[4 + c].append(deck.removeLast().flipped(c >= 4 || row >= 3)) }
        }
        piles[Self.stock] = deck
        return GameState(piles: piles, seed: seed)
    }

    public func layout(wide: Bool) -> TableLayout {
        Layouts.classic(kinds: kinds, left: [.init(Self.stock)], right: [.init(stacked: Array(Self.foundations))],
                        columns: Array(Self.columns), wide: wide, sideColumns: 1, columnLabel: "K", minHeight: 4.6)
    }

    public func canLift(_ state: GameState, pile: Int, index: Int) -> Bool {
        kinds[pile] == .tableau && state.piles[pile][index].faceUp
    }

    public func canDrop(_ state: GameState, from: Int, index: Int, to: Int) -> Bool {
        guard kinds[to] == .tableau else { return false }
        let card = state.piles[from][index]
        guard let target = state.top(to) else { return card.rank == 13 }
        return Building.sameSuit.fits(card, on: target)
    }

    public func canUseStock(_ state: GameState) -> Bool { !state.piles[Self.stock].isEmpty }

    /// The three cards go onto the first three columns.
    public func useStock(_ state: inout GameState) {
        for c in Self.columns.prefix(3) {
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
            score -= Double(pile.count { !$0.faceUp }) * 8
            for (a, b) in zip(pile, pile.dropFirst()) where a.faceUp && Building.sameSuit.fits(b, on: a) { score += 5 }
            if let first = pile.first, first.faceUp, first.rank == 13 { score += 4 }
        }
        return score
    }

    public func searchMoves(_ state: GameState) -> [Move] {
        legalMoves(state).filter { move in
            guard case let .move(from, index, to) = move else { return true }
            if index == 0 { return !state.piles[to].isEmpty }
            let below = state.piles[from][index - 1]
            return !(below.faceUp && Building.sameSuit.fits(state.piles[from][index], on: below))
        }
    }
}

/// Thirteen columns of four, kings sent to the bottom. Build down regardless of suit, one card at a time; an empty
/// column stays empty.
public struct BakersDozen: Rules {
    public var kind: GameKind { .bakersDozen }

    // Piles: 0–3 foundations, 4–16 columns.
    static let foundations = 0..<4, columns = 4..<17
    public let kinds: [PileKind] = Array(repeating: .foundation, count: 4) + Array(repeating: .tableau, count: 13)

    public init() {}

    public func deal(seed: UInt64) -> GameState {
        var deck = Deck.shuffled(seed: seed)
        var piles = [[Card]](repeating: [], count: 17)
        for c in Self.columns {
            var column = (0..<4).map { _ in deck.removeLast().flipped() }
            // Kings go underneath, so they never block the column.
            column = column.filter { $0.rank == 13 } + column.filter { $0.rank != 13 }
            piles[c] = column
        }
        return GameState(piles: piles, seed: seed)
    }

    public func layout(wide: Bool) -> TableLayout {
        var spots = kinds.map { PileSpot($0, x: 0, y: 0) }
        if wide {
            // One row of thirteen, the foundations down the right.
            for (i, c) in Self.columns.enumerated() { spots[c] = PileSpot(.tableau, x: 0.05 + Double(i) * Layouts.pitch, y: 0.03, fan: .down) }
            for (i, f) in Self.foundations.enumerated() { spots[f] = PileSpot(.foundation, x: 0.2 + 13 * Layouts.pitch, y: 0.03 + Double(i) * 1.12, label: "A") }
            return TableLayout(spots: spots, width: 14 * Layouts.pitch + 0.15, height: 4.5)
        }
        // Foundations along the top, then two rows of columns: seven and six.
        for (i, f) in Self.foundations.enumerated() { spots[f] = PileSpot(.foundation, x: 0.05 + (1.5 + Double(i)) * Layouts.pitch, y: 0.03, label: "A") }
        let split = 2.95
        for (i, c) in Self.columns.enumerated() {
            let upper = i < 7
            spots[c] = PileSpot(.tableau, x: 0.05 + (upper ? Double(i) : Double(i - 7) + 0.5) * Layouts.pitch, y: upper ? Layouts.rowPitch : Layouts.rowPitch + split,
                                fan: .down, bottom: upper ? Layouts.rowPitch + split - 0.08 : nil)
        }
        return TableLayout(spots: spots, width: 7 * Layouts.pitch, height: Layouts.rowPitch + split * 2)
    }

    public func canLift(_ state: GameState, pile: Int, index: Int) -> Bool {
        kinds[pile] == .tableau && index == state.piles[pile].count - 1
    }

    public func canDrop(_ state: GameState, from: Int, index: Int, to: Int) -> Bool {
        let card = state.piles[from][index]
        switch kinds[to] {
        case .foundation: return buildsUp(card, on: state.piles[to])
        case .tableau:
            guard let target = state.top(to) else { return false }
            return Building.anySuit.fits(card, on: target)
        default: return false
        }
    }

    public func canUseStock(_ state: GameState) -> Bool { false }
    public func useStock(_ state: inout GameState) {}
    public func isWon(_ state: GameState) -> Bool { Self.foundations.allSatisfy { state.piles[$0].count == 13 } }

    public func safeAutoMove(_ state: GameState) -> Move? {
        autoMoveToFoundations(state, from: Array(Self.columns), foundations: Self.foundations, building: .anySuit, safeOnly: true)
    }

    public func canAutoFinish(_ state: GameState) -> Bool {
        Self.columns.allSatisfy { Building.anySuit.isRun(state.piles[$0][...]) }
    }

    public func progress(_ state: GameState) -> Double { anySuitProgress(state, foundations: Self.foundations, columns: Self.columns) }

    public func searchMoves(_ state: GameState) -> [Move] {
        legalMoves(state).filter { move in
            guard case let .move(from, index, to) = move else { return true }
            // Moving a card from one card it fits on to another of the same rank only helps to get at the card
            // underneath: worth it when that card can go up.
            if kinds[to] == .tableau, index > 0, Building.anySuit.fits(state.piles[from][index], on: state.piles[from][index - 1]) {
                return state.top(to)?.rank != state.piles[from][index - 1].rank || exposesProgress(state, pile: from, below: index, foundations: Self.foundations)
            }
            return true
        }
    }
}

/// The aces start on the foundations; eight rows of six, built down regardless of suit, one card at a time.
public struct BeleagueredCastle: Rules {
    public var kind: GameKind { .beleagueredCastle }

    // Piles: 0–3 foundations, 4–11 columns.
    static let foundations = 0..<4, columns = 4..<12
    public let kinds: [PileKind] = Array(repeating: .foundation, count: 4) + Array(repeating: .tableau, count: 8)

    public init() {}

    public func deal(seed: UInt64) -> GameState {
        var deck = Deck.shuffled(seed: seed).map { $0.flipped() }
        var piles = [[Card]](repeating: [], count: 12)
        for suit in Suit.allCases {
            let ace = deck.firstIndex { $0.rank == 1 && $0.suit == suit }!
            piles[suit.rawValue] = [deck.remove(at: ace)]
        }
        for (i, card) in deck.enumerated() { piles[4 + i % 8].append(card) }
        return GameState(piles: piles, seed: seed)
    }

    public func layout(wide: Bool) -> TableLayout {
        Layouts.classic(kinds: kinds, left: [], right: wide ? Self.foundations.map { .init($0, label: "A") } : [],
                        columns: Array(Self.columns), wide: wide, minHeight: 4.2)
            .withFoundationsAbove(Self.foundations, wide: wide, columns: 8)
    }

    public func canLift(_ state: GameState, pile: Int, index: Int) -> Bool {
        kinds[pile] == .tableau && Building.anySuit.isRun(state.piles[pile][index...])
    }

    public func canDrop(_ state: GameState, from: Int, index: Int, to: Int) -> Bool {
        let cards = state.piles[from], card = cards[index], count = cards.count - index
        switch kinds[to] {
        case .foundation: return count == 1 && buildsUp(card, on: state.piles[to])
        case .tableau:
            var empty = Self.columns.count { state.piles[$0].isEmpty }
            if state.piles[to].isEmpty { empty -= 1 }
            guard count <= 1 << max(empty, 0) else { return false }
            guard let target = state.top(to) else { return true }
            return Building.anySuit.fits(card, on: target)
        default: return false
        }
    }

    public func canUseStock(_ state: GameState) -> Bool { false }
    public func useStock(_ state: inout GameState) {}
    public func isWon(_ state: GameState) -> Bool { Self.foundations.allSatisfy { state.piles[$0].count == 13 } }

    public func safeAutoMove(_ state: GameState) -> Move? {
        autoMoveToFoundations(state, from: Array(Self.columns), foundations: Self.foundations, building: .anySuit, safeOnly: true)
    }

    public func canAutoFinish(_ state: GameState) -> Bool {
        Self.columns.allSatisfy { Building.anySuit.isRun(state.piles[$0][...]) }
    }

    public func progress(_ state: GameState) -> Double { anySuitProgress(state, foundations: Self.foundations, columns: Self.columns) }

    public func searchMoves(_ state: GameState) -> [Move] {
        legalMoves(state).filter { move in
            guard case let .move(_, index, to) = move else { return true }
            if kinds[to] == .tableau {
                if index == 0 { return !state.piles[to].isEmpty }
                if state.piles[to].isEmpty, to != Self.columns.first(where: { state.piles[$0].isEmpty }) { return false }
            }
            return true
        }
    }
}

func anySuitProgress(_ state: GameState, foundations: Range<Int>, columns: Range<Int>) -> Double {
    var score = Double(foundations.reduce(0) { $0 + state.piles[$1].count }) * 10
    for c in columns {
        let pile = state.piles[c]
        if pile.isEmpty { score += 5 }
        // A card above a lower card of its suit has to move again before that one can go up.
        for i in pile.indices {
            for j in (i + 1)..<pile.count where pile[j].suit == pile[i].suit && pile[j].rank > pile[i].rank { score -= 3 }
        }
        for (a, b) in zip(pile, pile.dropFirst()) where Building.anySuit.fits(b, on: a) { score += 1 }
    }
    return score
}

/// Seven columns of three, built down in alternating colours. The stock deals a card onto every column.
public struct Easthaven: Rules {
    public var kind: GameKind { .easthaven }

    // Piles: 0–3 foundations, 4–10 columns, 11 stock.
    static let foundations = 0..<4, columns = 4..<11, stock = 11
    public let kinds: [PileKind] = Array(repeating: .foundation, count: 4) + Array(repeating: .tableau, count: 7) + [.stock]

    public init() {}

    public func deal(seed: UInt64) -> GameState {
        var deck = Deck.shuffled(seed: seed)
        var piles = [[Card]](repeating: [], count: 12)
        for c in Self.columns { for row in 0..<3 { piles[c].append(deck.removeLast().flipped(row == 2)) } }
        piles[Self.stock] = deck
        return GameState(piles: piles, seed: seed)
    }

    public func layout(wide: Bool) -> TableLayout {
        Layouts.classic(kinds: kinds, left: [.init(Self.stock)], right: Self.foundations.map { .init($0, label: "A") },
                        columns: Array(Self.columns), wide: wide)
    }

    public func canLift(_ state: GameState, pile: Int, index: Int) -> Bool {
        let cards = state.piles[pile]
        switch kinds[pile] {
        case .tableau: return Building.alternateColors.isRun(cards[index...])
        default: return false
        }
    }

    public func canDrop(_ state: GameState, from: Int, index: Int, to: Int) -> Bool {
        let card = state.piles[from][index]
        switch kinds[to] {
        case .foundation: return index == state.piles[from].count - 1 && buildsUp(card, on: state.piles[to])
        case .tableau:
            guard let target = state.top(to) else { return true }
            return Building.alternateColors.fits(card, on: target)
        default: return false
        }
    }

    public func canUseStock(_ state: GameState) -> Bool { !state.piles[Self.stock].isEmpty }

    public func useStock(_ state: inout GameState) {
        for c in Self.columns {
            guard let card = state.piles[Self.stock].popLast() else { break }
            state.piles[c].append(card.flipped())
        }
    }

    public func isWon(_ state: GameState) -> Bool { Self.foundations.allSatisfy { state.piles[$0].count == 13 } }

    public func safeAutoMove(_ state: GameState) -> Move? {
        autoMoveToFoundations(state, from: Array(Self.columns), foundations: Self.foundations, building: .alternateColors, safeOnly: true)
    }

    public func canAutoFinish(_ state: GameState) -> Bool {
        state.piles[Self.stock].isEmpty && Self.columns.allSatisfy { Building.alternateColors.isRun(state.piles[$0][...]) }
    }

    public func searchMoves(_ state: GameState) -> [Move] {
        legalMoves(state).filter { move in
            guard case let .move(from, index, to) = move else { return true }
            if kinds[to] == .tableau {
                if index == 0 { return !state.piles[to].isEmpty }
                if state.piles[from][index - 1].faceUp && Building.alternateColors.fits(state.piles[from][index], on: state.piles[from][index - 1]) { return false }
            }
            return true
        }
    }
}

/// Whether taking the cards from `below` up off `pile` lets the card underneath go to a foundation.
func exposesProgress(_ state: GameState, pile: Int, below index: Int, foundations: Range<Int>) -> Bool {
    guard index > 0 else { return true }
    return foundationFor(state.piles[pile][index - 1], state: state, foundations: foundations) != nil
}
