#if DEBUG
import SwiftUI

// Planche des Reglages et des Projets. Memes regles que `HubComponentCatalog.swift` : outil de developpement, absent des builds
// Release, echantillons `verbatim` jamais presentes a l'utilisateur. La valeur masquee d'exemple n'imite aucune cle.

/// Champs, valeurs en lecture seule, progression et etapes.
public struct HubComponentCatalogForms: View {
    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: HubSpace.s4) {
            HubSectionLabel(Text(verbatim: "Champs, valeurs et progression"))
            HubFormField(Text(verbatim: "Adresse du dépôt")) {
                TextField(text: .constant("https://exemple.invalide/depot")) { Text(verbatim: "Adresse") }
                    .textFieldStyle(.roundedBorder)
            } message: {
                HubFieldHelp(Text(verbatim: "Aide sous le champ, sur une ou plusieurs lignes."))
            }
            HubFormField(Text(verbatim: "Nom du projet")) {
                TextField(text: .constant("")) { Text(verbatim: "Nom") }
                    .textFieldStyle(.roundedBorder)
                    .hubFieldInvalid(true)
            } message: {
                HubFieldError(Text(verbatim: "Saisissez un nom de 1 à 60 caractères."))
            }
            HStack(spacing: HubSpace.s2) {
                Text(verbatim: "Valeur masquée").hubFont(HubFont.callout.weight(.semibold)).foregroundStyle(HubColor.ink2)
                HubMaskedValue(masked: "••••••••••••••••démo", spoken: Text(verbatim: "Valeur masquée d’exemple"))
            }
            Text(verbatim: "~/Developer/atelier-web")
                .hubFont(HubFont.rowPath)
                .foregroundStyle(HubColor.ink)
                .hubValueSurface()
            HubProgress(percent: 42, reducedMotionText: Text(verbatim: "En cours…"))
            HubProgress(percent: nil, reducedMotionText: Text(verbatim: "En cours…"))
            HubStepList {
                HubStepRow(Text(verbatim: "Connexion"), state: .done) { EmptyView() }
                HubStepRow(Text(verbatim: "Téléchargement"), state: .current) {
                    Text(verbatim: "42 %").hubFont(HubFont.callout.tabular()).foregroundStyle(HubColor.accentText)
                }
                HubStepRow(Text(verbatim: "Préparation"), state: .upcoming) { EmptyView() }
            }
        }
        .padding(HubSpace.s5)
        .frame(width: 560, alignment: .leading)
        .background(HubColor.listBackground)
    }
}
#endif
