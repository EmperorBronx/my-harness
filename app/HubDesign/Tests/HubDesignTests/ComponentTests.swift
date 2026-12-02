import SwiftUI
import Testing
@testable import HubDesign

/// Attendu pour un statut : une ligne du tableau 3.3 de la SPEC (PA-20).
private struct Row: CustomTestStringConvertible, Sendable {
    let testDescription: String
    let status: HubStatus
    let symbol: String?
    let container: HubStatus.Container
    let foreground: Color
    let badge: Color
    let banner: Color
}

private let table: [Row] = [
    Row(testDescription: "success", status: .success, symbol: "checkmark.circle.fill", container: .soft,
        foreground: HubColor.ok, badge: HubColor.okBackground, banner: HubColor.okBackground),
    Row(testDescription: "warning", status: .warning, symbol: "exclamationmark.triangle", container: .leadingBar,
        foreground: HubColor.warn, badge: HubColor.warnBackground, banner: HubColor.warnBackground),
    Row(testDescription: "error", status: .error, symbol: "xmark.octagon", container: .frame,
        foreground: HubColor.err, badge: HubColor.errBackground, banner: HubColor.errBackground),
    Row(testDescription: "info", status: .info, symbol: "info.circle", container: .outline,
        foreground: HubColor.info, badge: HubColor.infoBackground, banner: HubColor.infoBackground),
    Row(testDescription: "running", status: .running, symbol: nil, container: .badgeOnly,
        foreground: HubColor.accentText, badge: HubColor.selection, banner: HubColor.selection),
    Row(testDescription: "stopped", status: .stopped, symbol: "stop.fill", container: .badgeOnly,
        foreground: HubColor.ink2, badge: HubColor.hover, banner: HubColor.fieldMuted),
    Row(testDescription: "interrupted", status: .interrupted, symbol: "pause.circle", container: .leadingBar,
        foreground: HubColor.warn, badge: HubColor.warnBackground, banner: HubColor.warnBackground),
    Row(testDescription: "neutral", status: .neutral(symbol: "circle.dashed"), symbol: "circle.dashed", container: .soft,
        foreground: HubColor.ink2, badge: HubColor.hover, banner: HubColor.fieldMuted),
]

@Suite("Composants : statuts, etiquettes, fournisseurs, disposition")
struct ComponentTests {
    @Test("HubStatus : symbole, conteneur et couleurs du tableau 3.3", arguments: table.indices)
    func statusMapping(index: Int) {
        let row = table[index]
        #expect(row.status.symbol == row.symbol, "\(row.testDescription)")
        #expect(row.status.container == row.container, "\(row.testDescription)")
        #expect(row.status.foreground == row.foreground, "\(row.testDescription)")
        #expect(row.status.badgeBackground == row.badge, "\(row.testDescription)")
        #expect(row.status.bannerBackground == row.banner, "\(row.testDescription)")
    }

    @Test("Triangle reserve aux avertissements, octogone aux erreurs (PA-20, R-S2)")
    func reservedSymbols() {
        let statuses = table.map(\.status)
        #expect(statuses.filter { $0.symbol?.hasPrefix("exclamationmark.triangle") == true } == [.warning])
        #expect(statuses.filter { $0.symbol?.hasPrefix("xmark.octagon") == true } == [.error])
        #expect(HubTag.Tone.allCases.filter { $0.defaultSymbol?.hasPrefix("exclamationmark.triangle") == true } == [.warning])
        #expect(HubTag.Tone.allCases.allSatisfy { $0.defaultSymbol?.hasPrefix("xmark.octagon") != true })
    }

    @Test("Les symboles employes par les statuts et les etiquettes existent dans SF Symbols")
    func symbolsExist() {
        let names = table.compactMap(\.status.symbol) + HubTag.Tone.allCases.compactMap(\.defaultSymbol)
        for name in names {
            #expect(NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil, "\(name)")
        }
    }

    @Test("Etiquettes : paires texte et fond de la charte")
    func tagColors() {
        #expect(HubTag.Tone.manual.foreground == HubColor.amberInk && HubTag.Tone.manual.background == HubColor.amberSoft)
        #expect(HubTag.Tone.project.foreground == HubColor.accentText && HubTag.Tone.project.background == HubColor.selection)
        #expect(HubTag.Tone.warning.foreground == HubColor.warn && HubTag.Tone.warning.background == HubColor.warnBackground)
        #expect(HubTag.Tone.neutral.foreground == HubColor.ink2 && HubTag.Tone.neutral.background == HubColor.hover)
        #expect(HubTag.Tone.upcoming.foreground == HubColor.ink3 && HubTag.Tone.upcoming.background == HubColor.hover)
        #expect(HubTag.Tone.upcoming.font == HubFont.miniTag)
        // Chiffres tabulaires pour le seul compteur : `tnum` elargirait le trait d'union des noms.
        #expect(HubTag.Tone.allCases.filter { $0.font.isTabular } == [.count])
        #expect(HubFont.caption.isTabular && !HubFont.caption.proportional().isTabular)
    }

    @Test("Fournisseurs : une couleur par fournisseur connu, encre 3 pour les autres")
    func providerColors() {
        #expect(HubProviderKind.allCases.map(\.color) == [
            HubColor.providerAnthropic, HubColor.providerGemini, HubColor.providerOpenAI, HubColor.ink3,
        ])
    }

    @Test("Disposition en ligne : retour a la ligne, et rien pour une liste vide")
    func flowArrangement() {
        let item = CGSize(width: 40, height: 10)
        let fitting = HubFlowLayout.arrange([item, item], width: 90, spacing: 5)
        #expect(fitting.origins == [CGPoint(x: 0, y: 0), CGPoint(x: 45, y: 0)])
        #expect(fitting.size == CGSize(width: 85, height: 10))

        let wrapped = HubFlowLayout.arrange([item, item, item], width: 90, spacing: 5)
        #expect(wrapped.origins.last == CGPoint(x: 0, y: 15))
        #expect(wrapped.size == CGSize(width: 85, height: 25))

        let empty = HubFlowLayout.arrange([], width: 90, spacing: 5)
        #expect(empty.origins.isEmpty && empty.size == .zero)
    }

    @Test("Aucun texte affiche ou lu n'est ecrit dans le package, et le catalogue est reserve a DEBUG")
    func noVisibleStringOutsideCatalog() throws {
        let sources = RepositoryFiles.package.appending(path: "Sources")
        let enumerator = try #require(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
        let files = enumerator.compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
        let catalog = files.filter { $0.lastPathComponent.hasPrefix("HubComponentCatalog") }
        #expect(!catalog.isEmpty)
        for file in catalog {
            let text = try RepositoryFiles.text(file)
            #expect(text.hasPrefix("#if DEBUG\n"), "\(file.lastPathComponent)")
            #expect(text.hasSuffix("#endif\n"), "\(file.lastPathComponent)")
        }
        // Litteraux interdits hors catalogue : textes SwiftUI et libelles d'accessibilite ou d'aide.
        let forbidden = #/(Text|Label|Button|Toggle|accessibilityLabel|accessibilityHint|accessibilityValue|help)\(\s*"[^"]/#
        for file in files where !catalog.contains(file) {
            // Les apercus (`#Preview("nom")`) sont des noms pour Xcode, pas du texte affiche.
            let lines = try RepositoryFiles.text(file).split(separator: "\n")
                .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") && !$0.contains("#Preview(") }
            for line in lines where line.contains(forbidden) {
                // Exception : le nom de marque.
                #expect(line.contains("Luina Harness"), "\(file.lastPathComponent) : \(line)")
            }
        }
    }
}
