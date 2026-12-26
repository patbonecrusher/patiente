import Foundation

/// Arranges the usual shape of a solitaire table: stock, waste and foundations around a row of columns.
enum Layouts {
    /// The distance from one column to the next, in card widths.
    static let pitch = 1.1
    /// The distance from the top row to the columns below it, in card heights.
    static let rowPitch = 1.18

    /// Piles drawn in one place: a single pile, or several stacked with a slight offset (Spider's finished runs).
    struct Group {
        var piles: [Int]
        /// The fan when the group sits in the top row, and when it sits in a side column.
        var fan: Fan = .none
        var sideFan: Fan? = nil
        var label: String? = nil

        init(_ pile: Int, fan: Fan = .none, sideFan: Fan? = nil, label: String? = nil) {
            piles = [pile]
            self.fan = fan
            self.sideFan = sideFan
            self.label = label
        }

        init(stacked piles: [Int], label: String? = nil) {
            self.piles = piles
            self.label = label
        }

        /// How many column widths the group takes in the top row.
        var slots: Int {
            if case .topRight = fan { return 2 }
            return piles.count > 1 ? 2 : 1
        }
        /// How many card heights it takes in a side column.
        var height: Double {
            if case .topDown = sideFan { return 1.5 }
            return piles.count > 1 ? 1 + 0.06 * Double(piles.count - 1) : 1
        }
    }

    /// `tall`: the groups in a row along the top, `left` from the left edge and `right` from the right edge, with the
    /// columns beneath. `wide`: the left groups down the left side, the right groups down the right side in up to
    /// `sideColumns` columns, and the columns between them using the full height.
    static func classic(kinds: [PileKind], left: [Group], right: [Group], columns: [Int], wide: Bool,
                        sideColumns: Int = 2, columnLabel: String? = nil, minHeight: Double = 3.6) -> TableLayout {
        var spots = kinds.map { PileSpot($0, x: 0, y: 0, hidden: true) }
        func put(_ group: Group, x: Double, y: Double, side: Bool) {
            for (k, pile) in group.piles.enumerated() {
                let stacked = group.piles.count > 1
                spots[pile] = PileSpot(kinds[pile],
                                       x: x + (stacked && !side ? 0.13 * Double(k) : 0),
                                       y: y + (stacked && side ? 0.06 * Double(k) : 0),
                                       fan: side ? (group.sideFan ?? group.fan) : group.fan,
                                       label: k == 0 ? group.label : nil,
                                       outline: k == 0)
            }
        }
        if !wide {
            let topSlots = (left + right).reduce(0) { $0 + $1.slots }
            let count = max(columns.count, topSlots)
            let inset = Double(count - columns.count) * pitch / 2
            var x = 0.05
            for group in left {
                put(group, x: x, y: 0.03, side: false)
                x += Double(group.slots) * pitch
            }
            x = 0.05 + Double(count) * pitch
            for group in right.reversed() {
                x -= Double(group.slots) * pitch
                put(group, x: x, y: 0.03, side: false)
            }
            let top = left.isEmpty && right.isEmpty ? 0.03 : rowPitch
            for (i, pile) in columns.enumerated() {
                spots[pile] = PileSpot(kinds[pile], x: 0.05 + inset + Double(i) * pitch, y: top, fan: .down, label: columnLabel)
            }
            return TableLayout(spots: spots, width: Double(count) * pitch, height: max(top + 2.6, minHeight))
        }
        // Side columns.
        func stack(_ groups: [Group], columns: Int, startX: Double) -> (width: Int, height: Double) {
            guard !groups.isEmpty else { return (0, 0) }
            let perColumn = Int((Double(groups.count) / Double(columns)).rounded(.up))
            var tallest = 0.0
            for (c, chunk) in stride(from: 0, to: groups.count, by: perColumn).enumerated() {
                var y = 0.03
                for group in groups[chunk..<min(chunk + perColumn, groups.count)] {
                    put(group, x: startX + Double(c) * pitch, y: y, side: true)
                    y += group.height + 0.18
                }
                tallest = max(tallest, y)
            }
            return ((groups.count + perColumn - 1) / perColumn, tallest)
        }
        let leftSide = stack(left, columns: 1, startX: 0.05)
        let middle = 0.05 + Double(leftSide.width) * pitch + (leftSide.width > 0 ? 0.15 : 0)
        for (i, pile) in columns.enumerated() {
            spots[pile] = PileSpot(kinds[pile], x: middle + Double(i) * pitch, y: 0.03, fan: .down, label: columnLabel)
        }
        let rightX = middle + Double(columns.count) * pitch + (right.isEmpty ? 0 : 0.15)
        let rightSide = stack(right, columns: min(sideColumns, right.count), startX: rightX)
        let width = rightX + Double(rightSide.width) * pitch - 0.05
        return TableLayout(spots: spots, width: width, height: max(leftSide.height, rightSide.height, minHeight - 0.6))
    }
}
