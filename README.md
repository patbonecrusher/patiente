# Solitaire Collection

Seventeen solitaire (patience) games for iPhone, iPad and Mac, with clear rules for each, hints, unlimited undo and
deals you can win.

**Completely free, with no ads, no in-app purchases and no account.** No tracking or network access either.
Swift and SwiftUI, no third-party code. MIT licensed.

## Games

| Game | Option | | Game | Option |
| --- | --- | --- | --- | --- |
| Klondike | draw 1 or 3 | | Baker's Dozen | |
| Spider | 1, 2 or 4 suits | | Aces Up | |
| FreeCell | | | Clock | |
| Pyramid | | | Beleaguered Castle | |
| TriPeaks | | | Gaps (Montana) | |
| Golf | | | Easthaven | |
| Yukon | | | Calculation | |
| Forty Thieves | | | Canfield | draw 3 or 1 |
| Scorpion | | | | |

## Features

- **How to play** for every game, plus how this app plays it.
- **Hint.** A solver searches ahead and lights up a good move: the cards to move and where they go. It says when no
  move is left, and when the search proves the game can no longer be won.
- **Undo and redo**, all the way back to the deal. Restart replays the same deal.
- **Winnable deals.** The app ships with deals the solver has won (`Sources/SolitaireCore/Resources/winnable.json`),
  so with the setting on every new game can be won.
- **Tap or drag.** A tap plays a card to the best place; with tapping turned off, or when a card could go to several
  places, a tap picks it up and a second tap puts it down.
- **Automatic moves** to the foundations when nothing could need the card, and **Finish** once the rest plays itself.
- **Every screen.** iPhone and iPad in either orientation; a native Mac app with a Game menu and keyboard shortcuts;
  on a folding iPhone held half open, the cards on one half and the controls on the other.
- **Statistics** per game and option: wins, streaks, best time, fewest moves. Each game in progress is saved after
  every move.
- Five table colours, five card backs, four-colour suits, synthesised sound, haptics and VoiceOver.

## Build

Needs Xcode 16 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
App/generate.sh                 # writes App/Local.xcconfig (signing team, git-ignored) and the .xcodeproj
open App/Solitaire.xcodeproj    # choose an iPhone, iPad or My Mac and Run
swift test                      # rules, deals and solver tests, on the Mac
xcodebuild -project App/Solitaire.xcodeproj -scheme Solitaire \
    -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' test   # plays by touch in the simulator
```

App Store builds: see [RELEASING.md](RELEASING.md).

## Languages

English, Canadian English, Spanish, French and Canadian French. All the text is in
`App/Sources/Localizable.xcstrings`, keyed by the English. To add a language, open that file in Xcode and add it
there; to preview one, launch with `-AppleLanguages "(fr)"`.

## Layout

| Path | Purpose |
| --- | --- |
| `Sources/SolitaireCore/` | Platform-neutral core: cards, the rules of every game (`Games/`), table layouts, the solver |
| `Sources/SolitaireCore/Resources/winnable.json` | Deals the solver has won, by game and option |
| `App/` | The iPhone, iPad and Mac app (one multiplatform target): `project.yml`, `Sources/`, assets |
| `Tests/SolitaireCoreTests/` | Unit tests (`swift test`) |
| `App/UITests/` | A UI test that taps, drags, undoes and asks for a hint |
| `Tools/Bench` | Solver win rates, and the search that writes `winnable.json` |
| `Tools/MakeIcon` | Draws the app icon |
| `Tools/asc.py` | App Store Connect listing automation (iOS and, with `--mac`, macOS) |
| `Marketing/` | Screenshots, listing text, review notes |
| `docs/` | GitHub Pages site (landing page and privacy policy) |

## Adding a game

Write a type conforming to `Rules` in `Sources/SolitaireCore/Games/`: the deal, the layout, what can be picked up,
where it can go, what the stock does, and when the game is won. Undo, hints, drag and drop, saving and statistics
come for free. Add a case to `GameKind`, its rules to `GameGuide` in `App/Sources/Screens/RulesScreen.swift`, and its
name and tagline to the string catalog.

## Winnable deals

```sh
swift run -c release Bench 20 50000                 # how often the solver wins each game, and how fast
BENCH_MINUTES=4 swift run -c release Bench --find 300 200000   # refill winnable.json (uses every core)
```

## Launch arguments

For screenshots and testing:

- `-demoGame klondike` opens a game; `-demoOption 3` picks its option, `-demoSeed 12` the deal, and
  `-demoMoves 20` plays that many hinted moves first. `-demoHint YES` shows a hint.
- `-demoSheet rules`, `settings` or `stats` opens that sheet.
- `-demoLandscape YES` turns the screen sideways; `-demoFold across` or `down` pretends a folding iPhone is half open.
- Any setting can be given the same way, for example `-table blue -cardBack red -fourColors YES`.

## Licence

MIT. See [LICENSE](LICENSE).
