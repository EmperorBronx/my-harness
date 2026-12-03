import AppKit
import SwiftUI
import Testing
@testable import HubDesign

@Suite("Composants de la conversation : verre, envoi, curseur, bulle, selecteur")
@MainActor
struct ChatComponentTests {
    @Test("Verre : repli opaque et contour renforce sous « Reduire la transparence », contour renforce sous contraste (D2)")
    func glassAppearance() {
        for toast in [false, true] {
            let normal = HubGlassAppearance(toast: toast, reduceTransparency: false, increasedContrast: false)
            #expect(normal.usesGlass && normal.stroke == HubColor.glassStroke)

            let contrasted = HubGlassAppearance(toast: toast, reduceTransparency: false, increasedContrast: true)
            #expect(contrasted.usesGlass && contrasted.stroke == HubColor.fieldBorder)

            for increased in [false, true] {
                let opaque = HubGlassAppearance(toast: toast, reduceTransparency: true, increasedContrast: increased)
                #expect(!opaque.usesGlass && opaque.stroke == HubColor.fieldBorder)
                #expect(opaque.opaqueFill == (toast ? HubColor.glassOpaqueStrong : HubColor.glassOpaque))
            }
        }
    }

    @Test("Envoyer / Arreter : formes distinctes ; arret en `err` (E4) ; desactive en `active` et `ink3` (C11)")
    func sendButton() {
        #expect(HubSendButton.Mode.send.symbol == "arrow.up")
        #expect(HubSendButton.Mode.stop.symbol == "stop.fill")
        for name in HubSendButton.Mode.allCases.map(\.symbol) + ["checkmark"] {
            #expect(NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil, "\(name)")
        }

        let send = HubSendAppearance(mode: .send, isEnabled: true, isHovering: false)
        #expect(send.fill == HubColor.accent && send.glyph == HubColor.onAccent)
        #expect(HubSendAppearance(mode: .send, isEnabled: true, isHovering: true).fill == HubColor.accentHover)
        let stop = HubSendAppearance(mode: .stop, isEnabled: true, isHovering: false)
        #expect(stop.fill == HubColor.err && stop.glyph == HubColor.onError)
        for mode in HubSendButton.Mode.allCases {
            let disabled = HubSendAppearance(mode: mode, isEnabled: false, isHovering: true)
            #expect(disabled.fill == HubColor.active && disabled.glyph == HubColor.ink3)
        }
        #expect(HubMetrics.composerSendSize >= HubMetrics.minHitTarget)
    }

    @Test("Appui : 0,97, jamais sous « Reduire les animations » (R-M1, R-M2)")
    func pressScale() {
        #expect(HubMotion.pressScale(isPressed: true, reduceMotion: false) == 0.97)
        #expect(HubMotion.pressScale(isPressed: false, reduceMotion: false) == 1)
        #expect(HubMotion.pressScale(isPressed: true, reduceMotion: true) == 1)
    }

    @Test("Curseur : 2,5 x 15, periode 1,1 s par paliers vers 0,15 (C19)")
    func caretBlink() {
        #expect(HubMetrics.caretSize == CGSize(width: 2.5, height: 15))
        #expect(HubMotion.caretBlinkPeriod == 1.1 && HubMotion.caretDimOpacity == 0.15)
        #expect(HubStreamingCaret.opacity(at: 0) == 1)
        #expect(HubStreamingCaret.opacity(at: 0.4) == 1)
        #expect(HubStreamingCaret.opacity(at: 0.7) == 0.15)
        #expect(HubStreamingCaret.opacity(at: 1.2) == 1)
        // Echeances exactes de la chronologie, loin de l'origine : l'arrondi ne doit pas inverser un palier.
        let half = HubMotion.caretBlinkPeriod / 2
        for index in 1_500_000_000..<1_500_000_040 {
            let expected = index.isMultiple(of: 2) ? 1 : HubMotion.caretDimOpacity
            #expect(HubStreamingCaret.opacity(at: Double(index) * half) == expected, "echeance \(index)")
        }
    }

    @Test("Curseur : au bout de la derniere ligne, y compris de droite a gauche")
    func caretPosition() {
        let leftToRight = HubStreamingText.caretX(
            firstRun: CGRect(x: 0, y: 0, width: 80, height: 17), firstIsRightToLeft: false, lastRunMaxX: 130)
        #expect(leftToRight == 130 - HubMetrics.caretSize.width)
        // De droite a gauche, l'espace reservee deborde a gauche du texte.
        let rightToLeft = HubStreamingText.caretX(
            firstRun: CGRect(x: -6, y: 0, width: 6, height: 17), firstIsRightToLeft: true, lastRunMaxX: 70)
        #expect(rightToLeft == -6)
    }

    @Test("Bulle utilisateur : au plus 78 % de la colonne")
    func bubbleWidth() throws {
        #expect(HubMetrics.bubbleMaxWidthRatio == 0.78)
        let width = try #require(HubBubbleLayout.childWidth(column: 600, ratio: HubMetrics.bubbleMaxWidthRatio))
        #expect(abs(width - 468) < 0.001)
        #expect(HubBubbleLayout.childWidth(column: nil, ratio: 0.78) == nil)
        #expect(HubBubbleLayout.childWidth(column: .infinity, ratio: 0.78) == nil)
    }

    @Test("Selecteur : fond d'une ligne (presse, selectionnee, survolee, au repos)")
    func pickerRowStates() {
        #expect(HubPickerRowState(isPressed: true, isSelected: true, isHovering: true) == .pressed)
        #expect(HubPickerRowState(isPressed: false, isSelected: true, isHovering: true) == .selected)
        #expect(HubPickerRowState(isPressed: false, isSelected: false, isHovering: true) == .hovering)
        #expect(HubPickerRowState(isPressed: false, isSelected: false, isHovering: false) == .idle)
        #expect(HubPickerRowState.pressed.background == HubColor.selectionStrong)
        #expect(HubPickerRowState.selected.background == HubColor.selection)
        #expect(HubPickerRowState.hovering.background == HubColor.hover)
        #expect(HubPickerRowState.idle.background == .clear)
        #expect(HubMetrics.pickerRowRadius == 7 && HubMetrics.popoverWidth == 276)
    }

    @Test("Desactive : ni survol ni appui sur une ligne ; ligne et bouton Copier attenues a 0,48 (§3.2)")
    func disabledStyles() throws {
        #expect(HubPickerRowState(isPressed: true, isSelected: false, isHovering: true, isEnabled: false) == .idle)
        #expect(HubPickerRowState(isPressed: true, isSelected: true, isHovering: true, isEnabled: false) == .selected)

        /// Opacite du fond, a gauche du libelle.
        func fillAlpha(_ view: some View) throws -> CGFloat {
            let renderer = ImageRenderer(content: view.environment(\.colorScheme, .light))
            renderer.scale = 1
            let rep = NSBitmapImageRep(cgImage: try #require(renderer.cgImage))
            return try #require(rep.colorAt(x: 4, y: rep.pixelsHigh / 2)).alphaComponent
        }
        let copy = Button { } label: { Label { Text(verbatim: "Copier") } icon: { Image(systemName: "doc.on.doc") } }
            .buttonStyle(HubCodeCopyButtonStyle(isCopied: false))
        let row = Button { } label: { Text(verbatim: "Un choix") }.buttonStyle(HubPickerRowStyle(isSelected: true))
        // Le bouton Copier garde sa largeur propre ; la ligne s'etire sur celle qu'on lui donne.
        for (name, button) in [("copier", AnyView(copy.fixedSize())), ("ligne", AnyView(row.frame(width: 200)))] {
            let enabled = try fillAlpha(button)
            let disabled = try fillAlpha(button.disabled(true))
            #expect(enabled > 0.05, "\(name) : fond introuvable")
            #expect(abs(disabled / enabled - HubMetrics.disabledOpacity) < 0.08, "\(name) : \(disabled) / \(enabled)")
        }
    }
}
