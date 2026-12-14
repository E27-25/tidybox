// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "TidyBox",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "TidyCore", targets: ["TidyCore"]),
        .executable(name: "TidyBox", targets: ["TidyBox"]),
    ],
    targets: [
        .target(name: "TidyCore"),
        .executableTarget(name: "TidyBox", dependencies: ["TidyCore"]),
        .testTarget(name: "TidyCoreTests", dependencies: ["TidyCore"]),
    ]
)
