// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "commonmark-swift",
    platforms: [.macOS(.v13), .iOS(.v16)],
    products: [
        .library(name: "CommonMark", targets: ["CommonMark"]),
        .library(name: "CommonMarkTestUtil", targets: ["CommonMarkTestUtil"]),
        .library(name: "CommonMarkExtGFMStrikethrough", targets: ["CommonMarkExtGFMStrikethrough"]),
        .library(name: "CommonMarkExtIns", targets: ["CommonMarkExtIns"]),
        .library(name: "CommonMarkExtHeadingAnchor", targets: ["CommonMarkExtHeadingAnchor"]),
        .library(name: "CommonMarkExtTaskListItems", targets: ["CommonMarkExtTaskListItems"]),
        .library(name: "CommonMarkExtImageAttributes", targets: ["CommonMarkExtImageAttributes"]),
        .library(name: "CommonMarkExtAutolink", targets: ["CommonMarkExtAutolink"]),
        .library(name: "CommonMarkExtYAMLFrontMatter", targets: ["CommonMarkExtYAMLFrontMatter"]),
        .library(name: "CommonMarkExtGFMTables", targets: ["CommonMarkExtGFMTables"]),
        .library(name: "CommonMarkExtGFMAlerts", targets: ["CommonMarkExtGFMAlerts"]),
        .library(name: "CommonMarkExtFootnotes", targets: ["CommonMarkExtFootnotes"]),
        .library(name: "CommonMarkUI", targets: ["CommonMarkUI"]),
    ],
    targets: [
        .target(
            name: "CommonMarkHTMLParserC",
            linkerSettings: [.linkedLibrary("xml2")]
        ),
        .target(
            name: "CommonMark",
            dependencies: ["CommonMarkHTMLParserC"],
            resources: [.copy("Resources/entities.txt")]
        ),
        .target(
            name: "CommonMarkTestUtil",
            dependencies: ["CommonMark"]
        ),
        .target(
            name: "CommonMarkExtGFMStrikethrough",
            dependencies: ["CommonMark"]
        ),
        .target(
            name: "CommonMarkExtIns",
            dependencies: ["CommonMark"]
        ),
        .target(
            name: "CommonMarkExtHeadingAnchor",
            dependencies: ["CommonMark"]
        ),
        .target(
            name: "CommonMarkExtTaskListItems",
            dependencies: ["CommonMark"]
        ),
        .target(
            name: "CommonMarkExtImageAttributes",
            dependencies: ["CommonMark"]
        ),
        .target(
            name: "CommonMarkExtAutolink",
            dependencies: ["CommonMark"]
        ),
        .target(
            name: "CommonMarkExtYAMLFrontMatter",
            dependencies: ["CommonMark"]
        ),
        .target(
            name: "CommonMarkExtGFMTables",
            dependencies: ["CommonMark"]
        ),
        .target(
            name: "CommonMarkExtGFMAlerts",
            dependencies: ["CommonMark"]
        ),
        .target(
            name: "CommonMarkExtFootnotes",
            dependencies: ["CommonMark"]
        ),
        .target(
            name: "CommonMarkUI",
            dependencies: [
                "CommonMark", "CommonMarkExtGFMStrikethrough", "CommonMarkExtIns",
                "CommonMarkExtHeadingAnchor", "CommonMarkExtTaskListItems",
                "CommonMarkExtImageAttributes", "CommonMarkExtAutolink",
                "CommonMarkExtYAMLFrontMatter", "CommonMarkExtGFMTables",
                "CommonMarkExtGFMAlerts", "CommonMarkExtFootnotes",
            ],
            resources: [.copy("default.css")]
        ),
        .testTarget(
            name: "CommonMarkUITests",
            dependencies: ["CommonMarkUI", "CommonMark"]
        ),
        .testTarget(
            name: "CommonMarkExtFootnotesTests",
            dependencies: ["CommonMarkExtFootnotes", "CommonMark", "CommonMarkTestUtil"]
        ),
        .testTarget(
            name: "CommonMarkExtGFMAlertsTests",
            dependencies: ["CommonMarkExtGFMAlerts", "CommonMark", "CommonMarkTestUtil"],
            resources: [.copy("Resources")]
        ),
        .testTarget(
            name: "CommonMarkExtGFMTablesTests",
            dependencies: ["CommonMarkExtGFMTables", "CommonMark", "CommonMarkTestUtil"],
            resources: [.copy("Resources")]
        ),
        .testTarget(
            name: "CommonMarkExtYAMLFrontMatterTests",
            dependencies: ["CommonMarkExtYAMLFrontMatter", "CommonMark", "CommonMarkTestUtil"]
        ),
        .testTarget(
            name: "CommonMarkExtAutolinkTests",
            dependencies: ["CommonMarkExtAutolink", "CommonMark", "CommonMarkTestUtil"]
        ),
        .testTarget(
            name: "CommonMarkExtImageAttributesTests",
            dependencies: ["CommonMarkExtImageAttributes", "CommonMark", "CommonMarkTestUtil"]
        ),
        .testTarget(
            name: "CommonMarkExtTaskListItemsTests",
            dependencies: ["CommonMarkExtTaskListItems", "CommonMark", "CommonMarkTestUtil"]
        ),
        .testTarget(
            name: "CommonMarkExtHeadingAnchorTests",
            dependencies: ["CommonMarkExtHeadingAnchor", "CommonMark", "CommonMarkTestUtil"]
        ),
        .testTarget(
            name: "CommonMarkExtInsTests",
            dependencies: ["CommonMarkExtIns", "CommonMark", "CommonMarkTestUtil"]
        ),
        .testTarget(
            name: "CommonMarkExtGFMStrikethroughTests",
            dependencies: ["CommonMarkExtGFMStrikethrough", "CommonMark", "CommonMarkTestUtil"],
            resources: [.copy("Resources")]
        ),
        .testTarget(
            name: "CommonMarkTests",
            dependencies: ["CommonMark", "CommonMarkTestUtil"],
            resources: [.copy("Resources")]
        ),
    ]
)
