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

private func block(_ width: CGFloat, _ height: CGFloat) -> some View {
    Color.clear.frame(width: width, height: height)
}

@Suite("Reglages et Projets : champs, valeurs, progression, etapes")
@MainActor
struct FormComponentTests {
    @Test("Champ : libelle, champ et message espaces de 5 ; sans libelle ni message, le champ seul (C7)")
    func fieldSpacing() {
        #expect(HubMetrics.formFieldSpacing == 5)
        let alone = HubFormField { block(200, 24) } message: { EmptyView() }
        #expect(fittingSize(alone.frame(width: 200)).height == 24)
        let helped = HubFormField { block(200, 24) } message: { block(200, 10) }
        let expected: CGFloat = 24 + HubMetrics.formFieldSpacing + 10
        #expect(fittingSize(helped.frame(width: 200)).height == expected)
        let labelled = HubFormField(Text(verbatim: "Nom")) { block(200, 24) } message: { block(200, 10) }
        #expect(fittingSize(labelled.frame(width: 200)).height > expected + HubMetrics.formFieldSpacing)
    }

    @Test("Champ en erreur : trait de 1,5 pt (2,5 sous « Augmenter le contraste »), absent sinon, sans changer la mise en page")
    func fieldStroke() {
        #expect(HubFieldStroke(isInvalid: false, increasedContrast: false) == nil)
        #expect(HubFieldStroke(isInvalid: false, increasedContrast: true) == nil)
        #expect(HubFieldStroke(isInvalid: true, increasedContrast: false)?.width == 1.5)
        #expect(HubFieldStroke(isInvalid: true, increasedContrast: true)?.width == 2.5)
        for invalid in [false, true] {
            #expect(fittingSize(block(120, 24).hubFieldInvalid(invalid)) == CGSize(width: 120, height: 24))
        }
    }

    @Test("Valeur en lecture seule : marges de 10 x 4, valeur masquee affichee telle qu'elle est fournie (C8)")
    func valueSurface() {
        #expect(fittingSize(block(100, 16).hubValueSurface()) == CGSize(width: 120, height: 24))
        // Chasse fixe : la largeur ne depend que du nombre de caracteres, pas de ce qu'ils sont.
        func width(_ text: String) -> CGFloat {
            fittingSize(HubMaskedValue(masked: text, spoken: Text(verbatim: "x")).fixedSize()).width
        }
        #expect(width("••••••••iiii") == width("••••••••WWWW"))
        #expect(width("••••••••iiii") < width("••••••••••••iiii"))
    }

    @Test("Progression : bornee a 0...100 ; duree inconnue : barre, ou texte seul sous « Reduire les animations » (C26)")
    func progressMode() {
        for reduce in [false, true] {
            #expect(HubProgressMode(percent: 42, reduceMotion: reduce) == .determinate(42))
        }
        #expect(HubProgressMode(percent: 130, reduceMotion: false) == .determinate(100))
        #expect(HubProgressMode(percent: -5, reduceMotion: false) == .determinate(0))
        #expect(HubProgressMode(percent: nil, reduceMotion: false) == .indeterminate)
        #expect(HubProgressMode(percent: nil, reduceMotion: true) == .textOnly)
    }

    @Test("Etapes : la forme du repere distingue fait, en cours et a venir ; seule l'etape en cours est en semibold (C26)")
    func stepStates() {
        #expect(HubStepState.allCases.map(\.symbol) == ["checkmark.circle.fill", nil, "circle"])
        #expect(HubStepState.done.markerColor == HubColor.ok && HubStepState.upcoming.markerColor == HubColor.ink3)
        #expect(HubStepState.allCases.map(\.titleColor) == [HubColor.ink, HubColor.ink, HubColor.ink3])
        #expect(HubStepState.allCases.map(\.titleWeight) == [.regular, .semibold, .regular])
        for name in HubStepState.allCases.compactMap(\.symbol) {
            #expect(NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil, "\(name)")
        }
        // Les reperes occupent la meme colonne quel que soit le symbole : les libelles restent alignes.
        func width(_ state: HubStepState) -> CGFloat {
            fittingSize(HubStepRow(Text(verbatim: "Préparation du dossier"), state: state) { EmptyView() }.fixedSize()).width
        }
        #expect(width(.done) == width(.upcoming) && width(.done) > HubMetrics.stepMarkerWidth + HubSpace.s2)
    }

    @Test("Ligne dans une carte : marges verticales seules ; un titre qui passe a la ligne n'est pas tronque (modeles)")
    func flushRow() {
        let flush = HubListRow<EmptyView, EmptyView>.Container.flush.padding
        #expect(flush == EdgeInsets(top: 10, leading: 0, bottom: 10, trailing: 0))
        func height(_ title: String, wraps: Bool) -> CGFloat {
            let row = HubListRow(title: title, in: .flush, wrapsTitle: wraps) { EmptyView() } content: { EmptyView() }
            return fittingSize(row.frame(width: 200)).height
        }
        let long = String(repeating: "modèle au nom long ", count: 6)
        #expect(height(long, wraps: false) == height("court", wraps: false))
        #expect(height(long, wraps: true) > height("court", wraps: true))
    }

    @Test("Informations : la precision ajoute une ligne, un chemin trop long s'empile au lieu d'etre tronque (C28)")
    func infoRow() {
        func height(_ value: String, note: String? = nil, mono: Bool = false) -> CGFloat {
            let row = HubInfoRow(Text(verbatim: "Dossier"), value: value, isMonospaced: mono, note: note)
            return fittingSize(row.frame(width: 260)).height
        }
        #expect(height("main", note: "Lue dans le dossier.") > height("main"))
        let path = "~/Developer/une-organisation/outil-de-migration-des-donnees-clients-version-longue"
        #expect(height(path, mono: true) > height("~/Developer/atelier", mono: true) * 1.5)
    }

    @Test("Ligne cliquable hors liste et squelette sans retrait : aucune marge ajoutee")
    func rowButtonAndSkeleton() {
        let button = Button { } label: { block(200, 40) }.buttonStyle(.hubRow)
        #expect(fittingSize(button.frame(width: 200)) == CGSize(width: 200, height: 40))
        #expect(HubMetrics.rowHoverInset == 2)
        let inset = fittingSize(HubSkeleton(rows: 1).fixedSize()).width
        let flush = fittingSize(HubSkeleton(rows: 1, isFlush: true).fixedSize()).width
        #expect(inset - flush == 2 * HubSpace.s4)
    }
}
