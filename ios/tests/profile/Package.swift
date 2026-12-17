// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "ProfileCoreTests", targets: [
    .target(name: "ProfileCore"),
    .testTarget(name: "ProfileCoreTests", dependencies: ["ProfileCore"]),
])
