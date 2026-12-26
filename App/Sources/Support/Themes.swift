import SwiftUI

/// The cloth the cards are laid on.
struct TableTheme: Identifiable, Equatable {
    let id: String
    let name: String
    /// Centre to edge.
    let felt: [Color]
    let accent: Color

    static let all: [TableTheme] = [
        TableTheme(id: "green", name: "Green", felt: [Color(hex: 0x2E7D5B), Color(hex: 0x0F3D2B)], accent: Color(hex: 0xF2C14E)),
        TableTheme(id: "blue", name: "Blue", felt: [Color(hex: 0x2F5F8F), Color(hex: 0x10243C)], accent: Color(hex: 0xF5C76A)),
        TableTheme(id: "burgundy", name: "Burgundy", felt: [Color(hex: 0x8A2E3B), Color(hex: 0x3A0E16)], accent: Color(hex: 0xF3C98B)),
        TableTheme(id: "slate", name: "Slate", felt: [Color(hex: 0x4A5058), Color(hex: 0x1B1E22)], accent: Color(hex: 0x7FD1C7)),
        TableTheme(id: "teal", name: "Teal", felt: [Color(hex: 0x1E7F84), Color(hex: 0x0B3237)], accent: Color(hex: 0xFFB86B)),
    ]
}

/// The pattern on the back of the cards.
struct CardBack: Identifiable, Equatable {
    let id: String
    let name: String
    /// Light to dark.
    let colors: [Color]
    let line: Color

    static let all: [CardBack] = [
        CardBack(id: "navy", name: "Navy", colors: [Color(hex: 0x3B5BA5), Color(hex: 0x1A2D5C)], line: Color(hex: 0x9DB4EA)),
        CardBack(id: "red", name: "Red", colors: [Color(hex: 0xC2403A), Color(hex: 0x7A1C18)], line: Color(hex: 0xF4B0A8)),
        CardBack(id: "forest", name: "Forest", colors: [Color(hex: 0x3E8A5A), Color(hex: 0x1C4A2D)], line: Color(hex: 0xB5E3C3)),
        CardBack(id: "plum", name: "Plum", colors: [Color(hex: 0x7B4A9E), Color(hex: 0x3D1F57)], line: Color(hex: 0xD9BDF0)),
        CardBack(id: "charcoal", name: "Charcoal", colors: [Color(hex: 0x4A4A50), Color(hex: 0x18181B)], line: Color(hex: 0xE0B35A)),
    ]
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}
