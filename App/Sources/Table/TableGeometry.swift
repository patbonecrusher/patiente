import SolitaireCore
import SwiftUI

/// Where every pile and card goes for a table of a given size.
struct TableGeometry {
    static let aspect: CGFloat = 1.4

    let layout: TableLayout
    let card: CGSize
    let origin: CGPoint
    let size: CGSize
    /// For each pile, the frame of each card, bottom first.
    private(set) var frames: [[CGRect]] = []

    init(rules: any Rules, state: GameState, size: CGSize) {
        self.size = size
        // Use whichever arrangement gives the larger cards; the tall one unless the wide one is clearly better.
        let tall = rules.layout(wide: false), wide = rules.layout(wide: true)
        func unit(_ l: TableLayout) -> CGFloat { min(size.width / l.width, size.height / (l.height * Self.aspect)) }
        layout = unit(wide) > unit(tall) * 1.04 ? wide : tall
        let maxWidth: CGFloat = 150
        let w = max(min(unit(layout), maxWidth), 10)
        card = CGSize(width: w, height: w * Self.aspect)
        origin = CGPoint(x: max(0, (size.width - layout.width * w) / 2), y: 0)
        frames = state.piles.indices.map { pileFrames($0, state.piles[$0]) }
    }

    /// The top left of a pile's first card.
    func spotFrame(_ pile: Int) -> CGRect {
        let spot = layout.spots[pile]
        return CGRect(x: origin.x + spot.x * card.width, y: origin.y + spot.y * card.height, width: card.width, height: card.height)
    }

    /// The space a pile takes: its spot and all its cards. Drops anywhere over it land on it.
    func pileArea(_ pile: Int) -> CGRect {
        frames[pile].reduce(spotFrame(pile)) { $0.union($1) }
    }

    private func pileFrames(_ pile: Int, _ cards: [Card]) -> [CGRect] {
        let spot = layout.spots[pile]
        let base = spotFrame(pile)
        guard !cards.isEmpty else { return [] }
        var offsets = [CGPoint](repeating: .zero, count: cards.count)
        switch spot.fan {
        case .none:
            break
        case .down:
            let bottom = (spot.bottom.map { origin.y + $0 * card.height } ?? size.height) - card.height
            let room = max(bottom - base.minY, 0)
            var gaps = cards.dropLast().map { $0.faceUp ? card.height * 0.27 : card.height * 0.11 }
            let total = gaps.reduce(0, +)
            if total > room, total > 0 {
                let scale = room / total
                gaps = gaps.map { $0 * scale }
            }
            var y = 0.0
            for i in cards.indices {
                offsets[i].y = y
                if i < gaps.count { y += gaps[i] }
            }
        case .right:
            for i in cards.indices { offsets[i].x = CGFloat(i) * card.width * 0.25 }
        case .topRight(let n), .topDown(let n):
            let first = max(cards.count - n, 0)
            let horizontal = if case .topRight = spot.fan { true } else { false }
            for i in cards.indices where i > first {
                let step = CGFloat(i - first)
                if horizontal { offsets[i].x = step * card.width * 0.3 } else { offsets[i].y = step * card.height * 0.22 }
            }
        }
        return offsets.map { base.offsetBy(dx: $0.x, dy: $0.y) }
    }

    /// The pile a card dragged to `frame` should land on: the one it overlaps most, among those that accept it.
    func dropTarget(for frame: CGRect, from: Int, accepts: (Int) -> Bool) -> Int? {
        var best: (pile: Int, overlap: CGFloat)?
        for pile in layout.spots.indices where pile != from && !layout.spots[pile].hidden && accepts(pile) {
            // A pile's top card, or its empty spot, is what the player aims at.
            let target = (frames[pile].last ?? spotFrame(pile)).insetBy(dx: -card.width * 0.15, dy: -card.height * 0.1)
            let overlap = target.intersection(frame)
            guard !overlap.isNull else { continue }
            let area = overlap.width * overlap.height
            if area > (best?.overlap ?? 0) { best = (pile, area) }
        }
        return best?.pile
    }
}
