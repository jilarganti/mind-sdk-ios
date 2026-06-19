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
            exclude: ["ScreenExtension.swift", "ScreenExtensionLifecycle.h", "ScreenExtensionLifecycle.m"]
        ),
        .target(
            name: "MindSDKExtension",
            dependencies: ["ScreenExtensionLifecycle"],
            path: "Sources",
            sources: ["ScreenExtension.swift"]
        ),
        .target(
            name: "ScreenExtensionLifecycle",
            dependencies: [],
            path: "Sources",
            sources: ["ScreenExtensionLifecycle.h", "ScreenExtensionLifecycle.m"],
            publicHeadersPath: "."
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
