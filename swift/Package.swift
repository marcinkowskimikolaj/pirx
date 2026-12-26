// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "pirx",
    platforms: [.macOS(.v15)],
    products: [
        .executable(name: "PirxBar", targets: ["PirxBar"]),
    ],
    dependencies: [
        // Speech on this Mac, on the Neural Engine: Parakeet and Whisper.
        .package(url: "https://github.com/FluidInference/FluidAudio", exact: "0.18.8", traits: []),
        .package(url: "https://github.com/argmaxinc/argmax-oss-swift", exact: "1.2.0"),
        // Its arithmetic decides what is heard: exact, so a new version is measured first.
        .package(url: "https://github.com/PycKamil/swift-aec3", exact: "0.1.0"),
    ],
    targets: [
        .target(name: "PirxLiteRT"),
        .target(name: "PirxCore", dependencies: ["PirxLiteRT"]),
        // Pinned sherpa-onnx c-api.h (v2.0.4) as an imported C target: the
        // real structs for PirxVoice's dlopen'd function table.
        // Header-only; the dylib itself is loaded at runtime.
        .target(name: "CSherpaOnnx", publicHeadersPath: "include"),
        // sizeof/offsetof probe for the layout unit tests (see
        // SherpaStructTests).
        .target(name: "SherpaLayoutProbe", dependencies: ["CSherpaOnnx"]),
        .target(name: "PirxVoice", dependencies: [
            "PirxCore", "CSherpaOnnx", .product(name: "AEC3", package: "swift-aec3"),
        ]),
        .target(name: "PirxSession", dependencies: ["PirxCore", "PirxVoice"]),
        // Pirx with Claude: one field at the top of the screen, in Polish.
        .executableTarget(name: "PirxBar", dependencies: [
            "PirxSession",
            .product(name: "FluidAudio", package: "FluidAudio"), .product(name: "WhisperKit", package: "argmax-oss-swift"),
        ]),
        .testTarget(name: "PirxCoreTests", dependencies: ["PirxCore", "PirxLiteRT"]),
        .testTarget(name: "PirxVoiceTests", dependencies: ["PirxVoice", "SherpaLayoutProbe"]),
        .testTarget(name: "PirxSessionTests", dependencies: ["PirxSession"]),
        .testTarget(name: "PirxBarTests", dependencies: ["PirxBar"]),
    ]
)