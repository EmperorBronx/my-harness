import SwiftUI

// Valeurs en lecture seule (SPEC C8).

extension View {
    /// Fond d'une valeur en lecture seule : `fieldMuted`, rayon 6, marges 10 x 4.
    public func hubValueSurface() -> some View {
        padding(.horizontal, HubMetrics.valuePaddingHorizontal)
            .padding(.vertical, HubMetrics.valuePaddingVertical)
            .background(HubColor.fieldMuted, in: RoundedRectangle(cornerRadius: HubRadius.small, style: .continuous))
    }
}

/// Secret DEJA MASQUE par l'appelant (SPEC C8) : mono 12 sans ligatures, jamais selectionnable, lu par le libelle fourni (les
/// derniers caracteres epeles).
///
/// SECRET : ce composant ne doit jamais recevoir une cle ni un jeton complet, meme pour le masquer lui-meme. Il n'y a donc ni
/// bouton « afficher », ni copie, ni selection.
public struct HubMaskedValue: View {
    private let masked: String
    private let spoken: Text

    /// - Parameters:
    ///   - masked: valeur deja masquee (points suivis des derniers caracteres).
    ///   - spoken: libelle lu par VoiceOver, a la place des points.
    public init(masked: String, spoken: Text) {
        self.masked = masked
        self.spoken = spoken
    }

    public var body: some View {
        Text(verbatim: masked)
            .hubFont(HubFont.code)
            .foregroundStyle(HubColor.ink)
            .textSelection(.disabled)
            .hubValueSurface()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
    }
}
