// swift-tools-version:6.0
import Foundation
import PackageDescription

// Populated only in the generated release tag.
let binaryRelease: (version: String, checksums: [String: String])? = ("1.0.0", ["PVHashing": "8b8959acc8764bf70106e92ae0ad1a78250d4d1a0a11f82bd8c3e4c8839a7bbe"])
let environment = ProcessInfo.processInfo.environment
let libraryType: Product.Library.LibraryType? = environment["PV_XCFRAMEWORK_BUILD"] != nil ? .dynamic : nil

#if os(Linux)
let buildFromSource = true
let loggingProduct = "PVLogging"
let sourceDependencies: [Package.Dependency] = [
    .package(url: "https://github.com/apple/swift-crypto.git", from: "3.0.0")
]
let sourceImports: [Target.Dependency] = [
    .product(name: "Crypto", package: "swift-crypto")
]
#else
let buildFromSource = binaryRelease == nil || environment["PV_BUILD_FROM_SOURCE"] != nil
let loggingProduct = "PVLoggingCore"
// Checksum is an opt-in source implementation. Its objects must stay out of the release framework.
let sourceDependencies: [Package.Dependency] = libraryType == nil ? [
    .package(url: "https://github.com/JoeMatt/Checksum.git", from: "1.1.1")
] : []
let sourceImports: [Target.Dependency] = libraryType == nil ? [
    .product(name: "Checksum", package: "Checksum")
] : []
#endif

let logging: Target.Dependency = .product(name: loggingProduct, package: "PVLogging")
let sourceTargets: [Target] = [
    .target(
        name: "PVHashing",
        dependencies: [logging] + sourceImports,
        resources: [
            .copy("PrivacyInfo.xcprivacy"),
            .copy("ProvenanceLicense.md"),
            .copy("ChecksumLicense.txt")
        ]
    ),
    .testTarget(
        name: "PVHashingTests",
        dependencies: ["PVHashing"],
        resources: [.copy("Resources/testFile.txt"), .copy("Resources/CHD")]
    )
]

let binaryTargets: [Target] = binaryRelease.map { release in
    release.checksums.sorted { $0.key < $1.key }.map { module, checksum in
        let url = "https://github.com/Provenance-Emu/PVHashing/releases/download/\(release.version)"
        return .binaryTarget(
            name: module,
            url: "\(url)/\(module).xcframework.zip",
            checksum: checksum
        )
    } + [
        .target(name: "PVHashingDependencies", dependencies: [logging], path: "Sources/BinaryDependencies")
    ]
} ?? []

let package = Package(
    name: "PVHashing",
    platforms: [
        .iOS(.v17),
        .tvOS(.v17),
        .watchOS(.v9),
        .macOS(.v14),
        .macCatalyst(.v17),
        .visionOS(.v1)
    ],
    products: [
        .library(
            name: "PVHashing",
            type: buildFromSource ? libraryType : nil,
            targets: buildFromSource ? ["PVHashing"] : ["PVHashing", "PVHashingDependencies"]
        )
    ],
    dependencies: [
        .package(url: "https://github.com/Provenance-Emu/PVLogging.git", from: "1.0.0")
    ] + (buildFromSource ? sourceDependencies : []),
    targets: buildFromSource ? sourceTargets : binaryTargets,
    swiftLanguageModes: [.v5, .v6],
    cLanguageStandard: .gnu17,
    cxxLanguageStandard: .gnucxx20
)
