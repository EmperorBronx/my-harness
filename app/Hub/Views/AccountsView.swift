import SwiftUI
import HubCore
import HubDesign

/// Reglages > Comptes IA (SPEC 6) : un bloc par fournisseur, genere depuis la liste du registre.
struct AccountsView: View {
    @Environment(AppState.self) private var app

    var body: some View {
        @Bindable var models = app.models
        let accounts = app.accounts
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Label("Comptes IA", systemImage: "sparkles")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button("Ajouter un modèle…") { models.beginAdd() }
                        .accessibilityLabel("Ajouter un modèle manuellement")
                        .accessibilityIdentifier("add-model-header")
                }
                Text("Les clés d’API sont enregistrées dans le Trousseau de ce Mac. Luina Harness ne les affiche jamais en entier et ne les envoie qu’au fournisseur concerné.")
                    .font(.callout)
                    .foregroundStyle(Theme.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(accounts.cards) { card in
                    ProviderCardView(card: card)
                }
                HubCard(spacing: 6) {
                    Text("Autres fournisseurs").hubFont(HubFont.headline).foregroundStyle(Theme.ink)
                    Button("Ajouter un fournisseur…") {}
                        .disabled(true)
                    Text("D’autres fournisseurs d’IA pourront être ajoutés plus tard. Ils apparaîtront ici avec le même fonctionnement.")
                        .hubFont(HubFont.caption.proportional()).foregroundStyle(Theme.ink3)
                }
            }
            .padding(20)
        }
        .frame(width: 640)
        .frame(minHeight: 420, idealHeight: 620, maxHeight: 820)
        .background(Theme.listBackground)
        .hubTint()
        .task {
            await accounts.load()
            await app.models.load() // cache local d'abord, puis actualisation des listes de plus de 24 h
        }
        .sheet(item: $models.form) { form in ModelFormSheet(initial: form) }
        .sheet(item: $models.pendingDeletion) { model in
            ConfirmSheet(
                title: String(localized: "Supprimer le modèle « \(model.displayName) » ?"),
                message: String(localized: "Les conversations qui utilisent ce modèle le conservent. Il disparaît seulement de la liste ; vous pourrez le rajouter plus tard."),
                confirmTitle: "Supprimer le modèle"
            ) { app.models.confirmDeletion() }
        }
        .accessibilityIdentifier("accounts")
    }
}

struct ProviderCardView: View {
    @Environment(AppState.self) private var app
    let card: AccountsModel.Card
    @State private var newKey = ""
    @State private var confirmDeletion = false
    @FocusState private var keyFocused: Bool

    private var name: String { card.descriptor.displayName }
    private var id: ProviderID { card.id }
    private var testing: Bool { card.status == .testing }

    var body: some View {
        let accounts = app.accounts
        HubCard(.provider) {
            HStack(spacing: 10) {
                HubProviderAvatar(HubProviderKind(id), name: name)
                Text(name).hubFont(HubFont.title3).foregroundStyle(Theme.ink)
                Spacer()
                StatusBadge(status: card.status, isEditing: card.isEditing)
            }
            if card.isEditing || (card.last4 == nil && card.status != .notConfigured) {
                editor(accounts)
            } else if let last4 = card.last4 {
                storedKey(last4, accounts)
            } else {
                notConfigured
            }
            Rectangle().fill(Theme.separator).frame(height: 1)
            ModelsSectionView(providerID: id)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(name))
        .accessibilityIdentifier("provider-\(id.rawValue)")
        .sheet(isPresented: $confirmDeletion) {
            ConfirmSheet(
                title: String(localized: "Supprimer la clé d’API \(name) ?"),
                message: String(localized: "La clé se terminant par \(card.last4 ?? "") sera retirée du Trousseau de ce Mac. Vos conversations sont conservées, mais les modèles de \(name) ne répondront plus tant qu’une nouvelle clé n’est pas ajoutée."),
                confirmTitle: "Supprimer la clé"
            ) { accounts.delete(id) }
        }
    }

    // Non configuree
    private var notConfigured: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Aucune clé enregistrée. Ajoutez une clé d’API \(name) pour utiliser ses modèles dans le Chat.")
                .font(.callout).foregroundStyle(Theme.ink2)
            Button("Ajouter une clé…") { app.accounts.beginEditing(id) }
                .accessibilityLabel(Text("Ajouter une clé, \(name)"))
                .accessibilityIdentifier("add-key-\(id.rawValue)")
        }
    }

    // Saisie / modification / test en cours
    private func editor(_ accounts: AccountsModel) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SecureField("Nouvelle clé d’API", text: $newKey)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .focused($keyFocused)
                .disabled(testing)
                .accessibilityLabel("Nouvelle clé d’API")
                .accessibilityHint(helpText)
                .accessibilityIdentifier("key-field-\(id.rawValue)")
                .onSubmit { submit(accounts) }
            Text(helpText).font(.caption).foregroundStyle(Theme.ink3).fixedSize(horizontal: false, vertical: true)
            keyHelp
            if !newKey.isEmpty, !card.descriptor.keyFormatLooksPlausible(newKey) {
                Label("Cette clé ne ressemble pas au format attendu. Vous pouvez tout de même la tester.", systemImage: "info.circle")
                    .font(.caption).foregroundStyle(Theme.ink3)
            }
            if testing {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Vérification de la clé auprès de \(name)… (10 s maximum)").font(.callout)
                }
                .accessibilityElement(children: .combine)
            }
            if let failure = card.editFailure {
                ResultMessage(outcome: failure, providerName: name, firstAdd: card.last4 == nil)
                    .accessibilityIdentifier("edit-failure-\(id.rawValue)")
            }
            HStack {
                if testing {
                    Button("Annuler le test") { accounts.cancelTest(id) }
                        .accessibilityIdentifier("cancel-test-\(id.rawValue)")
                } else {
                    Button("Annuler") { newKey = ""; accounts.cancelEditing(id) }
                        .keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("cancel-edit-\(id.rawValue)")
                    Button("Enregistrer et tester") { submit(accounts) }
                        .buttonStyle(.borderedProminent)
                        .disabled(newKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityIdentifier("save-test-\(id.rawValue)")
                }
            }
        }
        .onAppear { keyFocused = true }
        .onChange(of: card.editFailure) { if card.editFailure != nil { keyFocused = true } }
        .onChange(of: card.isEditing) { if !card.isEditing { newKey = "" } }
    }

    /// Lien vers la page officielle de gestion des cles (navigateur par defaut) et aide sur la facturation.
    @ViewBuilder
    private var keyHelp: some View {
        if let url = card.descriptor.keyHelpURL {
            Link(destination: url) {
                if let title = card.descriptor.keyHelpTitle { Text(verbatim: title) } else { Text("Obtenir une clé chez \(name)") }
            }
            .font(.caption)
            .accessibilityLabel(Text(verbatim: card.descriptor.keyHelpTitle ?? String(localized: "Où trouver ma clé \(name) ?")))
            .accessibilityHint("Ouvre la page d’aide dans le navigateur")
            .accessibilityIdentifier("key-help-\(id.rawValue)")
        }
        if let note = card.descriptor.billingNote {
            Text(verbatim: note).font(.caption).foregroundStyle(Theme.ink3).fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("billing-note-\(id.rawValue)")
        }
    }

    private var helpText: String {
        var text: String
        if let last4 = card.last4 {
            text = String(localized: "Collez la clé complète. Elle remplace la clé actuelle (se terminant par \(last4)) une fois le test réussi.")
        } else {
            text = String(localized: "Collez la clé complète. Elle n’est enregistrée qu’après un test de connexion réussi.")
        }
        // Indice de forme : jamais bloquant.
        if let prefix = card.descriptor.keyPrefix { text += " " + String(localized: "Elle commence en général par « \(prefix) ».") }
        return text
    }

    private func submit(_ accounts: AccountsModel) {
        let key = newKey
        guard !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, !testing else { return }
        accounts.saveAndTest(id, rawKey: key)
        newKey = "" // la saisie ne reste pas dans l'etat de la vue (elle est transmise au service)
    }

    // Cle enregistree (valide, invalide, non verifiee, test en cours sur cle existante)
    private func storedKey(_ last4: String, _ accounts: AccountsModel) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Clé d’API").font(.callout).foregroundStyle(Theme.ink2)
                Text(String(repeating: "•", count: 16) + last4)
                    .font(.system(.callout, design: .monospaced))
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Theme.fieldMuted, in: RoundedRectangle(cornerRadius: Theme.Radius.small))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("Clé d’API enregistrée, se terminant par \(last4.map(String.init).joined(separator: ", "))"))
                    .accessibilityIdentifier("masked-key-\(id.rawValue)")
            }
            statusMessage
            if testing {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Vérification de la clé auprès de \(name)… (10 s maximum)").font(.callout)
                }
                .accessibilityElement(children: .combine)
            }
            HStack {
                if testing {
                    Button("Annuler le test") { accounts.cancelTest(id) }
                        .accessibilityIdentifier("cancel-test-\(id.rawValue)")
                } else {
                    let invalid = card.status == .invalid
                    Button("Tester la connexion") { accounts.test(id) }
                        .accessibilityLabel(Text("Tester la connexion, \(name)"))
                        .accessibilityIdentifier("test-\(id.rawValue)")
                    Button("Modifier la clé…") { accounts.beginEditing(id) }
                        .prominent(invalid)
                        .accessibilityLabel(Text("Modifier la clé, \(name)"))
                        .accessibilityIdentifier("edit-\(id.rawValue)")
                    Spacer()
                    // Action destructive separee des autres (a droite), texte en couleur d'erreur.
                    Button("Supprimer la clé…", role: .destructive) { confirmDeletion = true }
                        .foregroundStyle(Theme.err)
                        .accessibilityLabel(Text("Supprimer la clé, \(name)"))
                        .accessibilityIdentifier("delete-\(id.rawValue)")
                }
            }
        }
    }

    @ViewBuilder
    private var statusMessage: some View {
        switch card.status {
        case .valid(let limited):
            if limited {
                Label("La clé est valide mais la limite d’utilisation est atteinte.", systemImage: "exclamationmark.triangle.fill")
                    .resultLine(.warn)
            } else if let date = card.testedAt {
                Label("Connexion réussie. Testée aujourd’hui à \(date.formatted(date: .omitted, time: .shortened)).", systemImage: "checkmark.circle.fill")
                    .resultLine(.ok)
                if let provider = app.models.provider(id), provider.fetchedAt != nil, !provider.isFallback {
                    Text("\(provider.entries.filter { !$0.isManual }.count) modèles récupérés").font(.caption).foregroundStyle(Theme.ink3)
                }
            }
        case .invalid:
            ResultMessage(outcome: .rejected, providerName: name)
        case .unverified(let reason):
            ResultMessage(outcome: reason == .timeout ? .timedOut : (reason == .offline ? .unreachable : .unavailable), providerName: name)
        case .untested:
            Text("Clé enregistrée. Testez la connexion pour la vérifier.").font(.callout).foregroundStyle(Theme.ink2)
        default:
            EmptyView()
        }
    }
}

struct StatusBadge: View {
    let status: AccountsModel.Status
    let isEditing: Bool

    /// Libelle et statut de la charte : le statut est toujours porte par l'icone (ou le point « en cours ») ET le libelle.
    private var content: (String, HubStatus)? {
        if isEditing, status != .testing { return (String(localized: "Modification en cours"), .neutral(symbol: "pencil")) }
        switch status {
        case .notConfigured: return (String(localized: "Non configurée"), .neutral(symbol: "circle.dashed"))
        case .untested: return (String(localized: "Non testée"), .neutral(symbol: "questionmark.circle"))
        case .testing: return (String(localized: "Test en cours…"), .running)
        case .valid: return (String(localized: "Valide"), .success)
        case .invalid: return (String(localized: "Invalide"), .error)
        case .unverified: return (String(localized: "Non vérifiée"), .neutral(symbol: "wifi.slash"))
        }
    }

    var body: some View {
        if let (title, badge) = content {
            HubStatusBadge(badge, label: Text(verbatim: title))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(String(localized: "Statut : \(title)"))
                .accessibilityIdentifier("status-badge")
        }
    }
}

/// Ligne de resultat (`.result-line`) : fond teinte + texte + icone (jamais la couleur seule).
enum ResultTone { case ok, warn, err, neutral }

extension View {
    func resultLine(_ tone: ResultTone) -> some View {
        let color: Color, fill: Color
        switch tone {
        case .ok: (color, fill) = (Theme.ok, Theme.okBackground)
        case .warn: (color, fill) = (Theme.warn, Theme.warnBackground)
        case .err: (color, fill) = (Theme.err, Theme.errBackground)
        case .neutral: (color, fill) = (Theme.ink2, Theme.fieldMuted)
        }
        return self
            .font(.callout)
            .foregroundStyle(color)
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(fill, in: RoundedRectangle(cornerRadius: Theme.Radius.medium))
    }
}

/// Message de resultat d'un test (SPEC 6) : texte + icone, jamais la couleur seule.
struct ResultMessage: View {
    let outcome: ConnectionTestOutcome
    let providerName: String
    /// Premier ajout : la cle refusee n'a pas ete enregistree (addendum 5.2).
    var firstAdd = false

    var body: some View {
        switch outcome {
        case .rejected:
            Group {
                if firstAdd {
                    Label("Clé refusée par \(providerName). Elle n’a pas été enregistrée. Vérifiez que la clé est complète et qu’elle n’a pas été révoquée, puis corrigez-la.", systemImage: "xmark.octagon")
                } else {
                    Label("Clé refusée par \(providerName). Vérifiez que la clé est complète et qu’elle n’a pas été révoquée, puis modifiez la clé.", systemImage: "xmark.octagon")
                }
            }
            .resultLine(.err)
        case .unreachable:
            Label("Impossible de tester : pas de connexion Internet.", systemImage: "wifi.slash").resultLine(.neutral)
        case .timedOut:
            Label("\(providerName) n’a pas répondu dans les 10 secondes. Réessayez.", systemImage: "clock").resultLine(.neutral)
        case .unavailable:
            Label("Impossible de tester : \(providerName) est momentanément indisponible. Réessayez.", systemImage: "exclamationmark.circle").resultLine(.neutral)
        case .validButLimited:
            Label("La clé est valide mais la limite d’utilisation est atteinte.", systemImage: "exclamationmark.triangle.fill").resultLine(.warn)
        case .malformedKey:
            Label("La clé est vide ou mal formée.", systemImage: "xmark.octagon").resultLine(.err)
        case .storageFailed:
            Label("Le Trousseau a refusé l’enregistrement de la clé.", systemImage: "xmark.octagon").resultLine(.err)
        case .missingKey, .valid, .cancelled:
            EmptyView()
        }
    }
}
