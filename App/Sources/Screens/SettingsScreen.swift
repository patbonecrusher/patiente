import SolitaireCore
import SwiftUI

struct SettingsScreen: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var settings = settings
        NavigationStack {
            Form {
                Section("Table") {
                    swatches(TableTheme.all, selected: settings.tableID) { settings.tableID = $0 } content: { theme, selected in
                        Circle()
                            .fill(RadialGradient(colors: theme.felt, center: .center, startRadius: 0, endRadius: 30))
                            .frame(width: 52, height: 52)
                            .overlay { Circle().strokeBorder(selected ? theme.accent : .clear, lineWidth: 3) }
                        Text(theme.localizedName).font(.caption).foregroundStyle(selected ? .primary : .secondary)
                    }
                }
                Section("Card back") {
                    swatches(CardBack.all, selected: settings.backID) { settings.backID = $0 } content: { back, selected in
                        CardBackView(back: back, size: CGSize(width: 44, height: 62))
                            .frame(width: 44, height: 62)
                            .clipShape(.rect(cornerRadius: 5))
                            .overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(selected ? Color.accentColor : .clear, lineWidth: 3) }
                        Text(back.localizedName).font(.caption).foregroundStyle(selected ? .primary : .secondary)
                    }
                    Toggle("Four-color suits", isOn: $settings.fourColors)
                }
                Section {
                    Toggle("Tap a card to play it", isOn: $settings.tapToMove)
                    Toggle("Move cards to the foundations automatically", isOn: $settings.autoMove)
                    Toggle("Deal winnable games only", isOn: $settings.winnableOnly)
                    Toggle("Show the timer", isOn: $settings.showTimer)
                } header: {
                    Text("Play")
                } footer: {
                    Text("Winnable games are deals the computer has solved. Automatic moves only play cards that nothing else can need.")
                }
                Section("Feedback") {
                    Toggle("Sound", isOn: $settings.soundOn)
                    #if os(iOS)
                    Toggle("Haptics", isOn: $settings.hapticsOn)
                    #endif
                }
                Section("About") {
                    LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                    Link("Source code on GitHub", destination: URL(string: "https://github.com/patbonecrusher/patiente")!)
                    Link("Privacy policy", destination: URL(string: "https://patbonecrusher.github.io/patiente/privacy.html")!)
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Settings")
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

    private func swatches<Item: Identifiable, Content: View>(_ items: [Item], selected: String, choose: @escaping (String) -> Void,
                                                         @ViewBuilder content: @escaping (Item, Bool) -> Content) -> some View where Item.ID == String {
        ScrollView(.horizontal) {
            HStack(spacing: 14) {
                ForEach(items) { item in
                    Button { choose(item.id) } label: { VStack(spacing: 6) { content(item, item.id == selected) } }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(item.id == selected ? .isSelected : [])
                }
            }
            .padding(.vertical, 4)
        }
        .scrollIndicators(.hidden)
    }
}
