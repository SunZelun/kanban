// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "kanban",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .executable(
            name: "KanbanApp",
            targets: ["KanbanApp"]
        ),
    ],
    targets: [
        .executableTarget(
            name: "KanbanApp",
            exclude: ["Info.plist"],
            linkerSettings: [
                .unsafeFlags([
                    "-Xlinker", "-sectcreate",
                    "-Xlinker", "__TEXT",
                    "-Xlinker", "__info_plist",
                    "-Xlinker", "Sources/KanbanApp/Info.plist",
                ]),
            ]
        ),
        .testTarget(
            name: "KanbanAppTests",
            dependencies: ["KanbanApp"]
        ),
    ]
)
