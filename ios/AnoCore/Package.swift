// swift-tools-version: 5.9
import PackageDescription

// Platform-independent domain logic. It must only import Foundation so that it
// can be tested quickly on any machine, without a simulator.
let package = Package(
    name: "AnoCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "AnoCore", targets: ["AnoCore"])],
    targets: [
        .target(name: "AnoCore"),
        .testTarget(name: "AnoCoreTests", dependencies: ["AnoCore"]),
    ]
)
