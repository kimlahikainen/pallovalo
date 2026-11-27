// swift-tools-version:5.9
// Tällä paketilla ajetaan logiikan testit millä tahansa koneella (myös Windows/Linux):
//   swift test
import PackageDescription

let package = Package(
    name: "PallovaloLogic",
    targets: [
        .target(name: "PallovaloLogic", path: "Sources", sources: ["LampLogic.swift"]),
        .testTarget(name: "PallovaloLogicTests", dependencies: ["PallovaloLogic"], path: "Tests"),
    ]
)
