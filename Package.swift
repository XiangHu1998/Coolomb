// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Coolomb",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "CoolombCore", targets: ["CoolombCore"]),
        .executable(name: "Coolomb", targets: ["Coolomb"])
    ],
    targets: [
        .target(name: "CoolombCore"),
        .target(name: "CoolombSystem", dependencies: ["CoolombCore"]),
        .executableTarget(name: "Coolomb", dependencies: ["CoolombCore", "CoolombSystem"]),
        .testTarget(name: "CoolombCoreTests", dependencies: ["CoolombCore"]),
        .testTarget(name: "CoolombSystemTests", dependencies: ["CoolombSystem"])
    ]
)
