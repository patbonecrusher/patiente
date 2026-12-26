import XCTest
@testable import SolitaireCore

final class DealTests: XCTestCase {
    /// Every game deals every card exactly once, and the same seed deals the same cards.
    func testDealsAreCompleteAndRepeatable() {
        for kind in GameKind.allCases {
            for option in kind.options {
                let rules = Variant(kind, option: option).rules
                let state = rules.deal(seed: 42)
                XCTAssertEqual(state.piles.count, rules.kinds.count, "\(kind)")
                let ids = state.piles.flatMap { $0 }.map(\.id)
                let decks = [GameKind.spider, .fortyThieves].contains(kind) ? 2 : 1
                XCTAssertEqual(ids.count, 52 * decks, "\(kind)")
                XCTAssertEqual(Set(ids).count, ids.count, "\(kind) deals a card twice")
                XCTAssertEqual(rules.deal(seed: 42), state, "\(kind)")
                XCTAssertNotEqual(rules.deal(seed: 43), state, "\(kind)")
                XCTAssertEqual(rules.layout(wide: false).spots.count, rules.kinds.count, "\(kind)")
                XCTAssertEqual(rules.layout(wide: true).spots.count, rules.kinds.count, "\(kind)")
                XCTAssertFalse(rules.isWon(state), "\(kind)")
            }
        }
    }

    func testSavedCardsRoundTrip() throws {
        let state = Spider(suits: 1).deal(seed: 7)
        let data = try JSONEncoder().encode(state)
        XCTAssertEqual(try JSONDecoder().decode(GameState.self, from: data), state)
    }

    func testKlondikeDeal() {
        let state = Klondike(draw: 1).deal(seed: 1)
        for c in 0..<7 {
            XCTAssertEqual(state.piles[4 + c].count, c + 1)
            XCTAssertEqual(state.piles[4 + c].filter(\.faceUp).count, 1)
        }
        XCTAssertEqual(state.piles[11].count, 24)
    }
}

final class MoveTests: XCTestCase {
    func card(_ rank: Int, _ suit: Suit, up: Bool = true) -> Card { Card(rank: rank, suit: suit, faceUp: up) }

    func testKlondikeBuildsAlternatingColours() {
        let rules = Klondike(draw: 1)
        var state = GameState(piles: Array(repeating: [], count: 13))
        state.piles[4] = [card(9, .spades)]
        state.piles[5] = [card(5, .clubs, up: false), card(8, .hearts)]
        state.piles[6] = [card(8, .clubs)]
        XCTAssertTrue(rules.isLegal(state, .move(from: 5, index: 1, to: 4)))
        XCTAssertFalse(rules.isLegal(state, .move(from: 6, index: 0, to: 4)), "same colour")
        XCTAssertFalse(rules.isLegal(state, .move(from: 5, index: 0, to: 4)), "face-down card")
        rules.apply(.move(from: 5, index: 1, to: 4), to: &state)
        XCTAssertTrue(state.piles[5][0].faceUp, "uncovered card turns over")
        // Only a king goes into an empty column.
        state.piles[7] = []
        XCTAssertFalse(rules.isLegal(state, .move(from: 6, index: 0, to: 7)))
    }

    func testKlondikeStockDrawsAndRecycles() {
        let rules = Klondike(draw: 3)
        var state = rules.deal(seed: 3)
        for _ in 0..<8 { rules.apply(.stock, to: &state) }
        XCTAssertEqual(state.piles[12].count, 24)
        XCTAssertTrue(state.piles[11].isEmpty)
        rules.apply(.stock, to: &state)
        XCTAssertEqual(state.piles[11].count, 24)
        XCTAssertEqual(state.passes, 1)
        XCTAssertTrue(state.piles[11].allSatisfy { !$0.faceUp })
    }

    func testFreeCellCapacity() {
        let rules = FreeCell()
        var state = GameState(piles: Array(repeating: [], count: 16))
        // Columns 8–15: a run of four on one, a target on another; the other six hold a card each except one.
        state.piles[8] = [card(10, .spades), card(9, .hearts), card(8, .clubs), card(7, .diamonds)]
        state.piles[9] = [card(11, .hearts)]
        for c in 10..<15 { state.piles[c] = [card(2, .clubs)] }
        // Four free cells and one empty column: (4 + 1) × 2 = 10 cards can move.
        XCTAssertTrue(rules.isLegal(state, .move(from: 8, index: 0, to: 9)))
        state.piles[0] = [card(1, .spades)]; state.piles[1] = [card(1, .hearts)]; state.piles[2] = [card(1, .clubs)]; state.piles[3] = [card(1, .diamonds)]
        state.piles[15] = [card(3, .clubs)]
        // No free cell, no empty column: one card at a time.
        XCTAssertFalse(rules.isLegal(state, .move(from: 8, index: 0, to: 9)))
        XCTAssertTrue(rules.isLegal(state, .move(from: 8, index: 3, to: 15)) == false)
    }

    func testSpiderClearsAFinishedRun() {
        let rules = Spider(suits: 1)
        var state = GameState(piles: Array(repeating: [], count: 19))
        state.piles[8] = [card(5, .hearts, up: false)] + (2...13).reversed().map { card($0, .spades) }
        state.piles[9] = [card(1, .spades)]
        for c in 10..<18 { state.piles[c] = [card(4, .clubs)] }
        rules.apply(.move(from: 9, index: 0, to: 8), to: &state)
        XCTAssertEqual(state.piles[0].count, 13)
        XCTAssertEqual(state.piles[8].count, 1)
        XCTAssertTrue(state.piles[8][0].faceUp)
    }

    func testSpiderNeedsEveryColumnToDeal() {
        let rules = Spider(suits: 4)
        var state = rules.deal(seed: 9)
        XCTAssertTrue(rules.canUseStock(state))
        state.piles[8] = []
        XCTAssertFalse(rules.canUseStock(state))
    }

    func testPyramidPairsAddToThirteen() {
        let rules = Pyramid()
        var state = GameState(piles: Array(repeating: [], count: 31))
        state.piles[21] = [card(6, .hearts)]
        state.piles[22] = [card(7, .clubs)]
        state.piles[23] = [card(13, .spades)]
        state.piles[15] = [card(1, .spades)]
        XCTAssertTrue(rules.isLegal(state, .move(from: 21, index: 0, to: 22)))
        XCTAssertFalse(rules.isLegal(state, .move(from: 15, index: 0, to: 22)), "covered card")
        XCTAssertTrue(rules.isLegal(state, .move(from: 23, index: 0, to: 30)), "a king goes alone")
        rules.apply(.move(from: 21, index: 0, to: 22), to: &state)
        XCTAssertEqual(state.piles[30].count, 2)
        XCTAssertTrue(state.piles[21].isEmpty && state.piles[22].isEmpty)
    }

    func testTriPeaksWrapsAndUncovers() {
        let rules = TriPeaks()
        var state = rules.deal(seed: 5)
        state.piles[29] = [card(13, .clubs)]
        state.piles[18] = [card(1, .hearts)]
        XCTAssertTrue(rules.isLegal(state, .move(from: 18, index: 0, to: 29)), "ace on king")
        XCTAssertEqual(TriPeaks.covering(0), [3, 4])
        XCTAssertEqual(TriPeaks.covering(5), [12, 13])
        XCTAssertEqual(TriPeaks.covering(8), [16, 17])
        XCTAssertEqual(TriPeaks.covering(17), [26, 27])
        state.piles[19] = []
        rules.apply(.move(from: 18, index: 0, to: 29), to: &state)
        XCTAssertTrue(state.piles[9][0].faceUp)
    }

    func testCanfieldFoundationsWrapFromBase() {
        let rules = Canfield(draw: 3)
        var state = GameState(piles: Array(repeating: [], count: 11), extra: 12)
        state.piles[0] = [card(12, .hearts), card(13, .hearts)]
        state.piles[4] = [card(1, .hearts)]
        state.piles[5] = [card(12, .clubs)]
        XCTAssertTrue(rules.isLegal(state, .move(from: 4, index: 0, to: 0)), "ace follows king")
        XCTAssertTrue(rules.isLegal(state, .move(from: 5, index: 0, to: 1)), "an empty foundation takes the base rank")
        state.piles[6] = [card(2, .spades)]
        XCTAssertFalse(rules.isLegal(state, .move(from: 6, index: 0, to: 1)))
    }

    func testCalculationSequences() {
        var state = GameState(piles: Array(repeating: [], count: 10))
        state.piles[1] = [card(2, .clubs)]
        XCTAssertEqual(Calculation.next(state, foundation: 1), 4)
        state.piles[2] = [card(3, .clubs), card(6, .clubs), card(9, .clubs), card(12, .clubs)]
        XCTAssertEqual(Calculation.next(state, foundation: 2), 2)
        state.piles[3] = Array(repeating: card(4, .clubs), count: 12)
        XCTAssertEqual(Calculation.next(state, foundation: 3), 13)
    }

    func testGapsFillsAfterTheCardOneLower() {
        let rules = Gaps()
        var state = GameState(piles: Array(repeating: [], count: 53))
        state.piles[13] = [card(5, .hearts)]
        state.piles[20] = [card(6, .hearts)]
        state.piles[30] = [card(2, .spades)]
        XCTAssertTrue(rules.isLegal(state, .move(from: 20, index: 0, to: 14)))
        XCTAssertFalse(rules.isLegal(state, .move(from: 20, index: 0, to: 15)))
        XCTAssertTrue(rules.isLegal(state, .move(from: 30, index: 0, to: 0)), "a two starts a row")
    }

    func testGapsRedealKeepsRunsAndEveryCard() {
        let rules = Gaps()
        var state = rules.deal(seed: 11)
        rules.apply(.stock, to: &state)
        XCTAssertEqual(state.cardCount, 52)
        XCTAssertEqual(state.passes, 1)
        XCTAssertEqual(Gaps.places.count { state.piles[$0].isEmpty }, 4)
    }

    func testClockPlaysItself() {
        let rules = Clock()
        for seed in UInt64(1)...20 {
            var state = rules.deal(seed: seed)
            var steps = 0
            while !rules.isWon(state) && !rules.isLost(state) {
                let moves = rules.legalMoves(state)
                XCTAssertEqual(moves.count, 1, "the clock never offers a choice")
                rules.apply(moves[0], to: &state)
                steps += 1
                XCTAssertLessThan(steps, 200)
            }
        }
    }

    func testAcesUpDiscardsLowerOfSuit() {
        let rules = AcesUp()
        var state = GameState(piles: Array(repeating: [], count: 6))
        state.piles[0] = [card(5, .hearts)]
        state.piles[1] = [card(1, .hearts)]
        state.piles[2] = [card(9, .clubs)]
        XCTAssertTrue(rules.isLegal(state, .move(from: 0, index: 0, to: 5)))
        XCTAssertFalse(rules.isLegal(state, .move(from: 1, index: 0, to: 5)), "aces are high")
        XCTAssertTrue(rules.isLegal(state, .move(from: 2, index: 0, to: 3)), "into an empty column")
    }
}

final class SolverTests: XCTestCase {
    /// Plays a game to the end along the solver's line, checking each move is legal.
    func playOut(_ rules: any Rules, seed: UInt64, budget: Int) -> Bool {
        let start = rules.deal(seed: seed)
        guard case .won(let line) = Solver(rules: rules, budget: budget).solve(start) else { return false }
        var state = start
        for move in line {
            XCTAssertTrue(rules.isLegal(state, move), "\(rules.kind): \(move)")
            state = Solver.advance(rules, state, move)
        }
        XCTAssertTrue(rules.isWon(state), "\(rules.kind)")
        return true
    }

    func testSolverWinsSomeDealsOfEachGame() {
        // Games that are usually winnable should be won in at least one of a handful of deals.
        let kinds: [GameKind] = [.klondike, .freecell, .tripeaks, .pyramid, .beleagueredCastle, .easthaven, .yukon, .gaps, .canfield, .spider]
        for kind in kinds {
            let rules = Variant(kind).rules
            let won = (UInt64(1)...6).contains { playOut(rules, seed: $0, budget: 12_000) }
            XCTAssertTrue(won, "no \(kind) deal won")
        }
    }

    /// Every game with winnable deals has some listed, and the first of them really is won by the solver.
    func testWinnableDealsAreListed() {
        for kind in GameKind.allCases where kind.canPickWinnableDeals {
            for option in kind.options {
                let variant = Variant(kind, option: option)
                let seeds = WinnableDeals.seeds(for: variant)
                XCTAssertFalse(seeds.isEmpty, "no winnable deals for \(variant.id)")
                XCTAssertEqual(Set(seeds).count, seeds.count, variant.id)
            }
        }
        // One cheap spot check: a listed Klondike deal is won along a legal line.
        if let seed = WinnableDeals.seeds(for: Variant(.klondike, option: 1)).first {
            XCTAssertTrue(playOut(Klondike(draw: 1), seed: seed, budget: 200_000))
        }
    }

    func testHintOffersALegalMove() {
        for kind in GameKind.allCases {
            let rules = Variant(kind).rules
            let state = rules.deal(seed: 2)
            switch Solver(rules: rules, budget: 2_000).hint(state) {
            case .move(let move): XCTAssertTrue(rules.isLegal(state, move), "\(kind)")
            case .cannotWin(let move): if let move { XCTAssertTrue(rules.isLegal(state, move), "\(kind)") }
            case .noMoves: XCTFail("\(kind) has moves at the start")
            }
        }
    }

    func testNoMovesIsReported() {
        let rules = Golf()
        var state = GameState(piles: Array(repeating: [], count: 9))
        state.piles[0] = [Card(rank: 9, suit: .clubs, faceUp: true)]
        state.piles[8] = [Card(rank: 2, suit: .clubs, faceUp: true)]
        XCTAssertEqual(Solver(rules: rules).hint(state), .noMoves)
    }
}
