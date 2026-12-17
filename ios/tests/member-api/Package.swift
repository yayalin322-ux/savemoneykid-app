// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "MemberContractTests", targets: [
    .target(name: "MemberContract"),
    .testTarget(name: "MemberContractTests", dependencies: ["MemberContract"]),
])
