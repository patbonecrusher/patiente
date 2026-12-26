import SolitaireCore
import SwiftUI

/// The player's record at every game.
struct StatsScreen: View {
    @Environment(StatsStore.self) private var stats
    @Environment(\.dismiss) private var dismiss
    @State private var confirmingReset = false

    var body: some View {
        NavigationStack {
            List {
                if stats.isEmpty {
                    ContentUnavailableView("No games yet", systemImage: "chart.bar", description: Text("Your results at each game will appear here."))
                } else {
                    ForEach(GameKind.allCases) { kind in
                        ForEach(kind.options, id: \.self) { option in
                            let variant = Variant(kind, option: option)
                            let record = stats.record(for: variant)
                            if record.played > 0 {
                                Section(variant.title) { rows(record) }
                            }
                        }
                    }
                    Section { Button("Reset Statistics", role: .destructive) { confirmingReset = true } }
                }
            }
            .navigationTitle("Statistics")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .confirmationDialog("Erase all statistics?", isPresented: $confirmingReset, titleVisibility: .visible) {
                Button("Reset Statistics", role: .destructive, action: stats.reset)
            }
        }
        .preferredColorScheme(.dark)
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 520)
        #endif
    }

    @ViewBuilder
    private func rows(_ record: GameRecord) -> some View {
        LabeledContent("Won", value: String(localized: "\(record.won) of \(record.played) (\(record.winRate.formatted(.percent.precision(.fractionLength(0)))))"))
        LabeledContent("Streak", value: String(localized: "\(record.streak) now, \(record.bestStreak) best"))
        if let time = record.bestTime { LabeledContent("Best time", value: Phrase.time(time)) }
        if let moves = record.fewestMoves { LabeledContent("Fewest moves", value: "\(moves)") }
    }
}
