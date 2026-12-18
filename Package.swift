// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LaunchGrace",
    defaultLocalization: "zh-Hans",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "LaunchGraceCore", targets: ["LaunchGraceCore"]),
        .executable(name: "LaunchGrace", targets: ["LaunchGraceApp"])
    ],
    targets: [
        .target(
            name: "LaunchGraceCore",
            path: "Sources/LaunchGraceCore"
        ),
        .executableTarget(
            name: "LaunchGraceApp",
            dependencies: ["LaunchGraceCore"],
            path: "Sources/LaunchGraceApp"
        ),
        .executableTarget(
            name: "LaunchGraceSelfTest",
            dependencies: ["LaunchGraceCore"],
            path: "Tests/LaunchGraceSelfTest"
        )
    ]
)
