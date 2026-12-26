import Observation
import SolitaireCore
import SwiftUI

/// What the app is showing: the game list or a game, and any sheet over it. Shared with the Mac menu bar.
@MainActor @Observable
final class AppState {
    enum Sheet: Identifiable, Equatable {
        case rules(GameKind), settings, stats
        var id: String {
            switch self {
            case .rules(let kind): "rules.\(kind.rawValue)"
            case .settings: "settings"
            case .stats: "stats"
            }
        }
    }

    var game: GameModel?
    var sheet: Sheet?
    /// Asks before throwing away a game in progress.
    var confirmingNewGame = false

    let settings: AppSettings
    let stats: StatsStore
    let sounds = SoundPlayer()

    init(settings: AppSettings, stats: StatsStore) {
        self.settings = settings
        self.stats = stats
    }

    /// Picks up the saved game of this kind, with the player's chosen option, or deals a new one.
    func open(_ kind: GameKind) {
        open(settings.variant(for: kind))
    }

    func open(_ variant: Variant) {
        game?.stop()
        settings.lastGame = variant.kind.rawValue
        game = GameModel.restore(variant, settings: settings, stats: stats, sounds: sounds)
            ?? GameModel(variant: variant, settings: settings, stats: stats, sounds: sounds)
        game?.resumeClock()
    }

    /// A new deal of the game being played. Asks first when the current one is under way.
    func requestNewGame() {
        guard let game else { return }
        if game.moves > 0 && !game.won { confirmingNewGame = true } else { newGame() }
    }

    func newGame() {
        guard let old = game else { return }
        old.abandon()
        old.stop()
        game = GameModel(variant: old.variant, settings: settings, stats: stats, sounds: sounds)
        sounds.play(.deal)
    }

    /// Plays this game with another option. The game in progress stays saved under its own option.
    func switchOption(_ option: Int) {
        guard let kind = game?.variant.kind, option != game?.variant.option else { return }
        game?.stop()
        settings.setOption(option, for: kind)
        open(kind)
    }

    func leave() {
        game?.stop()
        game = nil
    }

    var hasSavedLastGame: Bool {
        guard let id = settings.lastGame, let kind = GameKind(rawValue: id) else { return false }
        return GameModel.hasSave(settings.variant(for: kind))
    }
}
