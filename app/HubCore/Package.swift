// swift-tools-version: 6.2
import PackageDescription

// HubCore : module coeur (regles metier, fournisseurs d'IA, identifiants, persistance).
// Aucune dependance a SwiftUI/AppKit. Aucune dependance tierce.
let package = Package(
    name: "HubCore",
    defaultLocalization: "fr",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "HubCore", targets: ["HubCore"])
    ],
    dependencies: [
        // Contrat app <-> helper (types, protocole, mock DEBUG) : HubCore le consomme, il n'en garde aucune copie.
        .package(path: "../HubShared")
    ],
    targets: [
        .target(
            name: "HubCore",
            dependencies: [.product(name: "HubShared", package: "HubShared")],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "HubCoreTests",
            dependencies: ["HubCore", .product(name: "HubShared", package: "HubShared")],
            resources: [.copy("Fixtures")]
        )
    ],
    swiftLanguageModes: [.v6]
)
