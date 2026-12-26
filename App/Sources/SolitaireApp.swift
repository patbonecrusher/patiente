import SolitaireCore
import SwiftUI

@main
struct SolitaireApp: App {
    @State private var app = AppState(settings: AppSettings(), stats: StatsStore())

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .environment(app.settings)
                .environment(app.stats)
                #if os(macOS)
                .frame(minWidth: 720, minHeight: 560)
                #endif
        }
        #if os(macOS)
        .defaultSize(width: 1180, height: 820)
        #endif
        .commands { GameCommands(app: app) }
    }
}

/// The Game menu on a Mac, and keyboard shortcuts on an iPad with a keyboard.
struct GameCommands: Commands {
    let app: AppState

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Game") { app.requestNewGame() }
                .keyboardShortcut("n", modifiers: .command)
                .disabled(app.game == nil)
            Button("Restart This Deal") { app.game?.restart() }
                .keyboardShortcut("r", modifiers: [.command, .shift])
                .disabled(app.game == nil)
        }
        CommandGroup(replacing: .undoRedo) {
            Button("Undo Move") { app.game?.undo() }
                .keyboardShortcut("z", modifiers: .command)
                .disabled(!(app.game?.canUndo ?? false))
            Button("Redo Move") { app.game?.redo() }
                .keyboardShortcut("z", modifiers: [.command, .shift])
                .disabled(!(app.game?.canRedo ?? false))
        }
        CommandMenu("Game") {
            Button("Hint") { app.game?.showHint() }
                .keyboardShortcut("h", modifiers: [.command, .shift])
                .disabled(!(app.game?.canHint ?? false))
            Button("Finish Game") { app.game?.autoFinish() }
                .keyboardShortcut("f", modifiers: [.command, .shift])
                .disabled(!(app.game?.canAutoFinish ?? false))
            Divider()
            Button("How to Play") { if let kind = app.game?.variant.kind { app.sheet = .rules(kind) } }
                .keyboardShortcut("/", modifiers: .command)
                .disabled(app.game == nil)
            Button("Statistics") { app.sheet = .stats }
                .keyboardShortcut("s", modifiers: [.command, .shift])
            Divider()
            Button("All Games") { app.leave() }
                .keyboardShortcut("l", modifiers: [.command, .shift])
                .disabled(app.game == nil)
            Divider()
            ForEach(GameKind.allCases) { kind in
                Button(kind.localizedName) { app.open(kind) }
            }
        }
        #if os(macOS)
        CommandGroup(replacing: .appSettings) {
            Button("Settings…") { app.sheet = .settings }.keyboardShortcut(",", modifiers: .command)
        }
        #endif
    }
}
