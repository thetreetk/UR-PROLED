// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "ur-proled",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "ur-proled", path: "Sources/ur-proled")
    ]
)
