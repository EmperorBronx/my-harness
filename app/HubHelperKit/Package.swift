// swift-tools-version: 6.2
import PackageDescription

// HubHelperKit : implementation PRIVILEGIEE du helper (lot 4a-3), testable sans XPC.
// PathPolicy, GitEngine, askpass ephemere, journal, Reaper, registre de projets, detection des Outils en ligne de commande,
// et le serveur XPC (dispatch du contrat). Dependance unique : HubShared. AUCUNE dependance a HubCore, SwiftData, SwiftUI,
// aux fournisseurs d'IA ni au Trousseau (architecture §3.5, §6.4).
let package = Package(
    name: "HubHelperKit",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "HubHelperKit", targets: ["HubHelperKit"])
    ],
    dependencies: [
        .package(path: "../HubShared")
    ],
    targets: [
        .target(
            name: "HubHelperKit",
            dependencies: [.product(name: "HubShared", package: "HubShared")]
        ),
        // Processus de test UNIQUEMENT (jamais livre) : heberge un `HelperService` pour pouvoir le tuer (`kill -9`) en plein clonage
        // et verifier le Reaper (les enfants survivent a la mort de leur parent, spike « survie »).
        .executableTarget(
            name: "HubHelperKitDriver",
            dependencies: ["HubHelperKit", .product(name: "HubShared", package: "HubShared")]
        ),
        .testTarget(
            name: "HubHelperKitTests",
            dependencies: ["HubHelperKit", .product(name: "HubShared", package: "HubShared")]
        )
    ],
    swiftLanguageModes: [.v6]
)
