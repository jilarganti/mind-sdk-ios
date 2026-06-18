// swift-tools-version:5.5.0
import PackageDescription

let package = Package(
    name: "MindSDK",
    platforms: [
        .iOS(.v12)
    ],
    products: [
        .library(name: "MindSDK", targets: ["MindSDK"]),
        .library(name: "MindSDKExtension", targets: ["MindSDKExtension"])
    ],
    dependencies: [
        .package(url: "https://github.com/google/promises.git", from: "2.4.0")
    ],
    targets: [
        .target(
            name: "MindSDK",
            dependencies: [.product(name: "Promises", package: "promises"), "WebRTC"],
            path: "Sources",
            exclude: ["ScreenExtension.swift"]
        ),
        .target(
            name: "MindSDKExtension",
            dependencies: [],
            path: "Sources",
            sources: ["ScreenExtension.swift"]
        ),
        .binaryTarget(
            name: "WebRTC",
            path: "WebRTC/WebRTC.xcframework"
        ),
        .testTarget(
            name: "MindSDKTests",
            dependencies: ["MindSDK"],
            path: "Tests"
        )
    ]
)
