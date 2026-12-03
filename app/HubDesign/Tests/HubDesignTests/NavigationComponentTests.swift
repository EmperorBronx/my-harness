import AppKit
import SwiftUI
import Testing
@testable import HubDesign

/// Taille naturelle d'une vue, sans fenetre.
@MainActor
private func fittingSize(_ view: some View) -> CGSize {
    let host = NSHostingView(rootView: view)
    host.layoutSubtreeIfNeeded()
    return host.fittingSize
}

/// Rendu hors ecran en apparence claire, 1 point = 1 pixel.
@MainActor
private func bitmap(_ view: some View) throws -> NSBitmapImageRep {
    let renderer = ImageRenderer(content: view.environment(\.colorScheme, .light))
    renderer.scale = 1
    let image = try #require(renderer.cgImage)
    return NSBitmapImageRep(cgImage: image)
}

@Suite("Coque et listes : boutons icone, selection, lignes, rail, bandeau flottant")
@MainActor
struct NavigationComponentTests {
    @Test("Bouton icone : teintes par role, survol, desactive a 0,48 sans survol, glyphe 15 (13 a la cible minimale) (C2)")
    func iconAppearance() {
        let rest = HubIconAppearance(role: .secondary, size: 32, isEnabled: true, isHovering: false)
        #expect(rest.glyph == HubColor.ink2 && rest.fill == .clear && rest.opacity == 1 && rest.glyphSize == 15)
        let hovered = HubIconAppearance(role: .secondary, size: 32, isEnabled: true, isHovering: true)
        #expect(hovered.glyph == HubColor.ink && hovered.fill == HubColor.hover)
        for hovering in [false, true] {
            let primary = HubIconAppearance(role: .primary, size: 32, isEnabled: true, isHovering: hovering)
            #expect(primary.glyph == HubColor.accentText)
        }
        #expect(HubIconAppearance(role: .muted, size: 28, isEnabled: true, isHovering: false).glyph == HubColor.ink3)
        for role in HubIconRole.allCases {
            let disabled = HubIconAppearance(role: role, size: 28, isEnabled: false, isHovering: true)
            #expect(disabled.fill == .clear && disabled.opacity == HubMetrics.disabledOpacity && disabled.glyphSize == 13)
        }
    }

    @Test("Bouton icone : 32 x 32, jamais sous la cible minimale de 28 (R-L2)")
    func iconSize() {
        #expect(fittingSize(HubIconButton(systemImage: "plus", label: Text(verbatim: "Ajouter")) {}) == CGSize(width: 32, height: 32))
        let small = HubIconButton(systemImage: "xmark", label: Text(verbatim: "Fermer"), size: 20) {}
        #expect(fittingSize(small) == CGSize(width: 28, height: 28))
        let toggle = Toggle(isOn: .constant(true)) { HubIconLabel(Text(verbatim: "Liste"), systemImage: "sidebar.left") }
            .toggleStyle(.button)
            .buttonStyle(.hubIcon())
        #expect(fittingSize(toggle) == CGSize(width: 32, height: 32))
        let menu = Menu {
            Button { } label: { Text(verbatim: "Un") }
        } label: {
            HubIconLabel(Text(verbatim: "Ajouter"), systemImage: "plus")
        }
        .menuStyle(.button)
        .buttonStyle(.hubIcon(.primary))
        .menuIndicator(.hidden)
        .fixedSize()
        #expect(fittingSize(menu) == CGSize(width: 32, height: 32))
    }

    @Test("En-tete d'au moins 52 pt, recherche d'au moins 32 pt, pied d'au moins 28 pt : hauteurs minimales, pas fixes (E7, E8, R-T2)")
    func minimumHeights() {
        let header = HubPaneHeader(Text(verbatim: "Projets")) { HubIconButton(systemImage: "plus", label: Text(verbatim: "A")) {} }
        #expect(fittingSize(header.frame(width: 260)).height == 52)
        #expect(HubMetrics.paneHeaderHeight == 52)
        func search(_ text: String) -> some View {
            HubSearchField(isFocused: true, showsClear: !text.isEmpty, clearLabel: Text(verbatim: "Effacer"), onClear: {}) {
                TextField(text: .constant(text)) { Text(verbatim: "Rechercher") }
            }
            .frame(width: 236)
        }
        // « Effacer » (28) tient dans les 32 pt : la hauteur ne saute pas a la saisie.
        #expect(fittingSize(search("")).height == 32 && fittingSize(search("abc")).height == 32)
        #expect(HubMetrics.searchFieldPadding == 10 && HubMetrics.searchFieldSpacing == 7 && HubMetrics.focusRingFieldOffset == 1)
        #expect(fittingSize(HubListFooter { Text(verbatim: "4 projets") }.frame(width: 260)).height == 28)
        let long = HubListFooter { Text(verbatim: String(repeating: "un compteur très long ", count: 8)) }
        #expect(fittingSize(long.frame(width: 260)).height > 28)
    }

    @Test("Ligne : marges de 10 x 12 mesurees depuis la selection, retraits natifs de la liste deduits (C14)")
    func rowPadding() {
        let list = HubListRow<EmptyView, EmptyView>.Container.list.padding
        #expect(list.top + HubMetrics.listNativeInsetVertical == 10)
        #expect(list.leading + HubMetrics.listNativeInsetHorizontal == HubMetrics.listSelectionInset + 12)
        #expect(list.top == list.bottom && list.leading == list.trailing && list.top >= 0 && list.leading >= 0)
        let alone = HubListRow<EmptyView, EmptyView>.Container.standalone.padding
        #expect(alone == EdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 12))
        #expect(HubMetrics.rowSpacing == 3 && HubMetrics.rowColumnSpacing == 8)
    }

    @Test("Ligne : un titre tres long reste sur une ligne, l'etat de droite garde sa largeur")
    func longRowTitle() {
        func row(_ title: String) -> some View {
            HubListRow(title: title, in: .standalone) { Text(verbatim: "Dossier introuvable") } content: { EmptyView() }
                .frame(width: 260)
        }
        #expect(fittingSize(row(String(repeating: "nom-interminable-", count: 12))).height == fittingSize(row("court")).height)
    }

    @Test("Barre latérale : lignes de 34 pt et libelles alignes sur le pied (C12)")
    func sidebarGeometry() {
        #expect(HubMetrics.sidebarRowContentMinHeight + 2 * HubMetrics.sidebarNativeInsetVertical == HubMetrics.sidebarRowMinHeight)
        #expect(HubMetrics.sidebarSelectionInset + HubMetrics.sidebarRowPadding == HubMetrics.sidebarNativeInsetHorizontal)
        let row = HubSidebarRow(Text(verbatim: "Chat"), systemImage: "bubble.left", icon: .section)
        #expect(fittingSize(row.frame(width: 188)).height == 26)
        let footer = Button { } label: { row }.buttonStyle(.hubSidebar)
        #expect(fittingSize(footer.frame(width: 208)).height == 34)
        #expect(HubSidebarRow<EmptyView>.Icon.allCases.map(\.color) == [HubColor.accentText, HubColor.ink3, HubColor.ink2])
    }

    @Test("Barre latérale : l'icone suit la taille reglee dans macOS, la ligne garde sa hauteur minimale")
    func sidebarIconFollowsRowSize() throws {
        let sizes: [SidebarRowSize] = [.small, .medium, .large]
        #expect(sizes.map { HubSidebarIconMetrics($0).glyph } == [12, 14, 16])
        #expect(sizes.map { HubSidebarIconMetrics($0).column } == [16, 18, 20])
        #expect(HubSidebarIconMetrics(.medium).column == HubMetrics.sidebarIconWidth)

        // Hauteur dessinee de l'icone (colonne de gauche), mesuree au rendu.
        var inks: [Int] = []
        for size in sizes {
            let row = HubSidebarRow(Text(verbatim: "Chat"), systemImage: "envelope", icon: .section)
                .environment(\.sidebarRowSize, size)
            #expect(fittingSize(row.frame(width: 188)).height >= HubMetrics.sidebarRowContentMinHeight)
            let rep = try bitmap(row.frame(width: 188))
            let drawn = (0..<rep.pixelsHigh).filter { y in
                (0..<22).contains { x in (rep.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.2 }
            }
            inks.append(drawn.count)
        }
        #expect(inks[0] > 0 && inks[0] < inks[1] && inks[1] < inks[2], "\(inks)")
    }

    /// Largeur dessinee a droite de la colonne de l'icone (le libelle), en points.
    private func titleInk(_ view: some View) throws -> Int {
        let rep = try bitmap(view)
        let drawn = (26..<rep.pixelsWide).filter { x in
            (0..<rep.pixelsHigh).contains { y in (rep.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.2 }
        }
        guard let first = drawn.first, let last = drawn.last else { return 0 }
        return last - first + 1
    }

    @Test("Barre latérale : le LIBELLE suit aussi la taille reglee dans macOS (11, 13 en « moyen », 15) ; hauteur minimale 34")
    func sidebarTitleFollowsRowSize() throws {
        let name = "Modèles locaux"
        func row(_ size: SidebarRowSize) -> some View {
            HubSidebarRow(Text(verbatim: name), systemImage: "envelope", icon: .section)
                .environment(\.sidebarRowSize, size)
                .frame(width: 188)
        }
        let widths = try [SidebarRowSize.small, .medium, .large].map { try titleInk(row($0)) }
        #expect(widths[0] > 0 && widths[0] < widths[1] && widths[1] < widths[2], "\(widths)")
        // « Moyen » : la taille du corps de la charte, 13 pt.
        let reference = try titleInk(HStack(spacing: 0) {
            Color.clear.frame(width: 26, height: 1)
            Text(verbatim: name).hubFont(HubFont.body).foregroundStyle(HubColor.ink).fixedSize()
        })
        #expect(abs(widths[1] - reference) <= 1, "moyen \(widths[1]) contre \(reference)")
        #expect([SidebarRowSize.small, .medium, .large].map { HubSidebarIconMetrics($0).text } == [11, 13, 15])
        for size in [SidebarRowSize.small, .medium, .large] {
            #expect(fittingSize(row(size)).height >= HubMetrics.sidebarRowContentMinHeight)
            let footer = Button { } label: { row(size) }.buttonStyle(.hubSidebar)
            #expect(fittingSize(footer.frame(width: 208)).height >= HubMetrics.sidebarRowMinHeight)
        }
    }

    @Test("Ligne selectionnee sans focus : `ink3` (heure, modele) monte en `ink2` ; le reste et l'emphase sont inchanges")
    func selectedRowWithoutFocus() {
        #expect(hubRowColor(HubColor.ink3, prominence: .standard, isSelected: true) == HubColor.ink2)
        #expect(hubRowColor(HubColor.ink3, prominence: .standard, isSelected: false) == HubColor.ink3)
        #expect(hubRowColor(HubColor.ink3, prominence: .increased, isSelected: true) == HubColor.onAccent)
        for color in [HubColor.ink, HubColor.ink2, HubColor.err, HubColor.warn, HubColor.accentText] {
            #expect(hubRowColor(color, prominence: .standard, isSelected: true) == color)
        }
    }

    @Test("Selection : teinte douce et barre ambre de 3 pt (retraits 7 et 9), aucun contour (E14)")
    func selectionBackground() throws {
        #expect(HubSelectionBackground.Placement.sidebar.barInset == 7 && HubSelectionBackground.Placement.row.barInset == 9)
        let rep = try bitmap(HubSelectionBackground(.row, isSelected: true).frame(width: 100, height: 40))
        func color(_ x: Int, _ y: Int) throws -> NSColor {
            try #require(rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB))
        }
        let inset = Int(HubMetrics.listSelectionInset)
        let bar = try color(inset + 1, 20)
        let center = try color(50, 20)
        // Barre opaque et orangee au milieu, absente dans ses retraits ; teinte translucide ailleurs.
        #expect(bar.alphaComponent > 0.9 && bar.redComponent > bar.blueComponent + 0.3)
        #expect(try color(inset + 1, 4).alphaComponent < 0.3)
        #expect(center.alphaComponent < 0.3 && center.alphaComponent > 0.05)
        // Meme couleur au bord droit qu'au centre : pas de contour.
        let edge = try color(99 - inset, 20)
        #expect(abs(edge.alphaComponent - center.alphaComponent) < 0.02)
        // Hors selection : rien.
        #expect(try color(0, 20).alphaComponent == 0)
        let none = try bitmap(HubSelectionBackground(.row, isSelected: false).frame(width: 100, height: 40))
        #expect(none.colorAt(x: 50, y: 20)?.alphaComponent == 0)
    }

    @Test("Sous la selection systeme, la couleur d'une ligne est `onAccent` PLEIN (E20)")
    func rowForeground() {
        #expect(hubRowColor(HubColor.ink3, prominence: .increased) == HubColor.onAccent)
        #expect(hubRowColor(HubColor.ink3, prominence: .standard) == HubColor.ink3)
    }

    @Test("Rail : repos `elevated` + `separator`, selection 1,5 pt `accent` et `accentText` gras, contraste `ink` 2 pt (E15)")
    func railAppearance() {
        let rest = HubRailAppearance(isSelected: false, indicator: nil, increasedContrast: false)
        #expect(rest.fill == HubColor.elevated && rest.stroke == HubColor.separator && rest.strokeWidth == 1)
        #expect(rest.text == HubColor.ink2 && rest.weight == .semibold)
        let selected = HubRailAppearance(isSelected: true, indicator: .warning, increasedContrast: false)
        #expect(selected.fill == HubColor.selection && selected.stroke == HubColor.accent && selected.strokeWidth == 1.5)
        #expect(selected.text == HubColor.accentText && selected.weight == .bold)
        let contrasted = HubRailAppearance(isSelected: true, indicator: nil, increasedContrast: true)
        #expect(contrasted.stroke == HubColor.ink && contrasted.strokeWidth == 2)
        #expect(HubRailAppearance(isSelected: false, indicator: nil, increasedContrast: true).stroke == HubColor.separatorStrong)
        // Dossier introuvable : contour `warn` en renfort du triangle ; les autres etats gardent le contour de repos.
        #expect(HubRailAppearance(isSelected: false, indicator: .warning, increasedContrast: false).stroke == HubColor.warn)
        for indicator in [HubRailIndicator.running, .error] {
            #expect(HubRailAppearance(isSelected: false, indicator: indicator, increasedContrast: false).stroke == HubColor.separator)
        }
    }

    @Test("Rail : cible 44 x 40, cercle 32, octogone pour l'echec et triangle pour l'avertissement (PA-20)")
    func railIndicators() {
        #expect(HubMetrics.railTargetSize == CGSize(width: 44, height: 40) && HubMetrics.railPillSize == 32)
        #expect(fittingSize(HubRailPill(initial: Text(verbatim: "A"), isSelected: false, indicator: .error) {}) == HubMetrics.railTargetSize)
        #expect(HubRailIndicator.running.symbol == nil)
        #expect(HubRailIndicator.error.symbol == "xmark.octagon.fill")
        #expect(HubRailIndicator.warning.symbol == "exclamationmark.triangle.fill")
        for name in HubRailIndicator.allCases.compactMap(\.symbol) + ["magnifyingglass", "xmark.circle.fill", "checkmark.circle.fill"] {
            #expect(NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil, "\(name)")
        }
    }

    @Test("Bandeau flottant : rayon 14, marges 10 x 14, hauteur 48, le texte long passe a la ligne (E13, C31)")
    func toast() {
        #expect(HubRadius.large == 14)
        #expect(HubMetrics.toastPaddingVertical == 10 && HubMetrics.toastPaddingHorizontal == 14 && HubMetrics.toastSpacing == 10)
        func toast(_ title: String) -> some View {
            HubToast(title: Text(verbatim: title), closeLabel: Text(verbatim: "Fermer"), onClose: {}) {
                Button { } label: { Text(verbatim: "Ouvrir") }
            }
            .frame(width: 420)
        }
        #expect(fittingSize(toast("« demo » est prêt.")).height == 48)
        #expect(fittingSize(toast("« " + String(repeating: "nom très long ", count: 10) + "» est prêt.")).height > 48)
    }

    @Test("Roles ajoutes : initiale de rail 14 semibold, chemin de ligne en mono 11,5")
    func listFonts() {
        #expect(HubFont.railInitial.family == .ui && HubFont.railInitial.size == 14 && HubFont.railInitial.weight == .semibold)
        #expect(HubFont.rowPath.family == .mono && HubFont.rowPath.size == 11.5 && HubFont.rowPath.weight == .regular)
    }

    @Test("Texte mixte : seuls les chiffres prennent la chasse tabulaire, le texte ne change pas")
    func tabularDigits() {
        let text = "mon-compte/atelier-web · 12 conversations"
        let output = HubFont.tabularDigits(text, in: HubFont.caption)
        #expect(String(output.characters) == text)
        let styled = output.runs.filter { $0.font != nil }.map { String(output[$0.range].characters) }.joined()
        #expect(styled == "12")
        #expect(HubFont.tabularDigits("Clonage en cours", in: HubFont.caption).runs.allSatisfy { $0.font == nil })
        #expect(String(HubFont.tabularDigits("", in: HubFont.caption).characters).isEmpty)
    }
}
