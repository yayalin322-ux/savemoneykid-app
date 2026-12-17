// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "PrivacyCoreTests", targets: [
    .target(name: "PrivacyCore"),
    .testTarget(name: "PrivacyCoreTests", dependencies: ["PrivacyCore"]),
])
