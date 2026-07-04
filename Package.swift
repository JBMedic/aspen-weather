// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "AspenWeather",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "AspenWeather", targets: ["AspenWeather"])
    ],
    targets: [
        .executableTarget(
            name: "AspenWeather",
            path: "Sources/AspenWeather"
        )
    ]
)
