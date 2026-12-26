// Measures how often the solver wins each game, and finds the winnable deals the app ships with.
//
//   swift run -c release Bench [deals] [budget] [game…]          win rate and time per deal
//   swift run -c release Bench --find [count] [budget] [game…]    writes Sources/SolitaireCore/Resources/winnable.json
import Foundation
import SolitaireCore

var args = Array(CommandLine.arguments.dropFirst())
let find = args.first == "--find"
if find { args.removeFirst() }
let count = args.first.flatMap { Int($0) } ?? (find ? 300 : 20)
let budget = args.dropFirst().first.flatMap { Int($0) } ?? (find ? 200_000 : 50_000)
let names = Set(args.dropFirst(2))
let variants = GameKind.allCases.filter { names.isEmpty || names.contains($0.rawValue) }.filter { !find || $0.canPickWinnableDeals }
    .flatMap { kind in kind.options.map { Variant(kind, option: $0) } }

if !find {
    for variant in variants {
        let rules = variant.rules
        var won = 0, lost = 0, unknown = 0
        let start = Date()
        for seed in 1...count {
            switch Solver(rules: rules, budget: budget).solve(rules.deal(seed: UInt64(seed))) {
            case .won: won += 1
            case .lost: lost += 1
            case .unknown: unknown += 1
            }
        }
        let ms = Date().timeIntervalSince(start) * 1000 / Double(count)
        print(variant.id.padding(toLength: 20, withPad: " ", startingAt: 0), "won \(won)  lost \(lost)  unknown \(unknown)  \(Int(ms)) ms/deal")
    }
    exit(0)
}

// Find mode: try seeds on every core until `count` are won or the variant's time runs out.
let url = URL(fileURLWithPath: "Sources/SolitaireCore/Resources/winnable.json")
var all = (try? JSONDecoder().decode([String: [UInt64]].self, from: Data(contentsOf: url))) ?? [:]
let perVariant = Double(ProcessInfo.processInfo.environment["BENCH_MINUTES"] ?? "6")! * 60
final class Box: @unchecked Sendable {
    let lock = NSLock()
    var found: [UInt64] = []
    var tried = 0
}
for variant in variants {
    let rules = variant.rules
    let box = Box()
    let start = Date()
    let workers = ProcessInfo.processInfo.activeProcessorCount
    DispatchQueue.concurrentPerform(iterations: workers) { worker in
        var seed = UInt64(worker + 1)
        while Date().timeIntervalSince(start) < perVariant {
            box.lock.lock(); let done = box.found.count >= count; box.lock.unlock()
            if done { break }
            // Seeds spread out so different deals of different variants don't line up.
            let dealSeed = seed &* 2_654_435_761 % 4_294_967_291
            let outcome = Solver(rules: rules, budget: budget).solve(rules.deal(seed: dealSeed))
            box.lock.lock()
            box.tried += 1
            if case .won = outcome { box.found.append(dealSeed) }
            box.lock.unlock()
            seed += UInt64(workers)
        }
    }
    let found = Array(box.found.sorted().prefix(count))
    all[variant.id] = found
    print(variant.id.padding(toLength: 20, withPad: " ", startingAt: 0), "\(found.count) won of \(box.tried) tried in \(Int(Date().timeIntervalSince(start)))s")
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    try encoder.encode(all).write(to: url)
}
