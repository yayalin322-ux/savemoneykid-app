// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "MascotTests", targets: [
    .target(name: "MascotCore"),
    .testTarget(name: "MascotCoreTests", dependencies: ["MascotCore"]),
])
