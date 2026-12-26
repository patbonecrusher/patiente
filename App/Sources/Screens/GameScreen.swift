import SolitaireCore
import SwiftUI

/// A game in play: the table, with the title above and the controls below, or beside it on a short wide screen.
struct GameScreen: View {
    let model: GameModel

    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var app = app
        GeometryReader { proxy in
            let k = ChromeScale.factor(for: proxy.size)
            ZStack {
                Felt(theme: settings.table)
                if let halves = proxy.foldHalves() {
                    foldedLayout(table: halves.main, panel: halves.side)
                } else if proxy.size.width > proxy.size.height * 1.25 && proxy.size.height < 560 {
                    besideLayout(k)
                } else {
                    stackedLayout(k)
                }
                overlays(k)
            }
            .modifier(ChromeScale(factor: k))
        }
        .preferredColorScheme(.dark)
        .tint(settings.table.accent)
        .sensoryFeedback(.impact(weight: .light, intensity: 0.6), trigger: model.placeCount) { _, _ in settings.hapticsOn }
        .sensoryFeedback(.impact(weight: .medium), trigger: model.foundationCount) { _, _ in settings.hapticsOn }
        .sensoryFeedback(.impact(flexibility: .soft), trigger: model.stockCount) { _, _ in settings.hapticsOn }
        .sensoryFeedback(.warning, trigger: model.nopeCount) { _, _ in settings.hapticsOn }
        .sensoryFeedback(trigger: model.won) { _, won in won && settings.hapticsOn ? .success : nil }
        .onAppear { model.resumeClock() }
        .onDisappear { model.stop() }
        .confirmationDialog("Start a new game?", isPresented: $app.confirmingNewGame, titleVisibility: .visible) {
            Button("New Game", role: .destructive) { app.newGame() }
        } message: {
            Text("This game will count as a loss.")
        }
    }

    // MARK: Layouts

    private func stackedLayout(_ k: CGFloat) -> some View {
        VStack(spacing: 6) {
            topBar(k)
            TableView(model: model)
                .padding(.horizontal, 6)
            bottomBar(k)
        }
        .padding(.bottom, 4)
    }

    /// A phone held sideways: the table takes the full height, the controls a column on the right.
    private func besideLayout(_ k: CGFloat) -> some View {
        HStack(spacing: 4) {
            VStack(spacing: 10) {
                homeButton
                menu
                Spacer(minLength: 0)
                VStack(spacing: 2) {
                    if model.variant.kind.options.count > 1 { Text(model.variant.kind.optionName(model.variant.option)) }
                    Text(Phrase.moves(model.moves)).monospacedDigit()
                    if settings.showTimer {
                        TimelineView(.periodic(from: .now, by: 1)) { _ in Text(Phrase.time(model.elapsed)).monospacedDigit() }
                    }
                }
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.7))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.bottom, 8)
            }
            .frame(width: 64)
            TableView(model: model)
                .padding(.top, 4)
            VStack(spacing: 6) {
                controlButtons(vertical: true)
            }
            .frame(width: 74)
        }
        .padding(.horizontal, 4)
    }

    /// Half open on a folding iPhone: the table on one half, everything else on the other.
    private func foldedLayout(table: CGRect, panel: CGRect) -> some View {
        ZStack(alignment: .topLeading) {
            TableView(model: model)
                .padding(8)
                .frame(width: table.width, height: table.height)
                .offset(x: table.minX, y: table.minY)
            VStack(spacing: 12) {
                topBar(1)
                Spacer(minLength: 0)
                bottomBar(1)
            }
            .padding(8)
            .frame(width: panel.width, height: panel.height)
            .offset(x: panel.minX, y: panel.minY)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: Pieces

    private func topBar(_ k: CGFloat) -> some View {
        HStack(spacing: 8) {
            homeButton
            Spacer(minLength: 0)
            VStack(spacing: 1) {
                Text(model.variant.kind.localizedName).font(.headline)
                status.font(.caption)
            }
            .lineLimit(1)
            Spacer(minLength: 0)
            menu
        }
        .padding(.horizontal, 10)
        .padding(.top, 2)
    }

    private var status: some View {
        HStack(spacing: 8) {
            if model.variant.kind.options.count > 1 { Text(model.variant.kind.optionName(model.variant.option)) }
            Text(Phrase.moves(model.moves)).monospacedDigit()
            if settings.showTimer {
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    Text(Phrase.time(model.elapsed)).monospacedDigit()
                }
            }
        }
        .foregroundStyle(.white.opacity(0.7))
    }

    private var homeButton: some View {
        Button(action: app.leave) {
            Image(systemName: "square.grid.2x2.fill")
                .font(.title2)
                .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white.opacity(0.9))
        .accessibilityLabel("All Games")
    }

    private var menu: some View {
        Menu {
            Button("New Game", systemImage: "plus", action: app.requestNewGame)
            Button("Restart This Deal", systemImage: "arrow.counterclockwise", action: model.restart)
            Button("Redo Move", systemImage: "arrow.uturn.forward", action: model.redo).disabled(!model.canRedo)
            if model.variant.kind.options.count > 1 {
                Picker(model.variant.kind.optionTitle, systemImage: "slider.horizontal.3",
                       selection: Binding(get: { model.variant.option }, set: { app.switchOption($0) })) {
                    ForEach(model.variant.kind.options, id: \.self) { Text(model.variant.kind.optionName($0)).tag($0) }
                }
                .pickerStyle(.menu)
            }
            Divider()
            Button("How to Play", systemImage: "book") { app.sheet = .rules(model.variant.kind) }
            Button("Statistics", systemImage: "chart.bar") { app.sheet = .stats }
            Button("Settings", systemImage: "gearshape") { app.sheet = .settings }
        } label: {
            Image(systemName: "ellipsis.circle.fill")
                .font(.title2)
                .symbolRenderingMode(.hierarchical)
                .frame(minWidth: 44, minHeight: 44)
        }
        .menuIndicator(.hidden)
        .buttonStyle(.plain)
        .foregroundStyle(.white.opacity(0.9))
        .accessibilityLabel("Menu")
    }

    private func bottomBar(_ k: CGFloat) -> some View {
        HStack(spacing: 6 * k) { controlButtons(vertical: false) }
            .padding(.horizontal, 8)
            .frame(maxWidth: 560 * k)
    }

    @ViewBuilder
    private func controlButtons(vertical: Bool) -> some View {
        ToolButton(title: "Undo", systemImage: "arrow.uturn.backward", action: model.undo)
            .disabled(!model.canUndo)
            .keyboardShortcut("z", modifiers: .command)
        ToolButton(title: "Hint", systemImage: "lightbulb", busy: model.thinking, action: model.showHint)
            .disabled(!model.canHint)
            .keyboardShortcut("h", modifiers: [])
        if model.variant.kind == .gaps {
            ToolButton(title: "Redeal", systemImage: "shuffle", action: model.useStock)
                .disabled(!model.rules.canUseStock(model.state))
        }
        if model.canAutoFinish {
            ToolButton(title: "Finish", systemImage: "wand.and.stars", prominent: true, action: model.autoFinish)
                .transition(.scale.combined(with: .opacity))
        }
        ToolButton(title: "Rules", systemImage: "book") { app.sheet = .rules(model.variant.kind) }
        ToolButton(title: "New", systemImage: "plus.rectangle.on.rectangle", action: app.requestNewGame)
    }

    @ViewBuilder
    private func overlays(_ k: CGFloat) -> some View {
        if let text = model.message {
            VStack {
                Text(text)
                    .font(.subheadline.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.ultraThinMaterial, in: .capsule)
                    .shadow(radius: 8)
                    .padding(.top, 60)
                Spacer()
            }
            .transition(.move(edge: .top).combined(with: .opacity))
            .allowsHitTesting(false)
            .zIndex(5)
        }
        if model.stuck && !model.won {
            VStack {
                Spacer()
                StuckBanner(model: model).padding(.bottom, 80 * k)
            }
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .zIndex(6)
        }
        if model.won {
            WinCard(model: model).transition(.opacity).zIndex(7)
        }
    }
}

/// A round icon with a caption, for the bar under the table.
struct ToolButton: View {
    let title: LocalizedStringKey
    let systemImage: String
    var busy = false
    var prominent = false
    let action: () -> Void

    @Environment(\.isEnabled) private var enabled
    @Environment(\.chromeScale) private var k
    @Environment(AppSettings.self) private var settings

    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                ZStack {
                    if busy { ProgressView().controlSize(.small) } else { Image(systemName: systemImage).font(.system(size: 19 * k, weight: .semibold)) }
                }
                .frame(height: 24 * k)
                Text(title).font(.caption2.weight(.medium)).lineLimit(1).minimumScaleFactor(0.6)
            }
            .frame(maxWidth: .infinity, minHeight: 50 * k)
            .foregroundStyle(prominent ? .black : .white)
            .background(prominent ? AnyShapeStyle(settings.table.accent) : AnyShapeStyle(.black.opacity(0.2)), in: .rect(cornerRadius: 12))
            .opacity(enabled ? 1 : 0.35)
            .contentShape(.rect(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }
}

/// Shown when no move is left.
private struct StuckBanner: View {
    let model: GameModel
    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings

    var body: some View {
        VStack(spacing: 10) {
            Text(model.isLost ? "The fourth king came up too soon." : "No moves left.")
                .font(.headline)
            HStack(spacing: 10) {
                Button("Undo", action: model.undo).disabled(!model.canUndo)
                Button("New Game", action: app.newGame).fontWeight(.semibold)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(16)
        .background(.regularMaterial, in: .rect(cornerRadius: 18))
        .shadow(radius: 12)
        .padding(.horizontal)
    }
}
