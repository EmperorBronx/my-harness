// swift-tools-version: 6.2
import PackageDescription

// HubShared : contrat entre l'app et le helper XPC (types, protocole, machine a etats, mock DEBUG).
// Aucune dependance (ni tierce, ni HubCore, ni SwiftUI/AppKit). Tout est Sendable.
// Une seule ressource : le catalogue de chaines des messages de `RepositoryReferenceError`.
let package = Package(
    name: "HubShared",
    defaultLocalization: "fr",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "HubShared", targets: ["HubShared"])
    ],
    targets: [
        .target(
            name: "HubShared",
            resources: [.process("Resources")],
            swiftSettings: [.treatAllWarnings(as: .error)]
        ),
        .testTarget(
            name: "HubSharedTests",
            dependencies: ["HubShared"]
        )
    ],
    swiftLanguageModes: [.v6]
)
