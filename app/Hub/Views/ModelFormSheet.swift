import SwiftUI
import HubCore

/// Feuille « Ajouter un modele » / « Modifier le modele » (addendum 5.1 et ecran 19). Toute la validation est dans HubCore ;
/// la feuille affiche les messages et garde le focus sur le champ en cause. Le bouton principal reste actif.
struct ModelFormSheet: View {
    @Environment(AppState.self) private var app
    let initial: ModelsModel.Form
    @FocusState private var focus: Field?

    private enum Field { case provider, modelID, name }

    var body: some View {
        @Bindable var models = app.models
        let form = models.form ?? initial
        let editing = form.isEditing
        let providers = models.providers
        let selected = providers.first { $0.id == form.providerID }

        VStack(alignment: .leading, spacing: 14) {
            Text(editing ? "Modifier le modèle" : "Ajouter un modèle")
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)

            // Fournisseur
            VStack(alignment: .leading, spacing: 4) {
                Text("Fournisseur").font(.callout.weight(.medium))
                Picker("Fournisseur", selection: Binding(
                    get: { models.form?.providerID ?? form.providerID },
                    set: { models.form?.providerID = $0 }
                )) {
                    ForEach(providers) { entry in
                        if entry.hasKey {
                            Text(verbatim: entry.provider.displayName).tag(entry.id)
                        } else {
                            Text("\(entry.provider.displayName) (aucune clé)").tag(entry.id)
                        }
                    }
                }
                .labelsHidden()
                .disabled(editing) // H5 : le fournisseur d'un modele existant n'est pas modifiable
                .focused($focus, equals: .provider)
                .accessibilityIdentifier("form-provider")
                if let selected, !selected.hasKey, !editing {
                    Label("Ce modèle n’apparaîtra dans le Chat qu’après l’ajout d’une clé.", systemImage: "info.circle")
                        .font(.caption).foregroundStyle(Theme.ink3)
                }
            }

            // Identifiant
            VStack(alignment: .leading, spacing: 4) {
                Text("Identifiant du modèle").font(.callout.weight(.medium))
                TextField("Identifiant exact", text: Binding(
                    get: { models.form?.modelID ?? "" },
                    set: { models.form?.modelID = $0; models.revalidate() }
                ))
                .font(.body.monospaced())
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .focused($focus, equals: .modelID)
                .onSubmit { models.submit() }
                .overlay { if form.error != nil { RoundedRectangle(cornerRadius: Theme.Radius.small).strokeBorder(Theme.err, lineWidth: 2) } }
                .accessibilityLabel("Identifiant du modèle, obligatoire")
                // Erreur dans l'aide (et non dans la valeur, qui doit rester le texte saisi) ; annoncee au lecteur d'ecran.
                .accessibilityHint(form.error.map { Text("invalide. \($0.localizedDescription)") } ?? Text(verbatim: ""))
                .accessibilityIdentifier("form-model-id")
                if let error = form.error {
                    Label(error.localizedDescription, systemImage: "xmark.octagon")
                        .font(.callout).foregroundStyle(Theme.err)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("form-error")
                } else {
                    Text("Aucune vérification n’est faite ici : si le fournisseur ne reconnaît pas l’identifiant, l’erreur s’affichera au premier envoi.")
                        .font(.caption).foregroundStyle(Theme.ink3).fixedSize(horizontal: false, vertical: true)
                }
                if editing {
                    Label("Les conversations existantes gardent l’ancien identifiant.", systemImage: "info.circle")
                        .font(.caption).foregroundStyle(Theme.ink3)
                }
            }

            // Nom d'affichage
            VStack(alignment: .leading, spacing: 4) {
                Text("Nom d’affichage (facultatif)").font(.callout.weight(.medium))
                TextField("Par défaut : l’identifiant", text: Binding(
                    get: { models.form?.displayName ?? "" },
                    set: {
                        models.form?.displayName = String($0.prefix(ModelConfigRules.maxNameLength))
                        models.revalidate()
                    }
                ))
                .textFieldStyle(.roundedBorder)
                .focused($focus, equals: .name)
                .onSubmit { models.submit() }
                .accessibilityLabel("Nom d’affichage, facultatif")
                .accessibilityIdentifier("form-display-name")
            }

            HStack {
                Spacer()
                Button("Annuler") { models.cancelForm() }
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("form-cancel")
                Button(editing ? "Enregistrer" : "Ajouter") { models.submit() }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("form-submit")
            }
        }
        .padding(22)
        .frame(width: 460)
        .background(Theme.contentBackground)
        .hubTint()
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .onAppear { focus = initial.providerPreselected ? .modelID : .provider }
        .onChange(of: form.error) {
            // Le focus revient sur le champ en cause.
            if form.error != nil { focus = form.error == .nameTooLong ? .name : .modelID }
        }
    }
}
