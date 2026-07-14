// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "mac-audio-engine",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "mac-audio-engine", targets: ["mac-audio-engine"])
    ],
    dependencies: [],
    targets: [
        .executableTarget(
            name: "mac-audio-engine",
            dependencies: [],
            path: "Sources/mac-audio-engine",
            linkerSettings: [
                .linkedFramework("AVFoundation"),
                .linkedFramework("AVFAudio"),
                .linkedFramework("CoreAudio"),
                .linkedFramework("AudioToolbox"),
                .linkedFramework("Accelerate")
            ]
        )
    ]
)
