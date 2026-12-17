// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ReceiptCoreTests",
    products: [.library(name: "ReceiptCore", targets: ["ReceiptCore"])],
    targets: [
        .target(name: "ReceiptCore"),
        .testTarget(name: "ReceiptCoreTests", dependencies: ["ReceiptCore"], resources: [.process("mof-qr-examples.json")]),
    ]
)
