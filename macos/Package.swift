// swift-tools-version:5.9
// 📦 project setup (like package.json)
import PackageDescription

let package = Package(
    name: "DesktopPet",
    platforms: [.macOS(.v14)],  // needs macOS 14+
    targets: [
        // the app itself
        .executableTarget(name: "DesktopPet", path: "Sources/DesktopPet")
    ]
)
