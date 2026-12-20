// swift-tools-version: 6.4

import PackageDescription

/// Swift 6, plus what Xcode 27 turns on for a new app: the two upcoming features
/// behind approachable concurrency, and imports that each file has to name itself.
let modern: [SwiftSetting] = [
    .swiftLanguageMode(.v6),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .enableUpcomingFeature("InferIsolatedConformances"),
    .enableUpcomingFeature("MemberImportVisibility")
]

let package = Package(
    name: "ImperatorClock",
    platforms: [
        .macOS("27.3")
    ],
    targets: [
        // Shared seven-segment renderer, skins and neon styling. Used by the app,
        // the widget extension and the preview/verification tool.
        //
        // No main actor default here: the widget's timeline provider runs off the
        // main thread and reads the shared file and its preferences through this
        // module, and SwiftUI may ask a Shape for its path off the main thread too.
        // The views are main actor through `View` all the same.
        .target(
            name: "ClockCore",
            path: "Sources/ClockCore",
            swiftSettings: modern
        ),
        // Menu bar app: settings popover + optional desktop clock window.
        // Main actor by default: the work is AppKit and SwiftUI work. What runs
        // off the main thread says so with `nonisolated`.
        .executableTarget(
            name: "ImperatorClock",
            dependencies: ["ClockCore"],
            path: "Sources/ImperatorClock",
            swiftSettings: modern + [.defaultIsolation(MainActor.self)]
        ),
        // WidgetKit extension binary. The Makefile wraps it in ClockWidget.appex.
        //
        // No main actor default here either: WidgetKit calls the timeline provider
        // off the main thread, and the view and the widget are main actor through
        // `View` and `Widget` without it.
        .executableTarget(
            name: "ClockWidget",
            dependencies: ["ClockCore"],
            path: "Sources/ClockWidget",
            swiftSettings: modern,
            // Every shipping macOS widget extension enters through Foundation's
            // extension bootstrap: Apple's own WorldClock, Notes and Weather
            // widgets all carry references to _NSExtensionMain. A SwiftPM build
            // does not, so WidgetKit's main falls into ExtensionFoundation,
            // fails to recognise the extension type and returns, and the process
            // exits before it can answer getAllDescriptors.
            linkerSettings: [.unsafeFlags([
                "-Xlinker", "-e", "-Xlinker", "_NSExtensionMain"
            ])]
        ),
        // Headless renderer used for visual review and for the numeric gates.
        // Never shipped inside the app bundle.
        .executableTarget(
            name: "ClockPreview",
            dependencies: ["ClockCore"],
            path: "Sources/ClockPreview",
            swiftSettings: modern + [.defaultIsolation(MainActor.self)]
        )
    ]
)
