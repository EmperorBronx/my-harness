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
            VStack(alignment: .leading, spacing: HubSpace.s4) {
                HStack {
                    Label("Comptes IA", systemImage: "sparkles")
                        .hubFont(HubFont.title2)
                        .foregroundStyle(HubColor.ink)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button("Ajouter un modèle…") { models.beginAdd() }
                        .hubSecondary()
                        .accessibilityLabel("Ajouter un modèle manuellement")
                        .accessibilityIdentifier("add-model-header")
                }
                Text("Les clés d’API sont enregistrées dans le Trousseau de ce Mac. Luina Harness ne les affiche jamais en entier et ne les envoie qu’au fournisseur concerné.")
                    .hubFont(HubFont.callout)
                    .foregroundStyle(HubColor.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(accounts.cards) { card in
                    ProviderCardView(card: card)
                }
                HubCard(spacing: HubSpace.s2) {
                    Text("Autres fournisseurs").hubFont(HubFont.headline).foregroundStyle(HubColor.ink)
                    Button("Ajouter un fournisseur…") {}
                        .hubSecondary()
                        .disabled(true)
                    Text("D’autres fournisseurs d’IA pourront être ajoutés plus tard. Ils apparaîtront ici avec le même fonctionnement.")
                        .hubFont(HubFont.caption.proportional()).foregroundStyle(HubColor.ink3)
                }
            }
            .padding(HubSpace.s5)
        }
        .frame(width: 640)
        .frame(minHeight: 420, idealHeight: 620, maxHeight: 820)
        .background(HubColor.listBackground)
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
    @State private var keyMark = FieldErrorMark()
    @State private var confirmDeletion = false
    @FocusState private var keyFocused: Bool

    private var name: String { card.descriptor.displayName }
    private var id: ProviderID { card.id }
    private var testing: Bool { card.status == .testing }

    /// Erreur qui porte sur la valeur saisie (contour, indice et annonce du champ) ; les autres echecs restent sous le champ.
    private var reportedKeyErrors: [String] {
        guard let failure = card.editFailure, ResultMessage.isFieldError(failure),
              let content = ResultMessage.content(for: failure, providerName: name, firstAdd: card.last4 == nil, isCandidate: true) else { return [] }
        return [content.message]
    }

    /// Les memes, tant que la saisie n'a pas change depuis l'envoi.
    private var keyFieldErrors: [String] { keyMark.marks(reportedKeyErrors) }

    /// Seul ecrivain de la saisie au clavier : note qu'elle a change, sans en garder de copie.
    private var keyInput: Binding<String> {
        Binding(get: { newKey }, set: { value in
            if value != newKey { keyMark.inputChanged() }
            newKey = value
        })
    }

    var body: some View {
        let accounts = app.accounts
        HubCard(.provider) {
            HStack(spacing: HubMetrics.cardHeaderSpacing) {
                HubProviderAvatar(HubProviderKind(id), name: name)
                Text(name).hubFont(HubFont.title3).foregroundStyle(HubColor.ink)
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
            Rectangle().fill(HubColor.separator).frame(height: 1)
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
        VStack(alignment: .leading, spacing: HubSpace.s2) {
            Text("Aucune clé enregistrée. Ajoutez une clé d’API \(name) pour utiliser ses modèles dans le Chat.")
                .hubFont(HubFont.callout).foregroundStyle(HubColor.ink2)
                .fixedSize(horizontal: false, vertical: true)
            Button("Ajouter une clé…") { app.accounts.beginEditing(id) }
                .hubSecondary()
                .accessibilityLabel(Text("Ajouter une clé, \(name)"))
                .accessibilityIdentifier("add-key-\(id.rawValue)")
        }
    }

    // Saisie / modification / test en cours
    private func editor(_ accounts: AccountsModel) -> some View {
        VStack(alignment: .leading, spacing: HubSpace.s2) {
            // Pas de libelle visible au-dessus du champ : le texte d'invite le nomme.
            HubFormField {
                SecureField("Nouvelle clé d’API", text: keyInput)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    .focused($keyFocused)
                    .disabled(testing)
                    .hubFieldInvalid(!keyFieldErrors.isEmpty)
                    .accessibilityLabel("Nouvelle clé d’API")
                    .accessibilityHint(Text(verbatim: FieldErrorText.hint(helpText, errors: keyFieldErrors)))
                    .accessibilityIdentifier("key-field-\(id.rawValue)")
                    .onSubmit { submit(accounts) }
            } message: {
                HubFieldHelp(Text(verbatim: helpText))
            }
            keyHelp
            if !newKey.isEmpty, !card.descriptor.keyFormatLooksPlausible(newKey) {
                Label("Cette clé ne ressemble pas au format attendu. Vous pouvez tout de même la tester.", systemImage: "info.circle")
                    .hubFont(HubFont.help).foregroundStyle(HubColor.ink3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if testing {
                HStack(spacing: HubSpace.s2) {
                    ProgressView().controlSize(.small)
                    Text("Vérification de la clé auprès de \(name)… (10 s maximum)").hubFont(HubFont.callout)
                }
                .accessibilityElement(children: .combine)
            }
            if let failure = card.editFailure {
                ResultMessage(outcome: failure, providerName: name, firstAdd: card.last4 == nil, isCandidate: true)
                    .accessibilityIdentifier("edit-failure-\(id.rawValue)")
            }
            HStack {
                if testing {
                    Button("Annuler le test") { accounts.cancelTest(id) }
                        .hubSecondary()
                        .accessibilityIdentifier("cancel-test-\(id.rawValue)")
                } else {
                    Button("Annuler") { newKey = ""; accounts.cancelEditing(id) }
                        .hubSecondary()
                        .keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("cancel-edit-\(id.rawValue)")
                    Button("Enregistrer et tester") { submit(accounts) }
                        .hubPrimary()
                        .disabled(newKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityIdentifier("save-test-\(id.rawValue)")
                }
            }
        }
        .onAppear { keyFocused = true }
        .onChange(of: card.editFailure) { if card.editFailure != nil { keyFocused = true } }
        .onChange(of: card.isEditing) { if !card.isEditing { newKey = "" } }
        // Un refus est deja annonce par `AccountsModel` : seule l'erreur de champ qu'il n'annonce pas l'est ici.
        .announcesFieldError(card.editFailure == .rejected ? [] : keyFieldErrors,
                             shown: card.editFailure == .rejected ? [] : reportedKeyErrors, attempt: keyMark.attempts)
    }

    /// Lien vers la page officielle de gestion des cles (navigateur par defaut) et aide sur la facturation.
    @ViewBuilder
    private var keyHelp: some View {
        if let url = card.descriptor.keyHelpURL {
            Link(destination: url) {
                if let title = card.descriptor.keyHelpTitle { Text(verbatim: title) } else { Text("Obtenir une clé chez \(name)") }
            }
            .hubLink()
            .hubFont(HubFont.help)
            .accessibilityLabel(Text(verbatim: card.descriptor.keyHelpTitle ?? String(localized: "Où trouver ma clé \(name) ?")))
            .accessibilityHint("Ouvre la page d’aide dans le navigateur")
            .accessibilityIdentifier("key-help-\(id.rawValue)")
        }
        if let note = card.descriptor.billingNote {
            HubFieldHelp(Text(verbatim: note))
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
        keyMark.submitted()
    }

    // Cle enregistree (valide, invalide, non verifiee, test en cours sur cle existante)
    private func storedKey(_ last4: String, _ accounts: AccountsModel) -> some View {
        VStack(alignment: .leading, spacing: HubSpace.s2) {
            HStack(spacing: HubSpace.s2) {
                Text("Clé d’API").hubFont(HubFont.callout.weight(.semibold)).foregroundStyle(HubColor.ink2)
                HubMaskedValue(
                    masked: String(repeating: "•", count: 16) + last4,
                    spoken: Text("Clé d’API enregistrée, se terminant par \(last4.map(String.init).joined(separator: ", "))")
                )
                .accessibilityIdentifier("masked-key-\(id.rawValue)")
            }
            statusMessage
            if testing {
                HStack(spacing: HubSpace.s2) {
                    ProgressView().controlSize(.small)
                    Text("Vérification de la clé auprès de \(name)… (10 s maximum)").hubFont(HubFont.callout)
                }
                .accessibilityElement(children: .combine)
            }
            HStack {
                if testing {
                    Button("Annuler le test") { accounts.cancelTest(id) }
                        .hubSecondary()
                        .accessibilityIdentifier("cancel-test-\(id.rawValue)")
                } else {
                    let invalid = card.status == .invalid
                    Button("Tester la connexion") { accounts.test(id) }
                        .hubSecondary()
                        .accessibilityLabel(Text("Tester la connexion, \(name)"))
                        .accessibilityIdentifier("test-\(id.rawValue)")
                    Button("Modifier la clé…") { accounts.beginEditing(id) }
                        .hubProminence(invalid)
                        .accessibilityLabel(Text("Modifier la clé, \(name)"))
                        .accessibilityIdentifier("edit-\(id.rawValue)")
                    Spacer()
                    // Action destructive separee des autres (a droite), texte en couleur d'erreur.
                    HubDangerButton { confirmDeletion = true } label: { Text("Supprimer la clé…") }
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
                ResultBanner(content: .init(status: .warning, message: String(localized: "La clé est valide mais la limite d’utilisation est atteinte.")))
            } else if let date = card.testedAt {
                ResultBanner(content: .init(status: .success, message: String(localized: "Connexion réussie. Testée aujourd’hui à \(date.formatted(date: .omitted, time: .shortened)).")))
                if let provider = app.models.provider(id), provider.fetchedAt != nil, !provider.isFallback {
                    Text("\(provider.entries.filter { !$0.isManual }.count) modèles récupérés").hubFont(HubFont.caption).foregroundStyle(HubColor.ink3)
                }
            }
        case .invalid:
            ResultMessage(outcome: .rejected, providerName: name)
        case .unverified(let reason):
            ResultMessage(outcome: reason.outcome, providerName: name)
        case .untested:
            Text("Clé enregistrée. Testez la connexion pour la vérifier.").hubFont(HubFont.callout).foregroundStyle(HubColor.ink2)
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

/// Resultat d'un test : statut de la charte (symbole, barre ou cadre) et message deja localise.
struct ResultContent: Equatable {
    let status: HubStatus
    let message: String
    /// Texte du fournisseur (NON FIABLE, deja nettoye et borne par HubCore), montre en texte brut sous le message.
    var detail: String?
}

/// Ligne de resultat (charte C23 `inline`) : bandeau sans titre, avec les memes regles de barre (avertissement) et de cadre
/// (erreur) que les autres bandeaux. Les chiffres (l'heure du test) sont de chasse egale.
struct ResultBanner: View {
    let content: ResultContent

    var body: some View {
        HubBanner(content.status, message: Text(HubFont.tabularDigits(content.message, in: HubFont.bannerBody)), detail: {
            if let detail = content.detail {
                // Le libelle dit que la suite ne vient pas de Luina Harness ; VoiceOver lit les deux d'un bloc, par un libelle explicite.
                // Texte NON selectionnable : regle du projet sur les ecrans de saisie des secrets (test `secretsPresentation`).
                let label = String(localized: "Réponse du fournisseur :")
                VStack(alignment: .leading, spacing: HubSpace.s1) {
                    Text(verbatim: label)
                        .hubFont(HubFont.caption.proportional().weight(.semibold))
                        .foregroundStyle(HubColor.ink2)
                    // `verbatim` : ni Markdown ni lien.
                    Text(verbatim: detail)
                        .hubFont(HubFont.codeMeta)
                        .foregroundStyle(HubColor.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityAddTraits(.isStaticText)
                .accessibilityLabel(Text(verbatim: "\(label) \(detail)"))
                .accessibilityIdentifier("provider-reply")
            }
        }, actions: { EmptyView() })
    }
}

/// Message de resultat d'un test (SPEC 6) : texte + icone, jamais la couleur seule.
struct ResultMessage: View {
    let outcome: ConnectionTestOutcome
    let providerName: String
    /// Premier ajout : la cle refusee n'a pas ete enregistree (addendum 5.2).
    var firstAdd = false
    /// Le test porte sur la cle saisie dans le champ (et non sur la cle enregistree).
    var isCandidate = false

    var body: some View {
        if let content = Self.content(for: outcome, providerName: providerName, firstAdd: firstAdd, isCandidate: isCandidate) {
            ResultBanner(content: content)
        }
    }

    /// Octogone et cadre pour les erreurs, triangle et barre pour l'avertissement, fond neutre quand le test n'a pas pu avoir lieu.
    static func content(for outcome: ConnectionTestOutcome, providerName: String, firstAdd: Bool = false, isCandidate: Bool = false) -> ResultContent? {
        switch outcome {
        case .rejected:
            .init(status: .error, message: firstAdd
                ? String(localized: "Clé refusée par \(providerName). Elle n’a pas été enregistrée. Vérifiez que la clé est complète et qu’elle n’a pas été révoquée, puis corrigez-la.")
                : String(localized: "Clé refusée par \(providerName). Vérifiez que la clé est complète et qu’elle n’a pas été révoquée, puis modifiez la clé."))
        case .unreachable:
            .init(status: .neutral(symbol: "wifi.slash"), message: String(localized: "Impossible de tester : pas de connexion Internet."))
        case .timedOut:
            .init(status: .neutral(symbol: "clock"), message: String(localized: "\(providerName) n’a pas répondu dans les 10 secondes. Réessayez."))
        case .unavailable:
            .init(status: .neutral(symbol: "exclamationmark.circle"),
                  message: String(localized: "Impossible de tester : \(providerName) est momentanément indisponible. Réessayez."))
        case .keyNotScopedToWorkspace:
            .init(status: .error, message: isCandidate
                ? String(localized: "Cette clé n’est pas limitée à un espace de travail. Créez une clé limitée à un espace de travail dans la Console Anthropic, puis collez-la ici.")
                : String(localized: "Cette clé n’est pas limitée à un espace de travail. Créez une clé limitée à un espace de travail dans la Console Anthropic, puis remplacez-la avec « Modifier la clé… »."))
        case .refused(let serverMessage):
            .init(status: .neutral(symbol: "exclamationmark.circle"), message: String(localized: "Le fournisseur a refusé la requête."),
                  detail: serverMessage.isEmpty ? nil : serverMessage)
        case .validButLimited:
            .init(status: .warning, message: String(localized: "La clé est valide mais la limite d’utilisation est atteinte."))
        case .malformedKey:
            .init(status: .error, message: String(localized: "La clé est vide ou mal formée."))
        case .storageFailed:
            .init(status: .error, message: String(localized: "Le Trousseau a refusé l’enregistrement de la clé."))
        case .missingKey, .valid, .cancelled:
            nil
        }
    }

    /// La saisie elle-meme est en cause (et non le reseau ou le Trousseau).
    static func isFieldError(_ outcome: ConnectionTestOutcome) -> Bool {
        outcome == .rejected || outcome == .malformedKey || outcome == .keyNotScopedToWorkspace
    }
}
