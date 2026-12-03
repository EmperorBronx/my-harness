import SwiftUI
import HubCore
import HubDesign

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

        VStack(alignment: .leading, spacing: HubSpace.s3) {
            Text(editing ? "Modifier le modèle" : "Ajouter un modèle")
                .hubFont(HubFont.title2)
                .foregroundStyle(HubColor.ink)
                .accessibilityAddTraits(.isHeader)

            // Fournisseur
            HubFormField(Text("Fournisseur")) {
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
            } message: {
                if let selected, !selected.hasKey, !editing {
                    Label("Ce modèle n’apparaîtra dans le Chat qu’après l’ajout d’une clé.", systemImage: "info.circle")
                        .hubFont(HubFont.help).foregroundStyle(HubColor.ink3)
                }
            }

            // Identifiant
            HubFormField(Text("Identifiant du modèle")) {
                TextField("Identifiant exact", text: Binding(
                    get: { models.form?.modelID ?? "" },
                    set: { models.form?.modelID = $0; models.revalidate() }
                ))
                .hubFont(HubFont.code)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .focused($focus, equals: .modelID)
                .onSubmit { models.submit() }
                .hubFieldInvalid(form.error != nil)
                .accessibilityLabel("Identifiant du modèle, obligatoire")
                // Erreur dans l'aide (et non dans la valeur, qui doit rester le texte saisi) ; annoncee au lecteur d'ecran.
                .accessibilityHint(Text(verbatim: FieldErrorText.hint(errors: errors(form))))
                .accessibilityIdentifier("form-model-id")
            } message: {
                if let error = form.error {
                    HubFieldError(Text(verbatim: error.localizedDescription))
                        .accessibilityIdentifier("form-error")
                } else {
                    HubFieldHelp(Text("Aucune vérification n’est faite ici : si le fournisseur ne reconnaît pas l’identifiant, l’erreur s’affichera au premier envoi."))
                }
                if editing {
                    Label("Les conversations existantes gardent l’ancien identifiant.", systemImage: "info.circle")
                        .hubFont(HubFont.help).foregroundStyle(HubColor.ink3)
                }
            }

            // Nom d'affichage
            HubFormField(Text("Nom d’affichage (facultatif)")) {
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
            } message: {
                EmptyView()
            }

            HStack {
                Spacer()
                Button("Annuler") { models.cancelForm() }
                    .hubSecondary()
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("form-cancel")
                Button(editing ? "Enregistrer" : "Ajouter") { models.submit() }
                    .keyboardShortcut(.defaultAction)
                    .hubPrimary()
                    .accessibilityIdentifier("form-submit")
            }
        }
        .padding(HubSpace.s6)
        .frame(width: 460)
        .background(HubColor.contentBackground)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .onAppear { focus = initial.providerPreselected ? .modelID : .provider }
        .onChange(of: form.error) {
            // Le focus revient sur le champ en cause.
            if form.error != nil { focus = form.error == .nameTooLong ? .name : .modelID }
        }
        .announcesFieldError(errors(form))
    }

    private func errors(_ form: ModelsModel.Form) -> [String] {
        form.error.map { [$0.localizedDescription] } ?? []
    }
}
