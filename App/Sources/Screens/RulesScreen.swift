import SolitaireCore
import SwiftUI

/// How to play one game, and how this app plays it.
struct RulesScreen: View {
    let kind: GameKind
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(Array(GameGuide.sections(for: kind).enumerated()), id: \.offset) { _, section in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(section.title).font(.headline)
                            Text(section.text).font(.subheadline).foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)
                    }
                }
                Section("Playing in this app") {
                    ForEach(Array(GameGuide.controls.enumerated()), id: \.offset) { _, section in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(section.title).font(.headline)
                            Text(section.text).font(.subheadline).foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .navigationTitle(kind.localizedName)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .preferredColorScheme(.dark)
        #if os(macOS)
        .frame(minWidth: 480, minHeight: 560)
        #endif
    }
}

enum GameGuide {
    typealias Section = (title: LocalizedStringKey, text: LocalizedStringKey)

    static let controls: [Section] = [
        ("Moving cards", "Tap a card to play it to the best place it can go, or drag it where you want it. When a card could go to more than one place, or when tapping to play is off in Settings, tap it to pick it up and then tap where it goes."),
        ("Undo and redo", "Undo takes back moves one at a time, as far back as the start of the game. Redo, in the menu, plays them again."),
        ("Hint", "Hint shows a good move: the cards to move glow, and so does the place they go. If no move is left, or the game can no longer be won, it says so."),
        ("Finish", "When every card is face up and the rest of the game plays itself, Finish sends the cards to the foundations for you."),
        ("Winnable deals", "With Deal winnable games only on in Settings, every new game is one the computer has solved, so there is always a way to win."),
    ]

    static func sections(for kind: GameKind) -> [Section] {
        switch kind {
        case .klondike: [
            ("Goal", "Move all 52 cards to the four foundations, one for each suit, in order from ace to king."),
            ("The deal", "Seven columns: the first has one card, the next two, and so on up to seven. Only the top card of each column is face up. The rest of the deck is the stock."),
            ("Columns", "Build down in alternating colors: a red 6 on a black 7. You can move a whole run of face-up cards that is in order. When a face-down card is uncovered it turns over. Only a king, or a run starting with a king, can go into an empty column."),
            ("The stock", "Tap the stock to turn one card, or three, onto the waste pile, as chosen in the menu. The top card of the waste can be played. When the stock runs out, tap it to turn the waste back over and go through again, as often as you like."),
            ("Tips", "Turn over face-down cards as early as you can, and think twice before emptying a column if you have no king to put there."),
        ]
        case .spider: [
            ("Goal", "Build eight runs from king down to ace, each in one suit. A finished run leaves the table on its own. Clear all eight to win."),
            ("The deal", "Two decks in ten columns: six cards in each of the first four, five in the others, only the top card face up. The other 50 cards are the stock, five deals of ten."),
            ("Moving", "Any card can go on a card one rank higher, whatever its suit. But only a run in one suit can be moved together. Any card or run can go into an empty column."),
            ("The stock", "Tap the stock to deal one card onto every column. You cannot deal while a column is empty."),
            ("Suits", "Choose one, two or four suits from the menu. One suit is relaxing; four is a real challenge."),
            ("Tips", "Build in suit whenever you can, and use empty columns to sort runs rather than filling them straight away."),
        ]
        case .freecell: [
            ("Goal", "Move all 52 cards to the foundations, by suit, from ace to king."),
            ("The deal", "Every card is dealt face up into eight columns. Above them are four free cells and the four foundations."),
            ("Moving", "Move one card at a time: onto a card one rank higher of the opposite color, into an empty free cell, into an empty column, or to its foundation. A free cell holds one card."),
            ("Moving runs", "The app moves a run in one go when there are enough free cells and empty columns to do it card by card: with no empty columns, one more card than there are empty free cells."),
            ("Tips", "Keep free cells empty for as long as you can, and dig out the aces and twos early. Nearly every deal can be won."),
        ]
        case .pyramid: [
            ("Goal", "Clear all 28 cards of the pyramid."),
            ("Pairs", "Remove two cards together when their values add up to 13: ace and queen, 2 and jack, 3 and 10, 4 and 9, 5 and 8, 6 and 7. A king is worth 13 and goes on its own. Jacks count 11 and queens 12."),
            ("Free cards", "A card in the pyramid can be used only when no card below overlaps it. The top card of the waste can always be used."),
            ("The stock", "Tap the stock to turn a card onto the waste. You can go through the stock three times in all."),
            ("Playing", "Tap a card and then its partner, or drag one onto the other. A king goes with a single tap."),
        ]
        case .tripeaks: [
            ("Goal", "Clear all three peaks."),
            ("Playing", "Move any face-up card from the peaks onto the waste pile if it is one rank higher or lower than the waste card, whatever its suit. Ace and king are next to each other, so you can go round the corner."),
            ("Uncovering", "A card turns face up when both cards overlapping it are gone."),
            ("The stock", "When you cannot play, tap the stock to turn a new waste card. The stock goes through only once."),
            ("Tips", "Long chains are the key: before taking a card, look for the one that leads to the longest run, and to cards that free others."),
        ]
        case .golf: [
            ("Goal", "Clear all seven columns."),
            ("Playing", "Move the top card of any column onto the waste pile if it is one rank higher or lower than the waste card, whatever its suit. Ace and king are not next to each other: nothing goes on a king except a queen, and nothing on an ace except a 2."),
            ("The stock", "When you cannot play, tap the stock to turn a new waste card. The stock goes through only once."),
            ("Tips", "Every card in view is face up, so plan ahead: save the cards that can carry a chain further, and use the stock as late as you can."),
        ]
        case .yukon: [
            ("Goal", "Move all 52 cards to the foundations, by suit, from ace to king."),
            ("The deal", "Seven columns. The first is one face-up card. Each other column has more face-down cards than the one before, with five face-up cards on top. There is no stock."),
            ("Moving", "Move any face-up card, together with everything on top of it, onto a card one rank higher of the opposite color. The cards on top do not have to be in order. Only a king, with whatever is on it, can go into an empty column."),
            ("Tips", "Since any face-up card can move, look deep into the columns for the card you need."),
        ]
        case .fortyThieves: [
            ("Goal", "Move all 104 cards to the eight foundations, two for each suit, from ace to king."),
            ("The deal", "Two decks: ten columns of four face-up cards. The rest is the stock."),
            ("Moving", "Build down in suit, one card at a time: a 6 of hearts on a 7 of hearts. Any card can go into an empty column. The app moves a run in one go when empty columns would let you move it card by card."),
            ("The stock", "Tap the stock to turn a card onto the waste. The top waste card can be played. The stock goes through only once."),
            ("Tips", "A hard game that few deals let you win. Empty columns are precious: use them to reach buried aces."),
        ]
        case .canfield: [
            ("Goal", "Move all 52 cards to the foundations."),
            ("The deal", "A reserve of 13 cards with the top one face up, four columns of one card, and one card on the first foundation. Its rank is where every foundation starts."),
            ("Foundations", "Each foundation starts with a card of that rank and is built up in suit, going from king round to ace if needed."),
            ("Columns", "Build down in alternating colors, from ace round to king if needed. Runs can be moved together. An empty column is filled from the reserve straight away; once the reserve is empty, you can put any card there."),
            ("The stock", "Tap the stock to turn three cards, or one, onto the waste, as chosen in the menu. Go through it as often as you like."),
            ("Tips", "Work on the reserve first: every card that leaves it gives you more choice."),
        ]
        case .scorpion: [
            ("Goal", "Build four runs from king down to ace, each in one suit. A finished run leaves the table on its own."),
            ("The deal", "Seven columns of seven. In the first four columns the three bottom cards are face down. The three cards left over are the stock."),
            ("Moving", "Move any face-up card, together with everything on top of it, onto the card one rank higher of the same suit. The cards on top do not have to be in order. Only a king can go into an empty column."),
            ("The stock", "Tap the stock to deal its three cards onto the first three columns."),
            ("Tips", "Uncover the face-down cards early, and get kings to the bottom of columns."),
        ]
        case .bakersDozen: [
            ("Goal", "Move all 52 cards to the foundations, by suit, from ace to king."),
            ("The deal", "Thirteen columns of four face-up cards. Kings are moved to the bottom of their column."),
            ("Moving", "Move the top card of a column onto a card one rank higher, whatever its suit, or to its foundation. Only one card moves at a time, and an empty column stays empty."),
            ("Tips", "Almost every deal can be won. Find the low cards and plan the order you free them in."),
        ]
        case .acesUp: [
            ("Goal", "Discard every card except the four aces."),
            ("Playing", "Four cards are dealt in a row. When two or more top cards are of the same suit, discard the lower ones. Aces are high."),
            ("Empty columns", "Any top card can be moved into an empty column."),
            ("The stock", "When nothing more can be discarded, tap the stock to deal a card onto each column."),
            ("Tips", "Empty columns are everything: use them to dig out cards stuck under others."),
        ]
        case .clock: [
            ("Goal", "Turn every card face up before the fourth king comes out."),
            ("The deal", "Twelve piles of four face-down cards around a clock face, one for each hour, and a thirteenth pile in the middle for the kings."),
            ("Playing", "The game starts with the top card of the middle pile. Put it under the pile of its hour: ace is one o'clock, jack eleven, queen twelve, and kings go in the middle. Then the next card comes from that pile. Tap each card to place it."),
            ("Winning", "You win if every card is turned before the fourth king. It is all luck: there are no choices to make, so just enjoy it."),
        ]
        case .beleagueredCastle: [
            ("Goal", "Move all 52 cards to the foundations, by suit, from ace to king."),
            ("The deal", "The four aces start on the foundations. The other cards are dealt face up into eight columns of six."),
            ("Moving", "Move one card at a time onto a card one rank higher, whatever its suit. Any card can go into an empty column. The app moves a run in one go when empty columns would let you move it card by card."),
            ("Tips", "Empty a column early: it makes everything else easier."),
        ]
        case .gaps: [
            ("Goal", "Arrange each row in one suit, from 2 on the left to king, with the gap at the end."),
            ("The deal", "All 52 cards in four rows of thirteen. The aces are then taken out, leaving four gaps. On a tall screen the rows are shown as columns, read from top to bottom."),
            ("Playing", "Fill a gap with the card of the same suit one rank higher than the card before it. A gap at the start of a row takes any 2. Nothing can fill a gap after a king."),
            ("Redeals", "When you are stuck, tap Redeal. Cards already in order from the start of each row stay; the rest are shuffled and dealt again, with a gap after each row's run. You get two redeals."),
            ("Playing in this app", "Tap a card to move it into the gap it fits, or tap a gap to fill it with the card that fits."),
        ]
        case .easthaven: [
            ("Goal", "Move all 52 cards to the foundations, by suit, from ace to king."),
            ("The deal", "Seven columns of three cards, the top one face up. The rest is the stock."),
            ("Moving", "Build down in alternating colors. Runs in order can be moved together. Any card or run can go into an empty column."),
            ("The stock", "Tap the stock to deal one card onto every column."),
            ("Tips", "Turn over face-down cards before dealing more from the stock."),
        ]
        case .calculation: [
            ("Goal", "Build all four foundations up to the king. Suits do not matter."),
            ("Foundations", "Each foundation counts in its own steps. The ace pile goes up by one: A 2 3 4 5 6 7 8 9 10 J Q K. The 2 pile by two: 2 4 6 8 10 Q A 3 5 7 9 J K. The 3 pile by three: 3 6 9 Q 2 5 8 J A 4 7 10 K. The 4 pile by four: 4 8 Q 3 7 J 2 6 10 A 5 9 K."),
            ("The stock", "Tap the stock to turn one card. Put it on a foundation that needs it, or on one of the four waste piles below. Then turn the next card."),
            ("Waste piles", "Only the top card of a waste pile can be played, and only to a foundation. Cards cannot move from one waste pile to another."),
            ("Tips", "Keep one waste pile for kings, and stack the others so that the cards come off in the order the foundations will want them."),
        ]
        }
    }
}
