// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "FoqosTectonic",
    platforms: [
        .iOS(.v13),
        .macOS(.v11),
    ],
    products: [
        .library(
            name: "FoqosTectonicRuntime",
            targets: ["FoqosTectonicRuntime"]
        ),
    ],
    targets: [
        .binaryTarget(
            name: "FoqosTectonicCore",
            path: "Frameworks/FoqosTectonic.xcframework"
        ),
        .target(
            name: "FoqosTectonicRuntime",
            dependencies: ["FoqosTectonicCore"],
            resources: [
                .copy("Resources/tectonic-bundle"),
            ],
            linkerSettings: [
                .linkedFramework("Foundation"),
                .linkedFramework("CoreFoundation"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("CoreText"),
                .linkedLibrary("c++"),
                .linkedLibrary("expat"),
                .linkedLibrary("icucore"),
                .linkedLibrary("z"),
            ]
        ),
        .testTarget(
            name: "FoqosTectonicRuntimeTests",
            dependencies: ["FoqosTectonicRuntime"]
        ),
    ]
)
