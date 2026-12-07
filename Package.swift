// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "CampSensors",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "CampSensorsApp", targets: ["CampSensorsApp"]),
        .executable(name: "camp-sensors", targets: ["CampSensorsCLI"]),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser", from: "1.5.0"),
    ],
    targets: [
        .target(name: "CampSensorsCore"),
        .target(name: "CampSensorsBluetooth", dependencies: ["CampSensorsCore"]),
        .executableTarget(
            name: "CampSensorsApp",
            dependencies: ["CampSensorsCore", "CampSensorsBluetooth"]
        ),
        .executableTarget(
            name: "CampSensorsCLI",
            dependencies: [
                "CampSensorsCore",
                "CampSensorsBluetooth",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ],
            linkerSettings: [
                .unsafeFlags([
                    "-Xlinker", "-sectcreate",
                    "-Xlinker", "__TEXT",
                    "-Xlinker", "__info_plist",
                    "-Xlinker", "Support/CLI/Info.plist",
                ]),
            ]
        ),
        .testTarget(
            name: "CampSensorsCoreTests",
            dependencies: ["CampSensorsCore"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
