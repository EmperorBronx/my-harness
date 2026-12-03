import AppKit
import SwiftUI
import Testing
@testable import HubDesign

@Suite("Surfaces et marque : confirmation, boutons de meme largeur, symbole")
@MainActor
struct SurfaceComponentTests {
    @Test("Confirmation : 300 pt, 380 pt pour un texte long (C30)")
    func confirmWidth() {
        let short = HubConfirmDialog<EmptyView>.width(
            title: "Supprimer « Notes » ?",
            message: "Les messages de cette conversation seront supprimés de ce Mac. Cette action est définitive.")
        #expect(short == 300)
        let long = HubConfirmDialog<EmptyView>.width(title: "Titre", message: String(repeating: "mot ", count: 60))
        #expect(long == 380)
    }

    @Test("Boutons de meme largeur : cote a cote si le plus long tient dans sa part, empiles sinon")
    func equalWidth() {
        #expect(HubEqualWidthLayout.isHorizontal(idealWidths: [80, 100], spacing: 8, available: 260))
        // La somme tient (60 + 170 + 8), mais pas deux fois le plus long : empiles plutot que tronques.
        #expect(!HubEqualWidthLayout.isHorizontal(idealWidths: [60, 170], spacing: 8, available: 260))
        #expect(HubEqualWidthLayout.isHorizontal(idealWidths: [], spacing: 8, available: 0))
    }

    @Test("Marque : copie embarquee identique, octet pour octet, au symbole retenu de design/logo")
    func brandAsset() throws {
        let embedded = try #require(HubBrandAssets.symbolURL, "symbole absent des ressources du package")
        let original = RepositoryFiles.app.deletingLastPathComponent().appending(path: "design/logo/luina-l-orbite-solaire.png")
        #expect(try Data(contentsOf: embedded) == Data(contentsOf: original))

        let image = try #require(HubBrandAssets.symbol)
        let representation = try #require(image.representations.first)
        #expect(representation.pixelsWide == representation.pixelsHigh && representation.pixelsWide >= 1024)
        #expect(HubMetrics.brandCornerRatio == 0.2237)
        #expect(HubMetrics.emptyStateBrandSize == 44 && HubMetrics.confirmBrandSize == 48)
    }
}

/// Regles verifiables de la SPEC §7 sur les sources. Les ecrans des lots suivants rejoindront `migratedAppFiles`.
@Suite("Regles de la charte sur les sources")
struct CharterRuleTests {
    static let migratedAppFiles = [
        "Hub/Views/ChatSectionView.swift", "Hub/Views/ComposerView.swift", "Hub/Views/ConfirmSheet.swift",
        "Hub/Views/ConversationDetailView.swift", "Hub/Views/EmptyStateView.swift", "Hub/Views/MessageContentView.swift",
        "Hub/Views/StatusBannerView.swift", "Hub/Views/ThreadView.swift", "Hub/Support/CodeHighlighter.swift",
        // Lot B : coque et listes.
        "Hub/Views/SidebarView.swift", "Hub/Views/RootView.swift", "Hub/Views/ConversationListView.swift",
        "Hub/Views/ProjectsSectionView.swift",
        // Lot C : Reglages et Projets (dont les feuilles et le bandeau « pret » de `ProjectSheets.swift`).
        "Hub/Views/AccountsView.swift", "Hub/Views/GitHubSettingsView.swift", "Hub/Views/ModelsSectionView.swift",
        "Hub/Views/ModelFormSheet.swift", "Hub/Views/ProjectDetailView.swift", "Hub/Views/ProjectSheets.swift",
        "Hub/Support/Announce.swift",
    ]

    /// Lignes de code (commentaires de ligne retires).
    private func code(_ url: URL) throws -> [Substring] {
        try RepositoryFiles.text(url).split(separator: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
    }

    private func packageSources() throws -> [URL] {
        let sources = RepositoryFiles.package.appending(path: "Sources")
        let enumerator = try #require(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
        return enumerator.compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
    }

    @Test("Vues migrees : ni `Theme.`, ni couleur litterale, ni police systeme de legende, ni verre, ni rayon litteral")
    func migratedViews() throws {
        let forbidden = #/\bTheme\.|\bColor\(|NSColor\(|\.red\b|\.white\b|\.black\b|\.font\(\.(system|caption|callout|body|headline|subheadline|footnote|title|largeTitle)|glassEffect|\.glass\)|hubTint\(|prominent\(|cornerRadius: *[0-9]/#
        for path in Self.migratedAppFiles {
            for line in try code(RepositoryFiles.app.appending(path: path)) {
                // Exception : le chevron du bouton NATIF de barre d'outils suit les styles de texte du systeme.
                if line.contains("chevron.up.chevron.down") { continue }
                #expect(!line.contains(forbidden), "\(path) : \(line)")
            }
        }
    }

    @Test("R-C2 : l'ambre ne sert qu'au point « en cours », au curseur et a la barre d'element actif ; jamais dans les vues migrees")
    func amberUsage() throws {
        let amber = #/HubColor\.amber\b/#
        let allowed: Set<String> = ["HubRunningDot.swift", "HubSelectionBackground.swift", "HubStreamingText.swift"]
        let users = try packageSources().filter { file in
            try code(file).contains { $0.contains(amber) }
        }
        #expect(Set(users.map(\.lastPathComponent)) == allowed)
        for path in Self.migratedAppFiles {
            #expect(try !code(RepositoryFiles.app.appending(path: path)).contains { $0.contains(amber) }, "\(path)")
        }
    }

    @Test("R-C3 : `accent` n'est jamais une couleur de texte")
    func accentNeverAsText() throws {
        let forbidden = #/foregroundStyle\(HubColor\.accent\)|foregroundColor = HubColor\.accent$/#
        let files = try packageSources() + Self.migratedAppFiles.map { RepositoryFiles.app.appending(path: $0) }
        for file in files {
            for line in try code(file) {
                #expect(!line.contains(forbidden), "\(file.lastPathComponent) : \(line)")
            }
        }
    }

    @Test("R-G1, R-G3 : `glassEffect` dans `HubGlassSurface` seulement ; aucun bouton en verre")
    func glassOnlyInSurface() throws {
        let users = try packageSources().filter { file in try code(file).contains { $0.contains("glassEffect(") } }
        #expect(users.map(\.lastPathComponent) == ["HubGlassSurface.swift"])
        for file in try packageSources() {
            #expect(try !code(file).contains { $0.contains("buttonStyle(.glass") }, "\(file.lastPathComponent)")
        }
    }

    @Test("R-M2, E19 : la reduction des listes passe par `HubMotion` (aucune duree en dur)",
          arguments: ["Hub/Views/ChatSectionView.swift", "Hub/Views/ProjectsSectionView.swift"])
    func listAnimation(path: String) throws {
        let text = try RepositoryFiles.text(RepositoryFiles.app.appending(path: path))
        #expect(text.contains("HubMotion.animation(HubMotion.panelSpring, reduceMotion: reduceMotion)"))
        #expect(!text.contains("easeInOut(duration:"))
    }

    @Test("R-G1 : aucun verre dans l'app ; le bandeau « pret » passe par `HubToast`")
    func noGlassInApp() throws {
        let app = RepositoryFiles.app.appending(path: "Hub")
        let enumerator = try #require(FileManager.default.enumerator(at: app, includingPropertiesForKeys: nil))
        let files = enumerator.compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
        #expect(!files.isEmpty)
        for file in files {
            #expect(try !code(file).contains { $0.contains("glassEffect(") || $0.contains("buttonStyle(.glass") }, "\(file.lastPathComponent)")
        }
        let sheets = try RepositoryFiles.text(app.appending(path: "Views/ProjectSheets.swift"))
        let marker = try #require(sheets.range(of: "// MARK: - Bandeau « pret »"))
        let toast = sheets[marker.lowerBound...]
        #expect(toast.contains("HubToast(") && !toast.contains("Theme.") && !toast.contains("cornerRadius:"))
    }

    @Test("D1 : aucune teinte de fenetre ni de controle natif, dans aucune vue ; les controles suivent le reglage du systeme")
    func systemAccentForNativeControls() throws {
        let views = RepositoryFiles.app.appending(path: "Hub/Views")
        let enumerator = try #require(FileManager.default.enumerator(at: views, includingPropertiesForKeys: nil))
        let files = enumerator.compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
            + [RepositoryFiles.app.appending(path: "Hub/HubApp.swift")]
        #expect(files.count > 15)
        for file in files {
            for line in try code(file) {
                // Exception : la couleur des liens DANS le texte d'une reponse (`accentText`, R-C3) n'est pas un controle.
                if file.lastPathComponent == "MessageContentView.swift", line.contains(".tint(HubColor.accentText)") { continue }
                #expect(!line.contains("hubTint(") && !line.contains(".tint(HubColor.") && !line.contains(".tint(Theme."),
                        "\(file.lastPathComponent) : \(line)")
            }
        }
    }

    @Test("SECRET : les champs de cle et de jeton restent des `SecureField` ; `HubMaskedValue` ne recoit qu'une chaine masquee")
    func secretsPresentation() throws {
        let masks = [#"masked: String(repeating: "•", count: 16) + last4,"#, "masked: ProjectText.maskedToken(last4: last4),"]
        var callSites = 0
        for path in ["Hub/Views/AccountsView.swift", "Hub/Views/GitHubSettingsView.swift"] {
            let lines = try code(RepositoryFiles.app.appending(path: path)).map { $0.trimmingCharacters(in: .whitespaces) }
            #expect(lines.filter { $0.contains("SecureField(") }.count == 1, "\(path)")
            #expect(!lines.contains { $0.contains("TextField(") || $0.contains("textSelection(.enabled)") }, "\(path)")
            #expect(!lines.contains { $0.contains("Pasteboard") || $0.contains("print(") || $0.contains("Logger") }, "\(path)")
        }
        let app = RepositoryFiles.app.appending(path: "Hub")
        let enumerator = try #require(FileManager.default.enumerator(at: app, includingPropertiesForKeys: nil))
        for file in enumerator.compactMap({ $0 as? URL }).filter({ $0.pathExtension == "swift" }) {
            let lines = try code(file).map { $0.trimmingCharacters(in: .whitespaces) }
            for (index, line) in lines.enumerated() where line.contains("HubMaskedValue(") {
                callSites += 1
                let argument = lines.dropFirst(index + 1).first ?? ""
                #expect(masks.contains(argument), "\(file.lastPathComponent) : \(argument)")
            }
        }
        #expect(callSites == 2)
    }

    @Test("R-S2 : plus de triangle ni de rond plein pour un avertissement ou une erreur dans l'app")
    func reservedSymbolsInApp() throws {
        let app = RepositoryFiles.app.appending(path: "Hub")
        let enumerator = try #require(FileManager.default.enumerator(at: app, includingPropertiesForKeys: nil))
        for file in enumerator.compactMap({ $0 as? URL }).filter({ $0.pathExtension == "swift" }) {
            #expect(try !code(file).contains {
                $0.contains("exclamationmark.triangle.fill") || $0.contains("exclamationmark.circle.fill") || $0.contains("xmark.octagon.fill")
            }, "\(file.lastPathComponent)")
        }
    }
}
