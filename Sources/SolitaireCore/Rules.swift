import Foundation

/// Everything on the table: one array of cards per pile, bottom card first. What each pile is depends on the game
/// (see each game's `layout`).
public struct GameState: Hashable, Codable, Sendable {
    public var piles: [[Card]]
    /// How many times the stock has been turned over, or the cards redealt.
    public var passes = 0
    /// One number a game may keep for itself: Canfield's foundation base rank, the Clock's current hour.
    public var extra = 0
    /// For games that shuffle again during play (Gaps).
    public var seed: UInt64 = 0

    public init(piles: [[Card]], passes: Int = 0, extra: Int = 0, seed: UInt64 = 0) {
        self.piles = piles
        self.passes = passes
        self.extra = extra
        self.seed = seed
    }

    public func top(_ pile: Int) -> Card? { piles[pile].last }
    public var cardCount: Int { piles.reduce(0) { $0 + $1.count } }
}

/// What the player does: move the cards from `index` up off the top of pile `from` onto pile `to`, or use the stock
/// (deal, turn over, redeal, depending on the game).
public enum Move: Hashable, Codable, Sendable {
    case move(from: Int, index: Int, to: Int)
    case stock
}

public enum PileKind: String, Codable, Sendable {
    case tableau, foundation, cell, stock, waste, reserve, discard
    /// A fixed place for one card (Pyramid, TriPeaks, Gaps).
    case slot
    /// The card the Clock or Calculation player is holding.
    case hand
}

/// How the cards of a pile are spread out.
public enum Fan: Sendable, Equatable {
    case none
    /// Each card a little below the one beneath it.
    case down
    /// Each card a little to the right.
    case right
    /// Only the top `n` cards spread out, to the right or downwards (a waste pile when drawing three).
    case topRight(Int)
    case topDown(Int)
}

/// Where a pile sits, in card widths across and card heights down from the top left of the table.
public struct PileSpot: Sendable {
    public var kind: PileKind
    public var x: Double
    public var y: Double
    public var fan: Fan
    /// How far down (in card heights) a downward fan may reach before it squeezes up. Nil: the bottom of the table.
    public var bottom: Double?
    /// Not drawn: cards that have left play.
    public var hidden: Bool
    /// Drawn in an empty space: "A", "K", a clock hour.
    public var label: String?
    /// Draw the outline of the empty space. Off for piles stacked on top of one another.
    public var outline: Bool

    public init(_ kind: PileKind, x: Double, y: Double, fan: Fan = .none, bottom: Double? = nil, hidden: Bool = false, label: String? = nil, outline: Bool = true) {
        self.kind = kind
        self.x = x
        self.y = y
        self.fan = fan
        self.bottom = bottom
        self.hidden = hidden
        self.label = label
        self.outline = outline
    }
}

public struct TableLayout: Sendable {
    public var spots: [PileSpot]
    /// The space the piles need, in card widths and card heights, leaving room for downward fans to grow.
    public var width: Double
    public var height: Double

    public init(spots: [PileSpot], width: Double, height: Double) {
        self.spots = spots
        self.width = width
        self.height = height
    }
}

/// The game being played, and the option it is played with.
public struct Variant: Hashable, Codable, Sendable, Identifiable {
    public let kind: GameKind
    /// Cards drawn at a time (Klondike, Canfield) or suits used (Spider). 0 for games with no option.
    public let option: Int

    public init(_ kind: GameKind, option: Int = 0) {
        self.kind = kind
        self.option = kind.options.contains(option) ? option : kind.defaultOption
    }

    public var id: String { option == 0 ? kind.rawValue : "\(kind.rawValue)-\(option)" }
    public var rules: any Rules { kind.makeRules(option) }
}

public enum GameKind: String, CaseIterable, Codable, Sendable, Identifiable {
    case klondike, spider, freecell, pyramid, tripeaks, golf, yukon, fortyThieves, canfield, scorpion
    case bakersDozen, acesUp, clock, beleagueredCastle, gaps, easthaven, calculation

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .klondike: "Klondike"
        case .spider: "Spider"
        case .freecell: "FreeCell"
        case .pyramid: "Pyramid"
        case .tripeaks: "TriPeaks"
        case .golf: "Golf"
        case .yukon: "Yukon"
        case .fortyThieves: "Forty Thieves"
        case .canfield: "Canfield"
        case .scorpion: "Scorpion"
        case .bakersDozen: "Baker's Dozen"
        case .acesUp: "Aces Up"
        case .clock: "Clock"
        case .beleagueredCastle: "Beleaguered Castle"
        case .gaps: "Gaps"
        case .easthaven: "Easthaven"
        case .calculation: "Calculation"
        }
    }

    /// The choices offered for the option: cards drawn, or suits in play.
    public var options: [Int] {
        switch self {
        case .klondike: [1, 3]
        case .canfield: [3, 1]
        case .spider: [1, 2, 4]
        default: [0]
        }
    }

    public var defaultOption: Int {
        switch self {
        case .klondike: 1
        case .canfield: 3
        case .spider: 1
        default: 0
        }
    }

    public func makeRules(_ option: Int) -> any Rules {
        switch self {
        case .klondike: Klondike(draw: option == 3 ? 3 : 1)
        case .spider: Spider(suits: [1, 2, 4].contains(option) ? option : 1)
        case .freecell: FreeCell()
        case .pyramid: Pyramid()
        case .tripeaks: TriPeaks()
        case .golf: Golf()
        case .yukon: Yukon()
        case .fortyThieves: FortyThieves()
        case .canfield: Canfield(draw: option == 1 ? 1 : 3)
        case .scorpion: Scorpion()
        case .bakersDozen: BakersDozen()
        case .acesUp: AcesUp()
        case .clock: Clock()
        case .beleagueredCastle: BeleagueredCastle()
        case .gaps: Gaps()
        case .easthaven: Easthaven()
        case .calculation: Calculation()
        }
    }
}

/// The rules of one game. Most of the behaviour has defaults (below) built from the few things each game says:
/// what can be picked up, where it can go, what the stock does and when the game is won.
public protocol Rules: Sendable {
    var kind: GameKind { get }
    /// What each pile is, in the order of `GameState.piles`.
    var kinds: [PileKind] { get }
    func deal(seed: UInt64) -> GameState
    /// `wide`: the table is wider than tall, so side columns can hold what otherwise sits in a row along the top.
    func layout(wide: Bool) -> TableLayout

    /// Whether the cards from `index` to the top of `pile` can be picked up together.
    func canLift(_ state: GameState, pile: Int, index: Int) -> Bool
    /// Whether the cards picked up from `from` at `index` can be put on `to`.
    func canDrop(_ state: GameState, from: Int, index: Int, to: Int) -> Bool
    func canUseStock(_ state: GameState) -> Bool
    func useStock(_ state: inout GameState)
    /// Puts the cards on their new pile. Most games just move them; some (Pyramid) do more.
    func place(_ state: inout GameState, from: Int, index: Int, to: Int)
    /// What happens on its own after every move: turning up uncovered cards, clearing finished runs.
    func settle(_ state: inout GameState)
    func isWon(_ state: GameState) -> Bool
    /// The game is over and cannot be won (only the Clock, which plays itself, can say this for certain).
    func isLost(_ state: GameState) -> Bool
    /// A move to the foundations that can never hurt, played for the player when they ask for that.
    func safeAutoMove(_ state: GameState) -> Move?
    /// Higher is closer to winning. Guides the hint and the solver.
    func progress(_ state: GameState) -> Double
    /// Whether the rest of the game can be played out to the foundations without the player.
    func canAutoFinish(_ state: GameState) -> Bool
    /// Moves worth considering when searching, a subset of the legal ones (no pointless shuffles).
    func searchMoves(_ state: GameState) -> [Move]
    /// Where a tapped card goes when there is more than one choice. Lower ranks first.
    func preference(_ state: GameState, to: Int) -> Int
    /// Tapping a card moves it straight away, rather than selecting it, only when it has a single destination.
    var tapNeedsSingleTarget: Bool { get }
    /// Whether the number of passes through the stock limits the game. When it does not, positions that differ
    /// only in the pass count are the same to the solver.
    var passesMatter: Bool { get }
}

// MARK: - Defaults

extension Rules {
    public var tapNeedsSingleTarget: Bool { false }
    public var passesMatter: Bool { true }

    /// Identifies a position for the solver.
    public func searchKey(_ state: GameState) -> Int {
        var hasher = Hasher()
        hasher.combine(state.piles)
        hasher.combine(state.extra)
        if passesMatter { hasher.combine(state.passes) }
        return hasher.finalize()
    }

    public func place(_ state: inout GameState, from: Int, index: Int, to: Int) {
        let moving = state.piles[from][index...]
        state.piles[to].append(contentsOf: moving.map { $0.flipped() })
        state.piles[from].removeSubrange(index...)
    }

    public func settle(_ state: inout GameState) { flipTops(&state, kinds: [.tableau]) }
    public func isLost(_ state: GameState) -> Bool { false }
    public func safeAutoMove(_ state: GameState) -> Move? { nil }
    public func canAutoFinish(_ state: GameState) -> Bool { false }

    public func progress(_ state: GameState) -> Double {
        var score = 0.0
        for (i, pile) in state.piles.enumerated() {
            switch kinds[i] {
            case .foundation, .discard: score += Double(pile.count) * 10
            case .tableau: score -= Double(pile.count { !$0.faceUp }) * 4 + (pile.isEmpty ? -3 : 0)
            default: break
            }
        }
        return score
    }

    public func preference(_ state: GameState, to: Int) -> Int {
        switch kinds[to] {
        case .foundation, .discard: return 0
        case .tableau, .slot, .waste: return state.piles[to].isEmpty ? 2 : 1
        case .cell: return 3
        default: return 4
        }
    }

    /// Every legal move.
    public func legalMoves(_ state: GameState) -> [Move] {
        var moves: [Move] = []
        for from in state.piles.indices {
            let pile = state.piles[from]
            for index in pile.indices.reversed() where canLift(state, pile: from, index: index) {
                for to in state.piles.indices where to != from && canDrop(state, from: from, index: index, to: to) {
                    moves.append(.move(from: from, index: index, to: to))
                }
            }
        }
        if canUseStock(state) { moves.append(.stock) }
        return moves
    }

    public func searchMoves(_ state: GameState) -> [Move] {
        legalMoves(state).filter { move in
            guard case let .move(from, index, to) = move else { return true }
            let pile = state.piles[from]
            // Moving a whole pile of face-up cards into an empty space of the same kind changes nothing.
            if index == 0, state.piles[to].isEmpty, kindOf(from) == kindOf(to), pile.allSatisfy(\.faceUp) { return false }
            return true
        }
    }

    public func isLegal(_ state: GameState, _ move: Move) -> Bool {
        switch move {
        case .stock: return canUseStock(state)
        case let .move(from, index, to):
            guard state.piles.indices.contains(from), state.piles.indices.contains(to), from != to,
                  state.piles[from].indices.contains(index) else { return false }
            return canLift(state, pile: from, index: index) && canDrop(state, from: from, index: index, to: to)
        }
    }

    /// Plays a move and whatever follows from it on its own.
    public func apply(_ move: Move, to state: inout GameState) {
        switch move {
        case .stock: useStock(&state)
        case let .move(from, index, to): place(&state, from: from, index: index, to: to)
        }
        settle(&state)
    }

    public func applying(_ move: Move, to state: GameState) -> GameState {
        var next = state
        apply(move, to: &next)
        return next
    }

    public func kindOf(_ pile: Int) -> PileKind { kinds[pile] }

    /// Turns up the top card of every pile of those kinds.
    public func flipTops(_ state: inout GameState, kinds: Set<PileKind>) {
        for i in state.piles.indices where kinds.contains(self.kinds[i]) {
            if let last = state.piles[i].last, !last.faceUp { state.piles[i][state.piles[i].count - 1].faceUp = true }
        }
    }
}

// MARK: - Shared building blocks

/// How tableau cards are built on one another.
public enum Building: Sendable {
    case alternateColors, sameSuit, anySuit

    /// Whether `card` can go on `target` (one rank lower, by this building rule). `wrap` lets an ace hold a king.
    public func fits(_ card: Card, on target: Card, wrap: Bool = false) -> Bool {
        let lower = card.rank == target.rank - 1 || (wrap && target.rank == 1 && card.rank == 13)
        guard lower else { return false }
        switch self {
        case .alternateColors: return card.isRed != target.isRed
        case .sameSuit: return card.suit == target.suit
        case .anySuit: return true
        }
    }

    /// Whether `cards` is a run built down by this rule, all face up.
    public func isRun(_ cards: ArraySlice<Card>, wrap: Bool = false) -> Bool {
        guard cards.allSatisfy(\.faceUp) else { return false }
        return zip(cards, cards.dropFirst()).allSatisfy { fits($1, on: $0, wrap: wrap) }
    }
}

/// A foundation built up in suit from the ace. `card` can go on `pile`.
func buildsUp(_ card: Card, on pile: [Card]) -> Bool {
    guard let top = pile.last else { return card.rank == 1 }
    return top.suit == card.suit && card.rank == top.rank + 1
}

/// Whether moving `card` to the foundation can never cost the player anything: no card still in play could need to
/// go on it.
func isSafeForFoundation(_ card: Card, foundations: [[Card]], building: Building) -> Bool {
    if card.rank <= 2 { return true }
    func lowest(of suits: [Suit], copies: Int) -> Int {
        suits.map { s -> Int in
            let heights = foundations.filter { $0.first?.suit == s }.map(\.count)
            return heights.count < copies ? 0 : heights.min() ?? 0
        }.min() ?? 0
    }
    let copies = max(1, foundations.count / 4)
    switch building {
    case .alternateColors:
        let others = Suit.allCases.filter { $0.isRed != card.isRed }
        return lowest(of: others, copies: copies) >= card.rank - 1
    case .sameSuit:
        // Only a card of the same suit, one lower, could go on it; with two decks the other copy may need it.
        return copies == 1 || lowest(of: [card.suit], copies: copies) >= card.rank - 1
    case .anySuit:
        return lowest(of: Suit.allCases, copies: copies) >= card.rank - 1
    }
}

/// For games built in suit from the ace onto foundations: a foundation that takes the top card of `pile`.
func foundationFor(_ card: Card, state: GameState, foundations: Range<Int>) -> Int? {
    foundations.first { buildsUp(card, on: state.piles[$0]) }
}
