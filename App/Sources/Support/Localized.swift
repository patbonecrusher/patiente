import Foundation
import SolitaireCore

// The rules package speaks English only; the app translates what it shows. The English text is the key in
// Localizable.xcstrings.

extension GameKind {
    var localizedName: String { String(localized: String.LocalizationValue(name)) }

    /// One line for the game list.
    var tagline: String {
        switch self {
        case .klondike: String(localized: "The classic. Build down in alternating colors.")
        case .spider: String(localized: "Two decks. Build runs from king to ace.")
        case .freecell: String(localized: "Every card in view, four cells to help.")
        case .pyramid: String(localized: "Pair cards that add up to 13.")
        case .tripeaks: String(localized: "Clear three peaks, one up or one down.")
        case .golf: String(localized: "Clear the columns one up or one down.")
        case .yukon: String(localized: "No stock. Move any face-up card.")
        case .fortyThieves: String(localized: "Two decks, one card at a time. Hard.")
        case .canfield: String(localized: "Work through a reserve of thirteen.")
        case .scorpion: String(localized: "Like Spider, with one deck.")
        case .bakersDozen: String(localized: "Thirteen columns, all face up.")
        case .acesUp: String(localized: "Throw out cards until only aces are left.")
        case .clock: String(localized: "Pure luck: beat the fourth king.")
        case .beleagueredCastle: String(localized: "Aces out, eight rows, no stock.")
        case .gaps: String(localized: "Slide cards into the gaps, two to king.")
        case .easthaven: String(localized: "Deal a card to every column.")
        case .calculation: String(localized: "Build by ones, twos, threes and fours.")
        }
    }

    /// How hard the game is to win: 1 easy, 3 hard. For the game list.
    var difficulty: Int {
        switch self {
        case .tripeaks, .clock, .easthaven, .gaps, .spider, .freecell: 1
        case .klondike, .pyramid, .yukon, .scorpion, .bakersDozen, .acesUp, .beleagueredCastle: 2
        case .golf, .fortyThieves, .canfield, .calculation: 3
        }
    }

    /// The name of an option, such as "Draw 3" or "2 suits".
    func optionName(_ option: Int) -> String {
        switch self {
        case .klondike, .canfield: option == 1 ? String(localized: "Draw 1") : String(localized: "Draw \(option)")
        case .spider: option == 1 ? String(localized: "1 suit") : String(localized: "\(option) suits")
        default: ""
        }
    }

    var optionTitle: String {
        switch self {
        case .spider: String(localized: "Suits")
        default: String(localized: "Cards drawn")
        }
    }
}

extension Variant {
    /// "Klondike", or "Klondike · Draw 3" for games with an option.
    var title: String {
        kind.options.count > 1 ? "\(kind.localizedName) · \(kind.optionName(option))" : kind.localizedName
    }
}

extension TableTheme {
    var localizedName: String { String(localized: String.LocalizationValue(name)) }
}

extension CardBack {
    var localizedName: String { String(localized: String.LocalizationValue(name)) }
}

enum Phrase {
    static func moves(_ count: Int) -> String {
        count == 1 ? String(localized: "1 move") : String(localized: "\(count) moves")
    }

    /// "4:07", or "1:02:33" past an hour.
    static func time(_ seconds: Double) -> String {
        let s = Int(seconds)
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
    }
}
