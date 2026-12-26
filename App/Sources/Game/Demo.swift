import SolitaireCore
import SwiftUI

/// Launch arguments for screenshots and testing:
///
/// - `-demoGame klondike` opens that game (with `-demoOption 3` for an option), `-demoSeed 12` deals that deal,
///   `-demoMoves 20` plays that many hinted moves first.
/// - `-demoSheet rules|settings|stats` opens a sheet.
/// - `-demoLandscape YES` turns the screen sideways.
/// - `-demoHint YES` shows a hint once the game is open.
enum Demo {
    @MainActor
    static func openIfAsked(_ app: AppState) {
        let defaults = UserDefaults.standard
        #if os(iOS)
        if defaults.bool(forKey: "demoLandscape") {
            let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
            scene?.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight))
        }
        #endif
        if let name = defaults.string(forKey: "demoGame"), let kind = GameKind(rawValue: name) {
            let variant = Variant(kind, option: defaults.integer(forKey: "demoOption"))
            let seed = UInt64(max(defaults.integer(forKey: "demoSeed"), 1))
            if let data = GameModel.demoData(variant: variant, seed: seed, moves: defaults.integer(forKey: "demoMoves")),
               let game = GameModel.restore(from: data, settings: app.settings, stats: app.stats, sounds: app.sounds) {
                app.game = game
                if defaults.bool(forKey: "demoHint") { game.showHint() }
            }
        }
        switch defaults.string(forKey: "demoSheet") {
        case "rules": app.sheet = .rules(app.game?.variant.kind ?? .klondike)
        case "settings": app.sheet = .settings
        case "stats": app.sheet = .stats
        default: break
        }
    }
}
