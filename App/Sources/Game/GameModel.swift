import Observation
import SolitaireCore
import SwiftUI

/// One game in play: the cards, undo and redo, hints, the clock, and saving after every move.
@MainActor @Observable
final class GameModel {
    let variant: Variant
    let rules: any Rules
    private(set) var state: GameState
    private(set) var seed: UInt64
    /// Dealt from the list of games the solver has won.
    private(set) var verified: Bool

    /// What undo goes back to, and what redo goes forward to.
    private struct Step: Codable { var state: GameState; var moves: Int }
    private var history: [Step] = []
    private var future: [Step] = []

    private(set) var moves = 0
    private var elapsedBefore = 0.0
    private var runningSince: Date?
    /// The first move has been counted in the statistics.
    private var counted = false

    /// Cards picked up by a tap, waiting for a second tap to say where they go.
    struct Selection: Equatable { var pile: Int; var index: Int }
    var selection: Selection?

    /// The move a hint suggests, shown on the table until the player moves.
    private(set) var hint: Move?
    /// A short note over the table: why a move was refused, or what the hint found.
    private(set) var message: String?
    private(set) var thinking = false
    private(set) var won = false
    /// No legal move is left (or, for the Clock, the fourth king came up too soon).
    private(set) var stuck = false
    /// Cards are being played for the player; input waits.
    private(set) var autoplaying = false

    // Bumped to trigger haptics.
    private(set) var placeCount = 0
    private(set) var foundationCount = 0
    private(set) var nopeCount = 0
    private(set) var stockCount = 0

    /// The cards that moved last, drawn above the others while they travel.
    private(set) var recentlyMoved: Set<Int> = []

    /// Slows down or speeds up automatic moves. 0 for screenshots.
    var pace = 1.0

    private let settings: AppSettings
    private let stats: StatsStore
    private let sounds: SoundPlayer
    private var messageTask: Task<Void, Never>?
    private var hintTask: Task<Void, Never>?
    private var autoTask: Task<Void, Never>?

    init(variant: Variant, settings: AppSettings, stats: StatsStore, sounds: SoundPlayer, seed: UInt64? = nil) {
        self.variant = variant
        self.rules = variant.rules
        self.settings = settings
        self.stats = stats
        self.sounds = sounds
        let pick = seed.map { ($0, false) } ?? Self.pickSeed(for: variant, winnable: settings.winnableOnly)
        self.seed = pick.0
        self.verified = pick.1
        self.state = rules.deal(seed: pick.0)
    }

    /// A seed from the list of won deals, avoiding recent ones, or a random one.
    static func pickSeed(for variant: Variant, winnable: Bool) -> (UInt64, Bool) {
        let seeds = WinnableDeals.seeds(for: variant)
        guard winnable, !seeds.isEmpty else { return (UInt64.random(in: 1...UInt64(UInt32.max)), false) }
        let key = "recent.\(variant.id)"
        var recent = UserDefaults.standard.array(forKey: key) as? [Int] ?? []
        let fresh = seeds.indices.filter { !recent.contains($0) }
        let index = fresh.randomElement() ?? seeds.indices.randomElement()!
        recent = (recent + [index]).suffix(max(0, min(seeds.count - 1, 200)))
        UserDefaults.standard.set(recent, forKey: key)
        return (seeds[index], true)
    }

    // MARK: Reading the table

    var elapsed: Double { elapsedBefore + (runningSince.map { Date().timeIntervalSince($0) } ?? 0) }
    var canUndo: Bool { !history.isEmpty && !won && !autoplaying }
    var canRedo: Bool { !future.isEmpty && !won && !autoplaying }
    var canHint: Bool { !won && !stuck && !thinking && !autoplaying }
    var canAutoFinish: Bool { !won && !autoplaying && rules.canAutoFinish(state) }
    var isLost: Bool { rules.isLost(state) }

    func isPlayable(_ pile: Int, _ index: Int) -> Bool { rules.canLift(state, pile: pile, index: index) }

    /// Where the cards from `index` on `pile` could go.
    func targets(_ pile: Int, _ index: Int) -> [Int] {
        guard rules.canLift(state, pile: pile, index: index) else { return [] }
        return state.piles.indices.filter { $0 != pile && rules.canDrop(state, from: pile, index: index, to: $0) }
            .sorted { (rules.preference(state, to: $0), $0) < (rules.preference(state, to: $1), $1) }
    }

    // MARK: Playing

    /// A tap on a card (`index`) or on an empty space (`index` nil).
    func tap(pile: Int, index: Int?) {
        guard !won, !autoplaying else { return }
        if rules.kinds[pile] == .stock {
            selection = nil
            useStock()
            return
        }
        if let selected = selection {
            selection = nil
            if selected.pile == pile {
                // A second tap on the same cards plays them to the best place, if there is one.
                if let best = targets(selected.pile, selected.index).first { perform(.move(from: selected.pile, index: selected.index, to: best)) }
                return
            }
            if rules.isLegal(state, .move(from: selected.pile, index: selected.index, to: pile)) {
                perform(.move(from: selected.pile, index: selected.index, to: pile))
                return
            }
            // Not there: treat the tap as a fresh one.
        }
        guard let index else {
            // An empty space: fill it if exactly one card can go there.
            let into = rules.legalMoves(state).filter { if case let .move(_, _, to) = $0 { return to == pile } else { return false } }
            if into.count == 1 { perform(into[0]) }
            return
        }
        guard rules.canLift(state, pile: pile, index: index) else {
            refuse()
            return
        }
        let options = targets(pile, index)
        if settings.tapToMove, let best = options.first, !rules.tapNeedsSingleTarget || options.count == 1 {
            perform(.move(from: pile, index: index, to: best))
        } else if options.isEmpty && settings.tapToMove && !rules.tapNeedsSingleTarget {
            refuse()
        } else {
            selection = Selection(pile: pile, index: index)
            sounds.play(.flip)
        }
    }

    /// Cards dragged from one pile and let go over another. Returns whether they stay there.
    @discardableResult
    func drop(from: Int, index: Int, to: Int) -> Bool {
        guard !won, !autoplaying else { return false }
        selection = nil
        let move = Move.move(from: from, index: index, to: to)
        guard rules.isLegal(state, move) else {
            refuse()
            return false
        }
        perform(move)
        return true
    }

    func useStock() {
        guard !won, !autoplaying else { return }
        guard rules.canUseStock(state) else {
            if variant.kind == .spider, let stock = rules.kinds.firstIndex(of: .stock), !state.piles[stock].isEmpty {
                showMessage(String(localized: "Fill every column before dealing."))
            } else if variant.kind == .pyramid, state.passes >= 2 {
                showMessage(String(localized: "No more passes through the stock."))
            }
            refuse(quietly: true)
            return
        }
        perform(.stock)
    }

    private func refuse(quietly: Bool = false) {
        nopeCount += 1
        if !quietly { sounds.play(.nope) }
    }

    /// Plays a move, then whatever follows on its own.
    func perform(_ move: Move) {
        guard rules.isLegal(state, move) else { return }
        history.append(Step(state: state, moves: moves))
        if history.count > 2000 { history.removeFirst(history.count - 2000) }
        future = []
        hint = nil
        selection = nil
        if !counted {
            counted = true
            stats.started(variant)
        }
        if runningSince == nil { runningSince = Date() }

        let before = foundationCards
        let runsBefore = finishedRuns
        change(duration: 0.28) { rules.apply(move, to: &$0) }
        moves += 1
        feedback(for: move, foundationsBefore: before, runsBefore: runsBefore)
        afterMove(auto: settings.autoMove)
    }

    /// Changes the table with animation, noting which cards moved.
    private func change(duration: Double, _ body: (inout GameState) -> Void) {
        var next = state
        body(&next)
        var where_: [Int: Int] = [:]
        for (p, pile) in state.piles.enumerated() { for card in pile { where_[card.id] = p } }
        var moved: Set<Int> = []
        for (p, pile) in next.piles.enumerated() { for card in pile where where_[card.id] != p { moved.insert(card.id) } }
        recentlyMoved = moved
        withAnimation(.smooth(duration: duration * pace)) { state = next }
    }

    private var foundationCards: Int {
        state.piles.indices.reduce(0) { [.foundation, .discard].contains(rules.kinds[$1]) ? $0 + state.piles[$1].count : $0 }
    }

    private var finishedRuns: Int {
        guard [.spider, .scorpion].contains(variant.kind) else { return 0 }
        return state.piles.indices.count { rules.kinds[$0] == .foundation && state.piles[$0].count == 13 }
    }

    private func feedback(for move: Move, foundationsBefore: Int, runsBefore: Int) {
        if finishedRuns > runsBefore {
            sounds.play(.run)
            foundationCount += 1
        } else if move == .stock {
            sounds.play(.deal)
            stockCount += 1
        } else if foundationCards > foundationsBefore {
            sounds.play(.foundation)
            foundationCount += 1
        } else {
            sounds.play(.place)
            placeCount += 1
        }
    }

    /// Plays safe cards to the foundations one by one, then checks for the end of the game.
    private func afterMove(auto: Bool) {
        autoTask?.cancel()
        guard auto, !rules.isWon(state), rules.safeAutoMove(state) != nil else {
            checkEnd()
            save()
            return
        }
        autoplaying = true
        autoTask = Task { [weak self] in
            while let self, !Task.isCancelled {
                try? await Task.sleep(for: .seconds(0.13 * pace))
                guard let next = rules.safeAutoMove(state), !rules.isWon(state) else { break }
                let before = foundationCards, runs = finishedRuns
                change(duration: 0.22) { self.rules.apply(next, to: &$0) }
                feedback(for: next, foundationsBefore: before, runsBefore: runs)
            }
            guard let self else { return }
            autoplaying = false
            checkEnd()
            save()
        }
    }

    /// Plays every remaining card to the foundations.
    func autoFinish() {
        guard canAutoFinish else { return }
        history.append(Step(state: state, moves: moves))
        future = []
        hint = nil
        autoplaying = true
        autoTask = Task { [weak self] in
            while let self, !Task.isCancelled, !rules.isWon(state) {
                let toFoundation = rules.legalMoves(state).first { move in
                    if case let .move(_, _, to) = move { return self.rules.kinds[to] == .foundation } else { return false }
                }
                guard let next = toFoundation ?? (rules.canUseStock(state) ? .stock : nil) else { break }
                change(duration: 0.18) { self.rules.apply(next, to: &$0) }
                moves += 1
                sounds.play(.foundation)
                try? await Task.sleep(for: .seconds(0.07 * pace))
            }
            guard let self else { return }
            autoplaying = false
            checkEnd()
            save()
        }
    }

    private func checkEnd() {
        if rules.isWon(state) {
            guard !won else { return }
            won = true
            stuck = false
            pauseClock()
            stats.won(variant, time: elapsed, moves: moves)
            sounds.play(.win)
            Self.discardSave(variant)
            return
        }
        let nowStuck = rules.isLost(state) || rules.legalMoves(state).isEmpty
        if nowStuck && !stuck { sounds.play(.lose) }
        stuck = nowStuck
    }

    func undo() {
        guard canUndo, let step = history.popLast() else { return }
        future.append(Step(state: state, moves: moves))
        restore(step)
    }

    func redo() {
        guard canRedo, let step = future.popLast() else { return }
        history.append(Step(state: state, moves: moves))
        restore(step)
    }

    private func restore(_ step: Step) {
        hint = nil
        selection = nil
        message = nil
        change(duration: 0.25) { $0 = step.state }
        moves = step.moves
        stuck = rules.isLost(state) || rules.legalMoves(state).isEmpty
        sounds.play(.flip)
        save()
    }

    /// Deals the same cards again.
    func restart() {
        autoTask?.cancel()
        autoplaying = false
        history = []
        future = []
        hint = nil
        selection = nil
        stuck = false
        moves = 0
        elapsedBefore = 0
        runningSince = nil
        change(duration: 0.35) { $0 = rules.deal(seed: seed) }
        sounds.play(.deal)
        save()
    }

    /// The player gives up this game for a new one.
    func abandon() {
        autoTask?.cancel()
        if counted && !won { stats.lost(variant) }
        Self.discardSave(variant)
    }

    // MARK: Hints

    func showHint() {
        guard canHint else { return }
        thinking = true
        let rules = rules, state = state
        let recent = history.suffix(40).map(\.state)
        hintTask = Task { [weak self] in
            let result = await Task.detached(priority: .userInitiated) {
                Solver(rules: rules, budget: 12_000).hint(state, history: recent, deadline: Date().addingTimeInterval(1.5))
            }.value
            guard let self, self.state == state else { self?.thinking = false; return }
            thinking = false
            switch result {
            case .move(let move): show(hint: move)
            case .noMoves: showMessage(String(localized: "No moves left. Undo, or start a new game."))
            case .cannotWin(let move):
                showMessage(String(localized: "This game can no longer be won. Undo, or start a new game."))
                if let move { show(hint: move) }
            }
        }
    }

    private func show(hint move: Move) {
        selection = nil
        if move == .stock && !rules.kinds.contains(.stock) {
            showMessage(String(localized: "Nothing fits a gap: try a redeal."))
            return
        }
        withAnimation(.easeInOut(duration: 0.2)) { hint = move }
        if move == .stock && !rules.canUseStock(state) { return }
        let shown = move
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard let self, hint == shown else { return }
            withAnimation(.easeInOut(duration: 0.3)) { self.hint = nil }
        }
    }

    func showMessage(_ text: String) {
        messageTask?.cancel()
        withAnimation(.smooth(duration: 0.2)) { message = text }
        messageTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.6))
            guard !Task.isCancelled else { return }
            withAnimation(.smooth(duration: 0.3)) { self?.message = nil }
        }
    }

    // MARK: The clock

    func pauseClock() {
        if let since = runningSince { elapsedBefore += Date().timeIntervalSince(since) }
        runningSince = nil
        save()
    }

    func resumeClock() {
        if counted && !won && runningSince == nil { runningSince = Date() }
    }

    // MARK: Saving

    private struct Saved: Codable {
        var variant: Variant
        var seed: UInt64
        var verified: Bool
        var state: GameState
        var history: [Step]
        var future: [Step]
        var moves: Int
        var elapsed: Double
        var counted: Bool
    }

    private static func url(_ variant: Variant) -> URL {
        let folder = URL.applicationSupportDirectory.appending(path: "Games", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appending(path: "\(variant.id).json")
    }

    func save() {
        guard !won else { return }
        // Nothing worth keeping until the first move.
        guard counted else { return }
        let saved = Saved(variant: variant, seed: seed, verified: verified, state: state, history: history, future: future,
                          moves: moves, elapsed: elapsed, counted: counted)
        let url = Self.url(variant)
        if let data = try? JSONEncoder().encode(saved) { try? data.write(to: url, options: .atomic) }
    }

    static func hasSave(_ variant: Variant) -> Bool { FileManager.default.fileExists(atPath: url(variant).path) }

    static func discardSave(_ variant: Variant) { try? FileManager.default.removeItem(at: url(variant)) }

    static func restore(_ variant: Variant, settings: AppSettings, stats: StatsStore, sounds: SoundPlayer) -> GameModel? {
        guard let data = try? Data(contentsOf: url(variant)), let saved = try? JSONDecoder().decode(Saved.self, from: data),
              saved.state.piles.count == variant.rules.kinds.count else { return nil }
        return GameModel(saved: saved, settings: settings, stats: stats, sounds: sounds)
    }

    /// For prepared positions (`Demo`).
    static func restore(from data: Data, settings: AppSettings, stats: StatsStore, sounds: SoundPlayer) -> GameModel? {
        guard let saved = try? JSONDecoder().decode(Saved.self, from: data) else { return nil }
        return GameModel(saved: saved, settings: settings, stats: stats, sounds: sounds)
    }

    private init(saved: Saved, settings: AppSettings, stats: StatsStore, sounds: SoundPlayer) {
        variant = saved.variant
        rules = saved.variant.rules
        seed = saved.seed
        verified = saved.verified
        state = saved.state
        history = saved.history
        future = saved.future
        moves = saved.moves
        elapsedBefore = saved.elapsed
        counted = saved.counted
        self.settings = settings
        self.stats = stats
        self.sounds = sounds
        stuck = rules.isLost(state) || rules.legalMoves(state).isEmpty
    }

    /// A saved game for `Demo`: a deal with some moves already played.
    static func demoData(variant: Variant, seed: UInt64, moves: Int) -> Data? {
        let rules = variant.rules
        var state = rules.deal(seed: seed)
        var history: [Step] = []
        for n in 0..<moves {
            guard case .move(let move) = Solver(rules: rules, budget: 3_000).hint(state, history: history.map(\.state)) else { break }
            history.append(Step(state: state, moves: n))
            rules.apply(move, to: &state)
            while let auto = rules.safeAutoMove(state) { rules.apply(auto, to: &state) }
        }
        let saved = Saved(variant: variant, seed: seed, verified: true, state: state, history: history, future: [],
                          moves: history.count, elapsed: Double(history.count) * 4.3, counted: false)
        return try? JSONEncoder().encode(saved)
    }

    func stop() {
        autoTask?.cancel()
        hintTask?.cancel()
        if autoplaying {
            autoplaying = false
            checkEnd()
        }
        pauseClock()
    }
}
