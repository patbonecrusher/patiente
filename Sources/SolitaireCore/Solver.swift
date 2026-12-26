import Foundation

/// Searches ahead for a way to win. Used for hints, and by `Tools/Bench` to find the deals in `winnable.json`.
public struct Solver: Sendable {
    public enum Outcome: Sendable, Equatable {
        /// A winning line from the position.
        case won([Move])
        /// Every position reachable was tried and none wins.
        case lost
        /// The search ran out of time or positions before finding an answer.
        case unknown
    }

    public let rules: any Rules
    /// How many positions to look at before giving up.
    public var budget: Int
    /// Skip moves that look pointless. Faster, but then running out of moves does not prove the game is lost.
    public var pruned = true

    public init(rules: any Rules, budget: Int = 30_000, pruned: Bool = true) {
        self.rules = rules
        self.budget = budget
        self.pruned = pruned
    }

    /// Searches in rounds: first trusting the move ordering, then a few times more with the ordering shaken up a
    /// little. A search that goes wrong early can waste its whole budget; starting again usually does better.
    public func solve(_ start: GameState, deadline: Date = .distantFuture, cancelled: @Sendable () -> Bool = { false }) -> Outcome {
        let shares = budget >= 8_000 ? [0.25, 0.15, 0.15, 0.2, 0.25] : [1.0]
        var outcome = Outcome.unknown
        for (round, share) in shares.enumerated() {
            outcome = search(start, budget: Int(Double(budget) * share), jitter: round == 0 ? nil : UInt64(round) &* 0x9E37_79B9_7F4A_7C15,
                             deadline: deadline, cancelled: cancelled)
            if outcome != .unknown || Date() > deadline || cancelled() { return outcome }
        }
        return outcome
    }

    /// Depth-first, best-looking move first, never visiting a position twice.
    func search(_ start: GameState, budget: Int, jitter: UInt64?, deadline: Date, cancelled: @Sendable () -> Bool) -> Outcome {
        if rules.isWon(start) { return .won([]) }
        var rng = jitter.map(SeededGenerator.init(seed:))
        var seen: Set<Int> = [rules.searchKey(start)]
        struct Frame { var state: GameState; var moves: [Move]; var next: Int }
        var stack = [Frame(state: start, moves: ordered(start, rng: &rng), next: 0)]
        var path: [Move] = []
        var visited = 0
        var exhausted = true

        while var frame = stack.last {
            if frame.next >= frame.moves.count {
                stack.removeLast()
                if !path.isEmpty { path.removeLast() }
                continue
            }
            let move = frame.moves[frame.next]
            frame.next += 1
            stack[stack.count - 1] = frame

            let next = Solver.advance(rules, frame.state, move)
            guard seen.insert(rules.searchKey(next)).inserted else { continue }
            visited += 1
            if rules.isWon(next) { return .won(path + [move]) }
            if visited >= budget || (visited & 1023 == 0 && (Date() > deadline || cancelled())) {
                exhausted = false
                break
            }
            if rules.isLost(next) { continue }
            path.append(move)
            stack.append(Frame(state: next, moves: ordered(next, rng: &rng), next: 0))
        }
        return exhausted ? .lost : .unknown
    }

    /// Plays a move and then every safe move to the foundations, which never hurt and keep the search short.
    /// Replaying a solution needs the same steps.
    public static func advance(_ rules: any Rules, _ state: GameState, _ move: Move) -> GameState {
        var next = rules.applying(move, to: state)
        var guardCount = 0
        while let auto = rules.safeAutoMove(next), guardCount < 120 {
            rules.apply(auto, to: &next)
            guardCount += 1
        }
        return next
    }

    /// The moves worth trying, the most promising first.
    func ordered(_ state: GameState, rng: inout SeededGenerator?) -> [Move] {
        let moves = pruned ? rules.searchMoves(state) : rules.legalMoves(state)
        guard moves.count > 1 else { return moves }
        let scored = moves.map { move -> (Move, Double) in
            var score = rules.progress(Solver.advance(rules, state, move))
            // Turning the stock is a last resort: it rarely helps right away.
            if move == .stock { score -= 0.25 }
            if rng != nil { score += Double.random(in: 0..<4, using: &rng!) }
            return (move, score)
        }
        return scored.enumerated().sorted { a, b in
            a.element.1 != b.element.1 ? a.element.1 > b.element.1 : a.offset < b.offset
        }.map(\.element.0)
    }
}

/// What the hint button says.
public enum Hint: Sendable, Equatable {
    case move(Move)
    /// No legal move at all, not even the stock.
    case noMoves
    /// Moves exist, but the search found that none of them can lead to a win.
    case cannotWin(Move?)
}

extension Solver {
    /// The best move from here, avoiding positions in `history` so the hint does not send the player back and forth.
    public func hint(_ state: GameState, history: [GameState] = [], deadline: Date = .distantFuture) -> Hint {
        let legal = rules.legalMoves(state)
        guard !legal.isEmpty else { return .noMoves }
        switch solve(state, deadline: deadline) {
        case .won(let line) where !line.isEmpty: return .move(line[0])
        case .lost:
            // The quick search skips moves; only a search of every move can say the game is lost.
            var full = self
            full.pruned = false
            let outcome = full.solve(state, deadline: deadline)
            if case .won(let line) = outcome, let first = line.first { return .move(first) }
            if outcome == .lost { return .cannotWin(fallback(state, legal: legal, history: history)) }
            return fallback(state, legal: legal, history: history).map(Hint.move) ?? .noMoves
        default: return fallback(state, legal: legal, history: history).map(Hint.move) ?? .noMoves
        }
    }

    /// The legal move that looks best a move ahead, ignoring those that return to an earlier position.
    func fallback(_ state: GameState, legal: [Move], history: [GameState]) -> Move? {
        let past = Set(history.map(rules.searchKey)).union([rules.searchKey(state)])
        let preferred = rules.searchMoves(state)
        let candidates = (preferred.isEmpty ? legal : preferred).filter { !past.contains(rules.searchKey(rules.applying($0, to: state))) }
        let pool = candidates.isEmpty ? legal : candidates
        let base = rules.progress(state)
        let best = pool.max { a, b in
            score(a, state, base) < score(b, state, base)
        }
        return best
    }

    private func score(_ move: Move, _ state: GameState, _ base: Double) -> Double {
        let gain = rules.progress(rules.applying(move, to: state)) - base
        return move == .stock ? gain - 0.5 : gain
    }
}

extension GameKind {
    /// Whether "only deals that can be won" is offered: the solver is quick enough and the game has choices to make.
    public var canPickWinnableDeals: Bool {
        switch self {
        case .clock: false
        default: true
        }
    }
}
