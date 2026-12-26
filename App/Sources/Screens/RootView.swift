import SolitaireCore
import SwiftUI

/// Switches between the game list and the game being played.
struct RootView: View {
    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        @Bindable var app = app
        ZStack {
            if let game = app.game {
                GameScreen(model: game)
                    .id(ObjectIdentifier(game))
                    .transition(.opacity)
            } else {
                HomeScreen().transition(.opacity)
            }
        }
        .modifier(DemoFrame())
        .animation(.smooth(duration: 0.3), value: app.game.map(ObjectIdentifier.init))
        .onChange(of: settings.soundOn, initial: true) { _, on in app.sounds.enabled = on }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { app.game?.resumeClock() } else { app.game?.pauseClock() }
        }
        .sheet(item: $app.sheet) { sheet in
            switch sheet {
            case .rules(let kind): RulesScreen(kind: kind)
            case .settings: SettingsScreen()
            case .stats: StatsScreen()
            }
        }
        .task { Demo.openIfAsked(app) }
    }
}

/// `-demoFrame 466x678` draws the app in a box of that many points, scaled to fit the screen, to preview layouts for
/// screens this simulator does not have.
private struct DemoFrame: ViewModifier {
    private let size: CGSize? = {
        let parts = (UserDefaults.standard.string(forKey: "demoFrame") ?? "").split(separator: "x").compactMap { Double($0) }
        return parts.count == 2 ? CGSize(width: parts[0], height: parts[1]) : nil
    }()

    func body(content: Content) -> some View {
        if let size {
            GeometryReader { proxy in
                let scale = min(proxy.size.width / size.width, proxy.size.height / size.height, 1)
                content
                    .frame(width: size.width, height: size.height)
                    .clipped()
                    .border(.red)
                    .scaleEffect(scale)
                    .frame(width: proxy.size.width, height: proxy.size.height)
            }
        } else {
            content
        }
    }
}

/// The table's cloth, lighter in the middle.
struct Felt: View {
    let theme: TableTheme

    var body: some View {
        GeometryReader { proxy in
            RadialGradient(colors: theme.felt, center: .init(x: 0.5, y: 0.35), startRadius: 0,
                           endRadius: max(proxy.size.width, proxy.size.height) * 0.8)
        }
        .ignoresSafeArea()
    }
}
