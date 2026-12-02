// swift-tools-version: 6.2
import PackageDescription

// HubDesign : jetons et polices de la charte « Luina Harness » (design/charte). Presentation pure : aucune regle metier, aucune
// dependance (ni tierce, ni HubCore, ni HubShared), aucune chaine affichee ou lue par VoiceOver. Lie a l'APP seule, jamais au helper
// (check-release-binary.sh le verifie).
// Ressources : les polices (SIL OFL 1.1) et leurs licences sont copiees telles quelles (`.copy` : un dossier par famille, sinon les
// deux `OFL.txt` entreraient en collision).
let package = Package(
    name: "HubDesign",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "HubDesign", targets: ["HubDesign"])
    ],
    targets: [
        .target(
            name: "HubDesign",
            resources: [.copy("Resources/Fonts")],
            swiftSettings: [.treatAllWarnings(as: .error)]
        ),
        .testTarget(
            name: "HubDesignTests",
            dependencies: ["HubDesign"],
            swiftSettings: [.treatAllWarnings(as: .error)]
        )
    ],
    swiftLanguageModes: [.v6]
)
