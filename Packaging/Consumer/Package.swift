// swift-tools-version:6.0
import Foundation
import PackageDescription

guard let versionString = ProcessInfo.processInfo.environment["PVHASHING_TEST_VERSION"],
      let version = Version(versionString) else {
    fatalError("Set PVHASHING_TEST_VERSION to the published release to test.")
}

let package = Package(
    name: "PublishedPVHashingConsumer",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(url: "https://github.com/Provenance-Emu/PVHashing.git", exact: version),
        .package(url: "https://github.com/Provenance-Emu/PVLogging.git", from: "1.0.0")
    ],
    targets: [
        .testTarget(
            name: "PublishedPVHashingTests",
            dependencies: [
                .product(name: "PVHashing", package: "PVHashing"),
                .product(name: "PVLogging", package: "PVLogging")
            ]
        )
    ]
)
