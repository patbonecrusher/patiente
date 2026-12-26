import Foundation

/// Deals the solver has won, found ahead of time with `swift run -c release Bench --find`, so a winnable game can be
/// dealt at once instead of searched for on the phone.
public enum WinnableDeals {
    /// Seeds by variant id.
    public static let all: [String: [UInt64]] = {
        guard let url = Bundle.module.url(forResource: "winnable", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([String: [UInt64]].self, from: data) else { return [:] }
        return decoded
    }()

    public static func seeds(for variant: Variant) -> [UInt64] { all[variant.id] ?? [] }
}
