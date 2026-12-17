// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "SettingsCoreTests", targets: [
    .target(name: "SettingsCore"),
    .testTarget(name: "SettingsCoreTests", dependencies: ["SettingsCore"]),
])
