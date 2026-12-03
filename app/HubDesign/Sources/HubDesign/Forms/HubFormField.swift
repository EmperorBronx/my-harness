import SwiftUI

// Champ de formulaire (SPEC C7) : libelle 12 semibold `ink2`, champ NATIF, puis aide 11,5 `ink3` ou erreur 11,5 medium `err`
// avec `xmark.octagon` ; espacement 5. Couche de contenu.
//
// Le package ne porte ni texte ni accessibilite : l'appelant pose sur le champ son libelle, son indice (« invalide. ... »),
// son focus, son identifiant, et annonce lui-meme l'apparition de l'erreur.

/// Champ natif entoure de son libelle (facultatif : certains champs n'ont que leur texte d'invite) et de ses messages.
public struct HubFormField<Field: View, Message: View>: View {
    private let label: Text?
    private let field: Field
    private let message: Message

    public init(_ label: Text? = nil, @ViewBuilder field: () -> Field, @ViewBuilder message: () -> Message) {
        self.label = label
        self.field = field()
        self.message = message()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: HubMetrics.formFieldSpacing) {
            if let label {
                label
                    .hubFont(HubFont.callout.weight(.semibold))
                    .foregroundStyle(HubColor.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            field
            message
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Aide sous un champ.
public struct HubFieldHelp: View {
    private let text: Text

    public init(_ text: Text) {
        self.text = text
    }

    public var body: some View {
        text
            .hubFont(HubFont.help)
            .foregroundStyle(HubColor.ink3)
            // Couleur d'un lien detecte dans le texte (adresse d'exemple) : `accentText`, jamais le bleu systeme (E12, R-C3).
            .tint(HubColor.accentText)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Erreur sous un champ : icone et texte, jamais la couleur seule. Lue d'un bloc.
public struct HubFieldError: View {
    private let message: Text

    public init(_ message: Text) {
        self.message = message
    }

    public var body: some View {
        Label {
            message.fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: HubStatus.error.symbol ?? "xmark.octagon")
        }
        .hubFont(HubFont.help.weight(.medium))
        .foregroundStyle(HubColor.err)
        .accessibilityElement(children: .combine)
    }
}

/// Contour d'un champ en erreur, separe de la vue pour etre verifie.
struct HubFieldStroke: Equatable {
    let width: CGFloat

    init?(isInvalid: Bool, increasedContrast: Bool) {
        guard isInvalid else { return nil }
        width = increasedContrast ? HubMetrics.errorContrastStrokeWidth : HubMetrics.errorStrokeWidth
    }
}

private struct HubFieldInvalid: ViewModifier {
    @Environment(\.colorSchemeContrast) private var contrast
    let isInvalid: Bool

    func body(content: Content) -> some View {
        // Superposition toujours presente : ajouter ou retirer le contour ne recree pas le champ (focus et saisie conserves).
        content.overlay {
            if let stroke = HubFieldStroke(isInvalid: isInvalid, increasedContrast: contrast == .increased) {
                RoundedRectangle(cornerRadius: HubRadius.small, style: .continuous)
                    .strokeBorder(HubColor.err, lineWidth: stroke.width)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }
}

extension View {
    /// Contour `err` de 1,5 pt sur un champ natif (ou une valeur) en erreur : le natif ne l'offre pas.
    public func hubFieldInvalid(_ isInvalid: Bool) -> some View {
        modifier(HubFieldInvalid(isInvalid: isInvalid))
    }
}

#if DEBUG
#Preview("Champs, clair") {
    HubComponentCatalogForms().preferredColorScheme(.light)
}

#Preview("Champs, sombre") {
    HubComponentCatalogForms().preferredColorScheme(.dark)
}
#endif
