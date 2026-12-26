import Observation
import SolitaireCore
import SwiftUI

/// The player's record at one game and option.
struct GameRecord: Codable, Equatable {
    var played = 0, won = 0
    var streak = 0, bestStreak = 0
    var bestTime: Double?
    var fewestMoves: Int?

    var winRate: Double { played == 0 ? 0 : Double(won) / Double(played) }
}

/// Lifetime statistics, kept in UserDefaults.
@MainActor @Observable
final class StatsStore {
    private var records: [String: GameRecord] = [:] {
        didSet { if let data = try? JSONEncoder().encode(records) { defaults.set(data, forKey: "stats") } }
    }
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: "stats"), let decoded = try? JSONDecoder().decode([String: GameRecord].self, from: data) { records = decoded }
    }

    func record(for variant: Variant) -> GameRecord { records[variant.id] ?? GameRecord() }

    /// All the options of a game together.
    func total(for kind: GameKind) -> GameRecord {
        kind.options.map { record(for: Variant(kind, option: $0)) }.reduce(into: GameRecord()) { sum, r in
            sum.played += r.played
            sum.won += r.won
            sum.bestStreak = max(sum.bestStreak, r.bestStreak)
        }
    }

    var isEmpty: Bool { records.values.allSatisfy { $0.played == 0 } }

    /// A game counts as played from its first move.
    func started(_ variant: Variant) {
        records[variant.id, default: GameRecord()].played += 1
    }

    func won(_ variant: Variant, time: Double, moves: Int) {
        var r = record(for: variant)
        r.won += 1
        r.streak += 1
        r.bestStreak = max(r.bestStreak, r.streak)
        r.bestTime = min(r.bestTime ?? .infinity, time)
        r.fewestMoves = min(r.fewestMoves ?? .max, moves)
        records[variant.id] = r
    }

    /// A game left unfinished, or lost, ends the winning streak.
    func lost(_ variant: Variant) {
        records[variant.id, default: GameRecord()].streak = 0
    }

    func reset() { records = [:] }
}
