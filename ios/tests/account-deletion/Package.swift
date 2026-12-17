// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "DeletionCoreTests", targets: [
    .target(name: "DeletionCore"),
    .testTarget(name: "DeletionCoreTests", dependencies: ["DeletionCore"]),
])
