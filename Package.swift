// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "Serein",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "Serein", targets: ["SereinApp"])
    ],
    targets: [
        .executableTarget(
            name: "SereinApp",
            path: "Sources/SereinApp"
        ),
        .testTarget(
            name: "SereinTests",
            dependencies: ["SereinApp"],
            path: "Tests/SereinTests"
        )
    ],
    swiftLanguageVersions: [.v5]
)
