// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Groove",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "Groove", path: "Sources/Groove")
    ]
)
