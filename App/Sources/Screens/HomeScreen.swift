import SolitaireCore
import SwiftUI

/// The list of games.
struct HomeScreen: View {
    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings
    @Environment(StatsStore.self) private var stats

    var body: some View {
        GeometryReader { proxy in
            let k = ChromeScale.factor(for: proxy.size)
            ZStack {
                Felt(theme: settings.table)
                if let halves = proxy.foldHalves() {
                    // Half open on a folding iPhone: the games on one half, the title and buttons on the other.
                    ZStack(alignment: .topLeading) {
                        grid(k)
                            .frame(width: halves.main.width, height: halves.main.height)
                            .offset(x: halves.main.minX, y: halves.main.minY)
                        VStack(spacing: 14) {
                            title(k)
                            buttons
                            Spacer(minLength: 0)
                        }
                        .padding(16)
                        .frame(width: halves.side.width, height: halves.side.height)
                        .offset(x: halves.side.minX, y: halves.side.minY)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                } else {
                    VStack(spacing: 0) {
                        HStack(alignment: .center) {
                            title(k)
                            Spacer()
                            buttons
                        }
                        .padding(.horizontal, 18)
                        .padding(.top, 10)
                        .padding(.bottom, 6)
                        grid(k)
                    }
                }
            }
            .modifier(ChromeScale(factor: k))
        }
        .preferredColorScheme(.dark)
        .tint(settings.table.accent)
    }

    private func title(_ k: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Solitaire")
                .font(.system(size: 34 * k, weight: .bold, design: .serif))
            Text("Collection")
                .font(.system(size: 15 * k, weight: .semibold, design: .serif))
                .foregroundStyle(settings.table.accent)
                .textCase(.uppercase)
                .tracking(3)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var buttons: some View {
        HStack(spacing: 6) {
            Button { app.sheet = .stats } label: { Image(systemName: "chart.bar.fill").frame(width: 40, height: 40) }
                .accessibilityLabel("Statistics")
            Button { app.sheet = .settings } label: { Image(systemName: "gearshape.fill").frame(width: 40, height: 40) }
                .accessibilityLabel("Settings")
        }
        .font(.title3)
        .buttonStyle(.plain)
        .foregroundStyle(.white.opacity(0.9))
        .background(.black.opacity(0.18), in: .capsule)
    }

    private func grid(_ k: CGFloat) -> some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 158 * k, maximum: 260 * k), spacing: 12 * k)], spacing: 12 * k) {
                ForEach(GameKind.allCases) { kind in
                    GameTile(kind: kind)
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 20)
            .padding(.top, 6)
        }
        .scrollIndicators(.hidden)
    }
}

/// One game in the list: a miniature of its table, its name, and how the player has done.
private struct GameTile: View {
    let kind: GameKind

    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings
    @Environment(StatsStore.self) private var stats
    @Environment(\.chromeScale) private var k

    var body: some View {
        let variant = settings.variant(for: kind)
        let saved = GameModel.hasSave(variant)
        let record = stats.total(for: kind)
        Button { app.open(kind) } label: {
            VStack(alignment: .leading, spacing: 6) {
                MiniTable(kind: kind, back: settings.back)
                    .frame(height: 84 * k)
                    .frame(maxWidth: .infinity)
                    .background(.black.opacity(0.16), in: .rect(cornerRadius: 10))
                HStack(alignment: .firstTextBaseline) {
                    Text(kind.localizedName).font(.headline).lineLimit(1).minimumScaleFactor(0.7)
                    Spacer(minLength: 4)
                    Difficulty(level: kind.difficulty)
                }
                Text(kind.tagline)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.75))
                    .lineLimit(2, reservesSpace: true)
                HStack {
                    if saved {
                        Label("Continue", systemImage: "play.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(settings.table.accent)
                    } else if record.played > 0 {
                        Text("Won \(record.won) of \(record.played)").font(.caption2).foregroundStyle(.white.opacity(0.65))
                    } else {
                        Text("Not played yet").font(.caption2).foregroundStyle(.white.opacity(0.65))
                    }
                    Spacer()
                    if kind.options.count > 1 {
                        Text(kind.optionName(variant.option)).font(.caption2.weight(.medium)).foregroundStyle(.white.opacity(0.65))
                    }
                }
            }
            .padding(10 * k)
            .background(.white.opacity(0.09), in: .rect(cornerRadius: 16))
            .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(.white.opacity(0.1)) }
            .contentShape(.rect(cornerRadius: 16))
        }
        .buttonStyle(TileButtonStyle())
        .contextMenu {
            Button("Play", systemImage: "play.fill") { app.open(kind) }
            Button("How to Play", systemImage: "book") { app.sheet = .rules(kind) }
            if kind.options.count > 1 {
                Picker(kind.optionTitle, selection: Binding(get: { settings.option(for: kind) }, set: { settings.setOption($0, for: kind) })) {
                    ForEach(kind.options, id: \.self) { Text(kind.optionName($0)).tag($0) }
                }
            }
        }
        .accessibilityHint(Text(kind.tagline))
    }
}

private struct TileButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.smooth(duration: 0.15), value: configuration.isPressed)
    }
}

/// One to three filled dots.
struct Difficulty: View {
    let level: Int

    var body: some View {
        HStack(spacing: 3) {
            ForEach(1...3, id: \.self) { i in
                Circle().fill(.white.opacity(i <= level ? 0.85 : 0.22)).frame(width: 6, height: 6)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(level == 1 ? Text("Easy") : level == 2 ? Text("Medium") : Text("Hard"))
    }
}

/// The opening deal of a game in miniature, drawn in one pass.
struct MiniTable: View {
    let kind: GameKind
    let back: CardBack

    var body: some View {
        Canvas { context, size in
            let rules = Variant(kind).rules
            let state = rules.deal(seed: 7)
            let geometry = TableGeometry(rules: rules, state: state, size: CGSize(width: size.width - 12, height: size.height - 8))
            context.translateBy(x: 6, y: 4)
            var drawn: [(z: Double, rect: CGRect, card: Card?)] = []
            for (pile, spot) in geometry.layout.spots.enumerated() where !spot.hidden {
                if spot.outline { drawn.append((-1, geometry.spotFrame(pile), nil)) }
                for (i, card) in state.piles[pile].enumerated() { drawn.append((spot.y * 100 + Double(i), geometry.frames[pile][i], card)) }
            }
            let r = geometry.card.width * 0.1
            for item in drawn.sorted(by: { $0.z < $1.z }) {
                let path = Path(roundedRect: item.rect, cornerRadius: r)
                guard let card = item.card else {
                    context.stroke(path, with: .color(.white.opacity(0.25)), lineWidth: 0.6)
                    continue
                }
                if card.faceUp {
                    context.fill(path, with: .color(Color(hex: 0xFBF8F0)))
                    let ink = card.isRed ? Color(hex: 0xC8282E) : Color(hex: 0x17171A)
                    let dot = CGRect(x: item.rect.minX + item.rect.width * 0.14, y: item.rect.minY + item.rect.width * 0.14,
                                     width: item.rect.width * 0.3, height: item.rect.width * 0.3)
                    context.fill(Path(ellipseIn: dot), with: .color(ink))
                } else {
                    context.fill(path, with: .linearGradient(Gradient(colors: back.colors), startPoint: item.rect.origin,
                                                              endPoint: CGPoint(x: item.rect.maxX, y: item.rect.maxY)))
                }
                context.stroke(path, with: .color(.black.opacity(0.3)), lineWidth: 0.5)
            }
        }
        .accessibilityHidden(true)
    }
}
