// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "HoldOn",
    defaultLocalization: "zh-Hans",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "HoldOnCore", targets: ["HoldOnCore"]),
        .executable(name: "HoldOn", targets: ["HoldOnApp"])
    ],
    targets: [
        .target(
            name: "HoldOnCore",
            path: "Sources/HoldOnCore"
        ),
        .executableTarget(
            name: "HoldOnApp",
            dependencies: ["HoldOnCore"],
            path: "Sources/HoldOnApp"
        ),
        .executableTarget(
            name: "HoldOnSelfTest",
            dependencies: ["HoldOnCore"],
            path: "Tests/HoldOnSelfTest"
        )
    ]
)
