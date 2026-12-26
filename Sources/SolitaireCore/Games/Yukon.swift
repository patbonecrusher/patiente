import Foundation

/// Like Klondike with no stock, but any face-up card can be moved with everything on top of it.
public struct Yukon: Rules {
    public var kind: GameKind { .yukon }

    // Piles: 0–3 foundations, 4–10 columns.
    static let foundations = 0..<4, columns = 4..<11
    public let kinds: [PileKind] = Array(repeating: .foundation, count: 4) + Array(repeating: .tableau, count: 7)

    public init() {}

    public func deal(seed: UInt64) -> GameState {
        var deck = Deck.shuffled(seed: seed)
        var piles = [[Card]](repeating: [], count: 11)
        piles[4] = [deck.removeLast().flipped()]
        for c in 1..<7 {
            for row in 0..<(c + 5) { piles[4 + c].append(deck.removeLast().flipped(row >= c)) }
        }
        return GameState(piles: piles, seed: seed)
    }

    public func layout(wide: Bool) -> TableLayout {
        Layouts.classic(kinds: kinds, left: [], right: wide ? Self.foundations.map { .init($0, label: "A") } : [],
                        columns: Array(Self.columns), wide: wide, columnLabel: "K", minHeight: 4.6)
            .withFoundationsAbove(Self.foundations, wide: wide, columns: 7)
    }

    public func canLift(_ state: GameState, pile: Int, index: Int) -> Bool {
        switch kinds[pile] {
        case .tableau: return state.piles[pile][index].faceUp
        case .foundation: return index == state.piles[pile].count - 1
        default: return false
        }
    }

    public func canDrop(_ state: GameState, from: Int, index: Int, to: Int) -> Bool {
        let card = state.piles[from][index]
        switch kinds[to] {
        case .foundation: return index == state.piles[from].count - 1 && kinds[from] != .foundation && buildsUp(card, on: state.piles[to])
        case .tableau:
            guard let target = state.top(to) else { return card.rank == 13 }
            return Building.alternateColors.fits(card, on: target)
        default: return false
        }
    }

    public func canUseStock(_ state: GameState) -> Bool { false }
    public func useStock(_ state: inout GameState) {}
    public func isWon(_ state: GameState) -> Bool { Self.foundations.allSatisfy { state.piles[$0].count == 13 } }

    public func safeAutoMove(_ state: GameState) -> Move? {
        autoMoveToFoundations(state, from: Array(Self.columns), foundations: Self.foundations, building: .alternateColors, safeOnly: true)
    }

    public func canAutoFinish(_ state: GameState) -> Bool {
        Self.columns.allSatisfy { Building.alternateColors.isRun(state.piles[$0][...]) }
    }

    public func searchMoves(_ state: GameState) -> [Move] {
        legalMoves(state).filter { move in
            guard case let .move(from, index, to) = move else { return true }
            if kinds[from] == .foundation { return false }
            if kinds[to] == .tableau {
                if index == 0 { return !state.piles[to].isEmpty }
                // Any face-up card moves, so only skip taking a card off one it already fits on.
                let below = state.piles[from][index - 1]
                return !(below.faceUp && Building.alternateColors.fits(state.piles[from][index], on: below))
            }
            return true
        }
    }
}

extension TableLayout {
    /// For games with no stock: in a tall table the foundations sit in a row above the columns, centred.
    func withFoundationsAbove(_ foundations: Range<Int>, wide: Bool, columns: Int) -> TableLayout {
        guard !wide else { return self }
        var layout = self
        let start = 0.05 + Double(columns - foundations.count) * Layouts.pitch / 2
        for (i, f) in foundations.enumerated() {
            layout.spots[f] = PileSpot(.foundation, x: start + Double(i) * Layouts.pitch, y: 0.03, label: "A")
        }
        for i in layout.spots.indices where layout.spots[i].kind == .tableau { layout.spots[i].y = Layouts.rowPitch }
        layout.height += Layouts.rowPitch
        return layout
    }
}
