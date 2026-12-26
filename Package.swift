// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Coolomb",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "CoolombCore", targets: ["CoolombCore"])
    ],
    targets: [
        .target(name: "CoolombCore"),
        .testTarget(name: "CoolombCoreTests", dependencies: ["CoolombCore"])
    ]
)
