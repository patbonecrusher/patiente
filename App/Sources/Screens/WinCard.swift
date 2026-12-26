import SolitaireCore
import SwiftUI

/// The end of a won game: time, moves and the player's record.
struct WinCard: View {
    let model: GameModel

    @Environment(AppState.self) private var app
    @Environment(AppSettings.self) private var settings
    @Environment(StatsStore.self) private var stats
    @Environment(\.chromeScale) private var k
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let record = stats.record(for: model.variant)
        ZStack {
            Color.black.opacity(0.4).ignoresSafeArea()
            if !reduceMotion { ConfettiView(colors: [settings.table.accent, .white, Color(hex: 0xC8282E), Color(hex: 0x5AA9E6)]) }
            VStack(spacing: 14) {
                Image(systemName: "crown.fill")
                    .font(.system(size: 40 * k))
                    .foregroundStyle(settings.table.accent)
                    .accessibilityHidden(true)
                Text("You won!").font(.title.weight(.bold))
                Text(model.variant.title).font(.subheadline).foregroundStyle(.secondary)
                HStack(spacing: 22) {
                    figure("Time", Phrase.time(model.elapsed))
                    figure("Moves", "\(model.moves)")
                    figure("Streak", "\(record.streak)")
                }
                if let best = record.bestTime, best >= model.elapsed - 0.5, record.won > 1 {
                    Label("Your best time", systemImage: "star.fill").font(.caption.weight(.semibold)).foregroundStyle(settings.table.accent)
                }
                Text("Won \(record.won) of \(record.played)").font(.caption).foregroundStyle(.secondary)
                HStack(spacing: 10) {
                    Button("All Games", action: app.leave).buttonStyle(.bordered)
                    Button("New Game", action: app.newGame).buttonStyle(.borderedProminent).fontWeight(.semibold)
                }
                .padding(.top, 4)
            }
            .padding(24 * k)
            .frame(maxWidth: 340 * k)
            .background(.regularMaterial, in: .rect(cornerRadius: 24))
            .shadow(color: .black.opacity(0.5), radius: 24, y: 10)
            .padding()
        }
    }

    private func figure(_ name: LocalizedStringKey, _ value: String) -> some View {
        VStack(spacing: 0) {
            Text(value).font(.system(size: 26 * k, weight: .bold, design: .rounded).monospacedDigit())
            Text(name).font(.caption).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}
