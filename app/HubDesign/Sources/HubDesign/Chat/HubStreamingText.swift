import SwiftUI

/// Texte en cours de reception suivi du curseur ambre (SPEC C19). Texte brut (aucune interpretation), selectionnable.
///
/// Le curseur est une vue superposee, placee d'apres la mise en page du texte : son clignotement ne la recalcule jamais. Une espace
/// insecable lui reserve sa place a la suite du dernier mot (elle passe a la ligne avec lui).
public struct HubStreamingText: View {
    private let text: String

    public init(_ text: String) {
        self.text = text
    }

    private var content: AttributedString {
        var content = AttributedString(text)
        var room = AttributedString("\u{00A0}")
        // L'espace insecable seule est un peu plus etroite que l'ecart et le curseur reunis.
        room.kern = 2
        content += room
        return content
    }

    public var body: some View {
        Text(content)
            .hubFont(HubFont.prose)
            .foregroundStyle(HubColor.ink)
            .textSelection(.enabled)
            .overlayPreferenceValue(Text.LayoutKey.self) { layouts in
                GeometryReader { proxy in
                    if let anchored = layouts.last, let line = anchored.layout.last, let first = line.first, let last = line.last {
                        let origin = proxy[anchored.origin]
                        let x = Self.caretX(
                            firstRun: first.typographicBounds.rect, firstIsRightToLeft: first.layoutDirection == .rightToLeft,
                            lastRunMaxX: last.typographicBounds.rect.maxX)
                        HubStreamingCaret()
                            .offset(
                                x: origin.x + x,
                                y: origin.y + line.typographicBounds.origin.y
                                    + HubMetrics.caretBaselineDrop - HubMetrics.caretSize.height)
                    }
                }
                .allowsHitTesting(false)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Abscisse du curseur sur la derniere ligne. Ecriture de gauche a droite : au bout de la derniere plage. De droite a gauche,
    /// l'espace reservee deborde a gauche (abscisse negative) : le curseur y prend place.
    static func caretX(firstRun: CGRect, firstIsRightToLeft: Bool, lastRunMaxX: CGFloat) -> CGFloat {
        if firstIsRightToLeft && firstRun.minX < 0 { return firstRun.minX }
        return lastRunMaxX - HubMetrics.caretSize.width
    }
}

/// Curseur : barre ambre de 2,5 x 15 pt, clignotement par paliers ; fixe sous « Reduire les animations ». Decoratif (masque a
/// VoiceOver : l'etat est porte par un libelle voisin).
public struct HubStreamingCaret: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init() {}

    public var body: some View {
        Group {
            if reduceMotion {
                bar
            } else {
                // Echeances calees sur une origine fixe : le rythme ne repart pas a chaque jeton recu.
                TimelineView(.periodic(from: Date(timeIntervalSinceReferenceDate: 0), by: HubMotion.caretBlinkPeriod / 2)) { context in
                    bar.opacity(Self.opacity(at: context.date.timeIntervalSinceReferenceDate))
                }
            }
        }
        .accessibilityHidden(true)
    }

    private var bar: some View {
        RoundedRectangle(cornerRadius: HubMetrics.caretRadius, style: .continuous)
            .fill(HubColor.amber)
            .frame(width: HubMetrics.caretSize.width, height: HubMetrics.caretSize.height)
    }

    /// Plein pendant la premiere moitie de la periode, attenue pendant la seconde.
    static func opacity(at elapsed: TimeInterval) -> Double {
        // La marge absorbe l'arrondi d'une echeance tombant exactement sur une limite.
        let half = Int((elapsed / (HubMotion.caretBlinkPeriod / 2) + 0.01).rounded(.down))
        return half.isMultiple(of: 2) ? 1 : HubMotion.caretDimOpacity
    }
}
