import Foundation

/// Four columns. Throw out any top card when a higher card of its suit shows on another column, until only the
/// four aces are left.
public struct AcesUp: Rules {
    public var kind: GameKind { .acesUp }

    // Piles: 0–3 columns, 4 stock, 5 discard.
    static let columns = 0..<4, stock = 4, discard = 5
    public let kinds: [PileKind] = Array(repeating: .tableau, count: 4) + [.stock, .discard]

    public init() {}

    /// Aces count high.
    static func value(_ card: Card) -> Int { card.rank == 1 ? 14 : card.rank }

    public func deal(seed: UInt64) -> GameState {
        var deck = Deck.shuffled(seed: seed)
        var piles = [[Card]](repeating: [], count: 6)
        for c in Self.columns { piles[c] = [deck.removeLast().flipped()] }
        piles[Self.stock] = deck
        return GameState(piles: piles, seed: seed)
    }

    public func layout(wide: Bool) -> TableLayout {
        var spots = kinds.map { PileSpot($0, x: 0, y: 0) }
        let left = 1.2
        spots[Self.stock] = PileSpot(.stock, x: 0.05, y: 0.03)
        for c in Self.columns { spots[c] = PileSpot(.tableau, x: left + Double(c) * Layouts.pitch, y: 0.03, fan: .down) }
        spots[Self.discard] = PileSpot(.discard, x: left + 4 * Layouts.pitch + 0.1, y: 0.03)
        return TableLayout(spots: spots, width: left + 5 * Layouts.pitch + 0.1, height: 4.4)
    }

    func canDiscard(_ state: GameState, _ pile: Int) -> Bool {
        guard let card = state.top(pile) else { return false }
        return Self.columns.contains { c in
            c != pile && state.top(c).map { $0.suit == card.suit && Self.value($0) > Self.value(card) } ?? false
        }
    }

    public func canLift(_ state: GameState, pile: Int, index: Int) -> Bool {
        kinds[pile] == .tableau && index == state.piles[pile].count - 1
    }

    public func canDrop(_ state: GameState, from: Int, index: Int, to: Int) -> Bool {
        switch kinds[to] {
        case .discard: return canDiscard(state, from)
        case .tableau: return state.piles[to].isEmpty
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

    public func settle(_ state: inout GameState) {}

    public func isWon(_ state: GameState) -> Bool { state.piles[Self.discard].count == 48 }

    public func safeAutoMove(_ state: GameState) -> Move? { nil }

    public func progress(_ state: GameState) -> Double {
        var score = Double(state.piles[Self.discard].count) * 10
        for c in Self.columns {
            if let first = state.piles[c].first, first.rank == 1 { score += 6 }
            if state.piles[c].isEmpty { score += 4 }
        }
        return score
    }

    public func searchMoves(_ state: GameState) -> [Move] {
        legalMoves(state).filter { move in
            guard case let .move(from, _, to) = move else { return true }
            // Moving the only card of a column to an empty one changes nothing.
            if kinds[to] == .tableau, state.piles[from].count == 1 { return false }
            if kinds[to] == .tableau, to != Self.columns.first(where: { state.piles[$0].isEmpty }) { return false }
            return true
        }
    }
}

/// A game of pure chance: turn a card and put it under the hour it names, then turn the next card from that hour.
/// Win by turning every card before the fourth king.
public struct Clock: Rules {
    public var kind: GameKind { .clock }

    // Piles: 0–11 the hours (ace is one o'clock, queen twelve), 12 the kings in the middle, 13 the card in hand.
    // `extra` is the pile the next card is turned from.
    static let hours = 0..<12, center = 12, hand = 13
    public let kinds: [PileKind] = Array(repeating: .tableau, count: 13) + [.hand]

    public init() {}

    static func home(_ card: Card) -> Int { card.rank == 13 ? center : card.rank - 1 }

    public func deal(seed: UInt64) -> GameState {
        var deck = Deck.shuffled(seed: seed)
        var piles = [[Card]](repeating: [], count: 14)
        for i in 0..<52 { piles[i % 13].append(deck.removeLast()) }
        var state = GameState(piles: piles, extra: Self.center, seed: seed)
        turnNext(&state)
        return state
    }

    public func layout(wide: Bool) -> TableLayout {
        var spots = kinds.map { PileSpot($0, x: 0, y: 0) }
        let radiusX = 2.75, radiusY = 2.2, cx = 3.3, cy = 2.7
        for h in Self.hours {
            let angle = Double(h + 1) / 12 * 2 * .pi
            spots[h] = PileSpot(.tableau, x: cx + radiusX * sin(angle) - 0.5, y: cy - radiusY * cos(angle) - 0.5,
                                fan: .down, bottom: cy - radiusY * cos(angle) + 0.66, label: Card.rankLabels[h + 1])
        }
        spots[Self.center] = PileSpot(.tableau, x: cx - 0.5, y: cy - 0.55, fan: .down, bottom: cy + 0.61, label: "K")
        if wide {
            spots[Self.hand] = PileSpot(.hand, x: 7.15, y: cy - 0.5)
            return TableLayout(spots: spots, width: 8.25, height: 5.5)
        }
        spots[Self.hand] = PileSpot(.hand, x: cx - 0.5, y: 5.75)
        return TableLayout(spots: spots, width: 6.65, height: 6.8)
    }

    public func canLift(_ state: GameState, pile: Int, index: Int) -> Bool { pile == Self.hand && !state.piles[pile].isEmpty }

    public func canDrop(_ state: GameState, from: Int, index: Int, to: Int) -> Bool {
        from == Self.hand && to == Self.home(state.piles[from][index])
    }

    /// The card goes face up underneath the hour's pile, and the next card comes from that hour.
    public func place(_ state: inout GameState, from: Int, index: Int, to: Int) {
        guard let card = state.piles[from].popLast() else { return }
        state.piles[to].insert(card.flipped(), at: 0)
        state.extra = to
    }

    /// There is no stock: the next card turns over by itself.
    public func canUseStock(_ state: GameState) -> Bool { false }
    public func useStock(_ state: inout GameState) {}

    /// Turns the next card from the current hour into the hand.
    func turnNext(_ state: inout GameState) {
        guard state.piles[Self.hand].isEmpty, !isLost(state),
              let i = state.piles[state.extra].lastIndex(where: { !$0.faceUp }) else { return }
        let card = state.piles[state.extra].remove(at: i)
        state.piles[Self.hand] = [card.flipped()]
    }

    public func settle(_ state: inout GameState) { turnNext(&state) }

    public func isWon(_ state: GameState) -> Bool { state.piles.allSatisfy { $0.allSatisfy(\.faceUp) } && state.piles[Self.hand].isEmpty }

    public func isLost(_ state: GameState) -> Bool {
        state.piles[Self.center].count { $0.faceUp } == 4 && !isWon(state)
    }

    public func progress(_ state: GameState) -> Double { Double(state.piles.reduce(0) { $0 + $1.count(where: \.faceUp) }) }
}

/// Fifty-two cards in four rows with the aces taken out, leaving gaps. Fill a gap with the card one higher, in the
/// same suit, than the card to its left, until each row runs from two to king in one suit.
public struct Gaps: Rules {
    public var kind: GameKind { .gaps }

    // Piles: 0–51 the places, row by row; 52 the aces, out of play. Two redeals.
    static let places = 0..<52, aces = 52
    static let redeals = 2
    public let kinds: [PileKind] = Array(repeating: .slot, count: 52) + [.discard]
    public var tapNeedsSingleTarget: Bool { true }

    public init() {}

    public func deal(seed: UInt64) -> GameState {
        let deck = Deck.shuffled(seed: seed).map { $0.flipped() }
        var piles = [[Card]](repeating: [], count: 53)
        for (i, card) in deck.enumerated() {
            if card.rank == 1 { piles[Self.aces].append(card) } else { piles[i] = [card] }
        }
        return GameState(piles: piles, seed: seed)
    }

    public func layout(wide: Bool) -> TableLayout {
        var spots = kinds.map { PileSpot($0, x: 0, y: 0, outline: true) }
        spots[Self.aces].hidden = true
        for p in Self.places {
            let row = p / 13, column = p % 13
            if wide {
                spots[p] = PileSpot(.slot, x: 0.05 + Double(column) * 1.06, y: 0.03 + Double(row) * 1.08)
            } else {
                // Rows become columns, read top to bottom, each card overlapping the one before by half.
                spots[p] = PileSpot(.slot, x: 0.05 + Double(row) * 1.1, y: 0.03 + Double(column) * 0.42)
            }
        }
        return wide ? TableLayout(spots: spots, width: 13 * 1.06 + 0.04, height: 4 * 1.08 + 0.02)
                    : TableLayout(spots: spots, width: 4 * 1.1, height: 12 * 0.42 + 1.06)
    }

    /// The place before this one in its row, or nil at the start of a row.
    static func previous(_ place: Int) -> Int? { place % 13 == 0 ? nil : place - 1 }

    public func canLift(_ state: GameState, pile: Int, index: Int) -> Bool { kinds[pile] == .slot && !state.piles[pile].isEmpty }

    public func canDrop(_ state: GameState, from: Int, index: Int, to: Int) -> Bool {
        guard kinds[to] == .slot, state.piles[to].isEmpty else { return false }
        let card = state.piles[from][index]
        guard let before = Self.previous(to) else { return card.rank == 2 }
        guard let left = state.top(before) else { return false }
        return left.suit == card.suit && card.rank == left.rank + 1
    }

    /// How many cards at the start of `row` are already in place: a two, then the three of its suit, and so on.
    static func settled(_ state: GameState, row: Int) -> Int {
        var count = 0
        let start = row * 13
        guard let two = state.top(start), two.rank == 2 else { return 0 }
        while count < 12, let card = state.top(start + count), card.suit == two.suit, card.rank == count + 2 { count += 1 }
        return count
    }

    /// Redeal: every card not yet in place is shuffled and dealt again, with a gap just after each row's run.
    public func canUseStock(_ state: GameState) -> Bool { state.passes < Self.redeals && !isWon(state) }

    public func useStock(_ state: inout GameState) {
        var loose: [Card] = []
        var free: [Int] = []
        for row in 0..<4 {
            let kept = Self.settled(state, row: row)
            for column in kept..<13 {
                let p = row * 13 + column
                loose += state.piles[p]
                state.piles[p] = []
                if column > kept { free.append(p) }
            }
        }
        var rng = SeededGenerator(seed: state.seed &+ UInt64(state.passes + 1) &* 0x9E37_79B9)
        loose.shuffle(using: &rng)
        for (p, card) in zip(free, loose) { state.piles[p] = [card] }
        state.passes += 1
    }

    public func settle(_ state: inout GameState) {}

    public func isWon(_ state: GameState) -> Bool { (0..<4).allSatisfy { Self.settled(state, row: $0) == 12 } }

    public func progress(_ state: GameState) -> Double {
        var score = 0.0
        for row in 0..<4 { score += Double(Self.settled(state, row: row)) * 10 }
        // A gap after a king is wasted.
        for p in Self.places where state.piles[p].isEmpty {
            if let before = Self.previous(p), state.top(before)?.rank == 13 { score -= 4 }
        }
        return score - Double(state.passes) * 15
    }

    public func searchMoves(_ state: GameState) -> [Move] {
        legalMoves(state).filter { move in
            guard case let .move(from, _, to) = move else { return true }
            // A two already starting a row stays put.
            if from % 13 == 0, to % 13 == 0 { return false }
            return true
        }
    }
}

/// Four foundations built up by ones, twos, threes and fours, suits ignored. Each card from the stock goes onto a
/// foundation or one of four waste piles, whose top cards can go to the foundations later.
public struct Calculation: Rules {
    public var kind: GameKind { .calculation }

    // Piles: 0–3 foundations (starting A, 2, 3, 4), 4–7 waste piles, 8 stock, 9 the card in hand.
    static let foundations = 0..<4, wastes = 4..<8, stock = 8, hand = 9
    public let kinds: [PileKind] = Array(repeating: .foundation, count: 4) + Array(repeating: .tableau, count: 4) + [.stock, .hand]

    public init() {}

    /// The rank foundation `f` needs next, or nil once it reaches the king.
    static func next(_ state: GameState, foundation f: Int) -> Int? {
        let count = state.piles[f].count
        guard count < 13 else { return nil }
        let step = f + 1
        return ((count + 1) * step - 1) % 13 + 1
    }

    public func deal(seed: UInt64) -> GameState {
        var deck = Deck.shuffled(seed: seed)
        var piles = [[Card]](repeating: [], count: 10)
        for f in Self.foundations {
            // The first ace, two, three and four of any suits; take the clubs-first match for a fixed deal.
            let i = deck.lastIndex { $0.rank == f + 1 }!
            piles[f] = [deck.remove(at: i).flipped()]
        }
        piles[Self.stock] = deck
        return GameState(piles: piles, seed: seed)
    }

    public func layout(wide: Bool) -> TableLayout {
        var spots = kinds.map { PileSpot($0, x: 0, y: 0) }
        let left = 1.3
        for f in Self.foundations { spots[f] = PileSpot(.foundation, x: left + Double(f) * Layouts.pitch, y: 0.03) }
        for (i, w) in Self.wastes.enumerated() { spots[w] = PileSpot(.tableau, x: left + Double(i) * Layouts.pitch, y: Layouts.rowPitch, fan: .down) }
        spots[Self.stock] = PileSpot(.stock, x: 0.05, y: 0.03)
        spots[Self.hand] = PileSpot(.hand, x: 0.05, y: Layouts.rowPitch)
        return TableLayout(spots: spots, width: left + 4 * Layouts.pitch, height: 4.6)
    }

    public func canLift(_ state: GameState, pile: Int, index: Int) -> Bool {
        switch kinds[pile] {
        case .hand, .tableau: return index == state.piles[pile].count - 1
        default: return false
        }
    }

    public func canDrop(_ state: GameState, from: Int, index: Int, to: Int) -> Bool {
        let card = state.piles[from][index]
        switch kinds[to] {
        case .foundation: return Self.next(state, foundation: to) == card.rank
        case .tableau: return from == Self.hand
        default: return false
        }
    }

    /// Turns the next card into the hand, once the last one has been placed.
    public func canUseStock(_ state: GameState) -> Bool { state.piles[Self.hand].isEmpty && !state.piles[Self.stock].isEmpty }

    public func useStock(_ state: inout GameState) {
        if let card = state.piles[Self.stock].popLast() { state.piles[Self.hand] = [card.flipped()] }
    }

    public func settle(_ state: inout GameState) {}

    public func isWon(_ state: GameState) -> Bool { Self.foundations.allSatisfy { state.piles[$0].count == 13 } }

    /// Any card that a foundation wants: nothing else can use it.
    public func safeAutoMove(_ state: GameState) -> Move? {
        for pile in Self.wastes {
            guard let card = state.top(pile) else { continue }
            if let f = Self.foundations.first(where: { Self.next(state, foundation: $0) == card.rank }) {
                return .move(from: pile, index: state.piles[pile].count - 1, to: f)
            }
        }
        return nil
    }

    public func preference(_ state: GameState, to: Int) -> Int {
        // A tapped card goes to a foundation if it can; otherwise the waste pile it buries least.
        kinds[to] == .foundation ? 0 : 1 + state.piles[to].count
    }

    public func progress(_ state: GameState) -> Double {
        var score = Double(Self.foundations.reduce(0) { $0 + state.piles[$1].count }) * 10
        for w in Self.wastes {
            let pile = state.piles[w]
            // Waste piles that go down in the order they will be wanted are fine; others bury cards.
            for (a, b) in zip(pile, pile.dropFirst()) where b.rank >= a.rank { score -= 3 }
            score -= Double(pile.count) * 0.5
        }
        return score
    }
}
