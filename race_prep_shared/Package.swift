// swift-tools-version: 5.9
import PackageDescription

// Note: Package.swift must be named exactly "Package.swift" — Swift Package Manager requirement.
let package = Package(
    name: "RacePrepShared",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "RacePrepShared", targets: ["RacePrepShared"]),
    ],
    targets: [
        .target(
            name: "RacePrepShared",
            path: "sources/race_prep_shared"
        ),
        .testTarget(
            name: "RacePrepSharedTests",
            dependencies: ["RacePrepShared"],
            path: "tests/race_prep_shared_tests"
        ),
    ]
)
