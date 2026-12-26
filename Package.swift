// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Solitaire",
    platforms: [.macOS("15.0"), .iOS("18.0")],
    products: [
        // The rules of every game, the hint and the solver. Used by the app, which is built from App/project.yml.
        .library(name: "SolitaireCore", targets: ["SolitaireCore"]),
    ],
    targets: [
        .target(name: "SolitaireCore", path: "Sources/SolitaireCore", resources: [.copy("Resources/winnable.json")]),
        .executableTarget(name: "MakeIcon", path: "Tools/MakeIcon"),
        // How often the solver wins each game: swift run -c release Bench [deals] [budget] [game…]
        .executableTarget(name: "Bench", dependencies: ["SolitaireCore"], path: "Tools/Bench"),
        .testTarget(name: "SolitaireCoreTests", dependencies: ["SolitaireCore"], path: "Tests/SolitaireCoreTests"),
    ]
)
