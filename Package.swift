// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TodoList",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "TodoCore",
            targets: ["TodoCore"]
        ),
        .executable(
            name: "TodoList",
            targets: ["TodoApp"]
        )
    ],
    targets: [
        .target(
            name: "TodoCore",
            linkerSettings: [
                .linkedLibrary("sqlite3")
            ]
        ),
        .executableTarget(
            name: "TodoApp",
            dependencies: ["TodoCore"]
        ),
        .testTarget(
            name: "TodoCoreTests",
            dependencies: ["TodoCore"]
        )
    ]
)
