import Foundation

public enum Suit: Int, CaseIterable, Codable, Sendable {
    case spades, hearts, diamonds, clubs

    public var isRed: Bool { self == .hearts || self == .diamonds }
    public var symbol: String { ["♠", "♥", "♦", "♣"][rawValue] }
    public var name: String { ["Spades", "Hearts", "Diamonds", "Clubs"][rawValue] }
}

/// One playing card. Two-deck games tell the copies apart by `deck`, so every card in a deal has its own `id`.
public struct Card: Hashable, Sendable, Identifiable {
    /// 1 (ace) to 13 (king).
    public let rank: Int
    public let suit: Suit
    public let deck: Int
    public var faceUp: Bool

    public init(rank: Int, suit: Suit, deck: Int = 0, faceUp: Bool = false) {
        self.rank = rank
        self.suit = suit
        self.deck = deck
        self.faceUp = faceUp
    }

    public var id: Int { deck * 52 + suit.rawValue * 13 + rank - 1 }
    public var isRed: Bool { suit.isRed }

    public var rankLabel: String { Card.rankLabels[rank] }
    public static let rankLabels = ["", "A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]

    /// "Q♥", for tests and debugging.
    public var label: String { rankLabel + suit.symbol }

    func flipped(_ up: Bool = true) -> Card { var c = self; c.faceUp = up; return c }
}

extension Card: Codable {
    // One number per card keeps saved games, which hold every position for undo, small.
    public init(from decoder: Decoder) throws {
        let n = try decoder.singleValueContainer().decode(Int.self)
        let id = n & 0xFFF
        self.init(rank: id % 13 + 1, suit: Suit(rawValue: id % 52 / 13)!, deck: id / 52, faceUp: n & 0x1000 != 0)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(id | (faceUp ? 0x1000 : 0))
    }
}

/// A small, fast random number generator with a seed, so a deal can be replayed exactly.
public struct SeededGenerator: RandomNumberGenerator, Sendable {
    private var state: UInt64

    public init(seed: UInt64) { state = seed }

    // SplitMix64.
    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

public enum Deck {
    /// `decks` full packs (or, for Spider with fewer suits, the same 52 × `decks` cards drawn from fewer suits),
    /// face down and shuffled.
    public static func shuffled(seed: UInt64, decks: Int = 1, suits: [Suit] = Suit.allCases) -> [Card] {
        var cards: [Card] = []
        let copies = decks * 4 / suits.count
        for copy in 0..<copies {
            for suit in suits {
                for rank in 1...13 { cards.append(Card(rank: rank, suit: suit, deck: copy)) }
            }
        }
        var rng = SeededGenerator(seed: seed)
        cards.shuffle(using: &rng)
        return cards
    }
}
