import Observation
import SolitaireCore
import SwiftUI

/// The player's preferences, kept in UserDefaults.
@MainActor @Observable
final class AppSettings {
    var tableID: String { didSet { defaults.set(tableID, forKey: "table") } }
    var backID: String { didSet { defaults.set(backID, forKey: "cardBack") } }
    var soundOn: Bool { didSet { defaults.set(soundOn, forKey: "sound") } }
    var hapticsOn: Bool { didSet { defaults.set(hapticsOn, forKey: "haptics") } }
    /// Play cards to the foundations for the player when nothing could need them.
    var autoMove: Bool { didSet { defaults.set(autoMove, forKey: "autoMove") } }
    /// Tapping a card plays it to the best place. Off: tapping selects it, and a second tap says where it goes.
    var tapToMove: Bool { didSet { defaults.set(tapToMove, forKey: "tapToMove") } }
    /// Deal only games the solver has won.
    var winnableOnly: Bool { didSet { defaults.set(winnableOnly, forKey: "winnableOnly") } }
    var showTimer: Bool { didSet { defaults.set(showTimer, forKey: "showTimer") } }
    /// Clubs green and diamonds blue, easier to tell apart on small cards.
    var fourColors: Bool { didSet { defaults.set(fourColors, forKey: "fourColors") } }
    /// The game last played, to open it again from the menu.
    var lastGame: String? { didSet { defaults.set(lastGame, forKey: "lastGame") } }

    var table: TableTheme { TableTheme.all.first { $0.id == tableID } ?? TableTheme.all[0] }
    var back: CardBack { CardBack.all.first { $0.id == backID } ?? CardBack.all[0] }

    /// The option each game is played with: cards drawn, or suits in play.
    func option(for kind: GameKind) -> Int {
        let saved = defaults.integer(forKey: "option.\(kind.rawValue)")
        return kind.options.contains(saved) ? saved : kind.defaultOption
    }

    func setOption(_ option: Int, for kind: GameKind) {
        defaults.set(option, forKey: "option.\(kind.rawValue)")
        optionsChanged += 1
    }

    func variant(for kind: GameKind) -> Variant { Variant(kind, option: option(for: kind)) }

    /// Changes whenever an option does, so views reading options redraw.
    private(set) var optionsChanged = 0

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: ["table": TableTheme.all[0].id, "cardBack": CardBack.all[0].id, "sound": true, "haptics": true,
                                     "autoMove": true, "tapToMove": true, "winnableOnly": true, "showTimer": true])
        tableID = defaults.string(forKey: "table") ?? TableTheme.all[0].id
        backID = defaults.string(forKey: "cardBack") ?? CardBack.all[0].id
        soundOn = defaults.bool(forKey: "sound")
        hapticsOn = defaults.bool(forKey: "haptics")
        autoMove = defaults.bool(forKey: "autoMove")
        tapToMove = defaults.bool(forKey: "tapToMove")
        winnableOnly = defaults.bool(forKey: "winnableOnly")
        showTimer = defaults.bool(forKey: "showTimer")
        fourColors = defaults.bool(forKey: "fourColors")
        lastGame = defaults.string(forKey: "lastGame")
    }
}
