import SolitaireCore
import SwiftUI

/// One playing card, face up or face down, drawn at any size.
struct CardView: View {
    let card: Card
    let size: CGSize
    var back: CardBack
    var fourColors = false
    var selected = false
    var hinted = false
    /// A face-up card that cannot be played right now (covered in Pyramid or TriPeaks).
    var dimmed = false
    /// Off for cards hidden under others in a stack, whose shadows would pile up into a dark halo.
    var shadowed = true

    private var radius: CGFloat { size.width * 0.09 }

    var body: some View {
        ZStack {
            if card.faceUp { face } else { CardBackView(back: back, size: size) }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(.rect(cornerRadius: radius))
        .overlay {
            RoundedRectangle(cornerRadius: radius)
                .strokeBorder(.black.opacity(0.22), lineWidth: max(0.5, size.width * 0.01))
        }
        .overlay {
            if selected || hinted {
                RoundedRectangle(cornerRadius: radius)
                    .strokeBorder(hinted ? Color.yellow : Color.cyan, lineWidth: max(2, size.width * 0.05))
                    .shadow(color: hinted ? .yellow : .cyan, radius: 6)
            }
        }
        .shadow(color: .black.opacity(shadowed ? 0.28 : 0), radius: size.width * 0.03, y: size.width * 0.02)
    }

    private var ink: Color {
        if fourColors {
            switch card.suit {
            case .spades: return Color(hex: 0x17171A)
            case .hearts: return Color(hex: 0xC8282E)
            case .diamonds: return Color(hex: 0x1F5FC4)
            case .clubs: return Color(hex: 0x1C7A3A)
            }
        }
        return card.isRed ? Color(hex: 0xC8282E) : Color(hex: 0x17171A)
    }

    private var face: some View {
        let w = size.width
        return ZStack(alignment: .topLeading) {
            LinearGradient(colors: [Color(hex: 0xFFFEFA), Color(hex: 0xF3EFE4)], startPoint: .top, endPoint: .bottom)
            // The corner: big enough to read when the cards overlap.
            VStack(alignment: .center, spacing: -w * 0.04) {
                Text(card.rankLabel)
                    .font(.system(size: w * (card.rank == 10 ? 0.3 : 0.34), weight: .bold, design: .rounded))
                    .tracking(card.rank == 10 ? -w * 0.03 : 0)
                Text(card.suit.symbol).font(.system(size: w * 0.26))
            }
            .foregroundStyle(ink)
            .frame(width: w * 0.36)
            .padding(.top, w * 0.03)
            .padding(.leading, w * 0.015)

            // The middle: a large suit sign, or a letter for a court card.
            Group {
                if card.rank > 10 {
                    ZStack {
                        RoundedRectangle(cornerRadius: w * 0.06)
                            .fill(ink.opacity(0.08))
                            .strokeBorder(ink.opacity(0.5), lineWidth: max(0.5, w * 0.015))
                        VStack(spacing: 0) {
                            Text(card.rankLabel).font(.system(size: w * 0.34, weight: .heavy, design: .serif))
                            Text(card.suit.symbol).font(.system(size: w * 0.24))
                        }
                    }
                    .frame(width: w * 0.52, height: size.height * 0.5)
                } else {
                    Text(card.suit.symbol).font(.system(size: w * (card.rank == 1 ? 0.62 : 0.5)))
                }
            }
            .foregroundStyle(ink)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .offset(x: w * 0.07, y: size.height * 0.09)

            if dimmed { Color.black.opacity(0.28) }
        }
        .accessibilityHidden(true)
    }
}

/// The back of a card: a lattice in the theme's colours inside a white border.
struct CardBackView: View {
    let back: CardBack
    let size: CGSize

    var body: some View {
        let inset = size.width * 0.06
        ZStack {
            Color(hex: 0xF7F4EC)
            RoundedRectangle(cornerRadius: size.width * 0.06)
                .fill(LinearGradient(colors: back.colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                .padding(inset)
            Canvas { context, canvas in
                let rect = CGRect(origin: .zero, size: canvas).insetBy(dx: inset * 1.6, dy: inset * 1.6)
                var path = Path()
                let step = max(size.width * 0.14, 5)
                var x = rect.minX - rect.height
                while x < rect.maxX {
                    path.move(to: CGPoint(x: x, y: rect.minY)); path.addLine(to: CGPoint(x: x + rect.height, y: rect.maxY))
                    path.move(to: CGPoint(x: x + rect.height, y: rect.minY)); path.addLine(to: CGPoint(x: x, y: rect.maxY))
                    x += step
                }
                context.clip(to: Path(roundedRect: rect, cornerRadius: size.width * 0.04))
                context.stroke(path, with: .color(back.line.opacity(0.45)), lineWidth: max(0.5, size.width * 0.012))
                context.stroke(Path(roundedRect: rect, cornerRadius: size.width * 0.04), with: .color(back.line.opacity(0.8)), lineWidth: max(1, size.width * 0.02))
            }
        }
        .accessibilityHidden(true)
    }
}

/// An empty place on the table: an outline, sometimes with a letter saying what goes there.
struct EmptySpotView: View {
    let size: CGSize
    var label: String?
    var highlighted = false

    var body: some View {
        RoundedRectangle(cornerRadius: size.width * 0.09)
            .fill(.black.opacity(highlighted ? 0.05 : 0.14))
            .strokeBorder(highlighted ? Color.yellow : .white.opacity(0.28), lineWidth: highlighted ? max(2, size.width * 0.05) : max(1, size.width * 0.02))
            .overlay {
                if let label {
                    Text(label)
                        .font(.system(size: size.width * (label.count > 1 ? 0.3 : 0.42), weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.32))
                }
            }
            .frame(width: size.width, height: size.height)
            .shadow(color: highlighted ? .yellow : .clear, radius: 6)
    }
}
