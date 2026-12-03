import SwiftUI
import HubCore
import HubDesign

enum SettingsTab: String, Hashable {
    case accounts, github
}

/// Fenetre Reglages : deux onglets (SPEC §2 mis a jour : Comptes IA, GitHub). La barre d'onglets apparait des le deuxieme onglet.
struct SettingsView: View {
    @Environment(AppState.self) private var app

    var body: some View {
        @Bindable var app = app
        TabView(selection: $app.settingsTab) {
            AccountsView()
                .tabItem { Label("Comptes IA", systemImage: "sparkles") }
                .tag(SettingsTab.accounts)
            GitHubSettingsView()
                .tabItem { Label("GitHub", systemImage: "chevron.left.forwardslash.chevron.right") }
                .tag(SettingsTab.github)
        }
    }
}

/// Reglages > GitHub (maquette 30) : une carte, six etats. Le jeton va au Trousseau par `GitHubAccount` ; l'interface ne connait que les
/// 4 derniers caracteres. Champ securise sans bouton « afficher » ; la valeur saisie est effacee des l'envoi.
struct GitHubSettingsView: View {
    @Environment(AppState.self) private var app
    @State private var newToken = ""
    @State private var tokenMark = FieldErrorMark()
    @State private var confirmDeletion = false
    @State private var helpExpanded = false
    @FocusState private var tokenFocused: Bool
    /// Demandes de focus faites par un geste de l'utilisateur, et derniere servie : rien d'autre ne focalise le champ du jeton.
    @State private var focusRequests = 0
    @State private var servedFocusRequests = 0

    /// Le temps d'un affichage avant de donner le focus au champ du jeton.
    private static let focusDelay = Duration.milliseconds(50)

    /// [A VERIFIER] Page de creation d'un jeton « a granularite fine » sur GitHub, ecrite de memoire (addendum PJ-4, point ouvert).
    private static let tokenCreationURL = URL(string: "https://github.com/settings/personal-access-tokens/new")

    /// Erreur qui porte sur la valeur saisie (contour, indice et annonce du champ). Jamais la saisie elle-meme.
    private var reportedTokenErrors: [String] {
        let github = app.github
        guard let failure = github.editFailure, Self.isFieldError(failure),
              let content = Self.failureContent(for: failure, firstAdd: github.last4 == nil) else { return [] }
        return [content.message]
    }

    /// Les memes, tant que la saisie n'a pas change depuis l'envoi.
    private var tokenFieldErrors: [String] { tokenMark.marks(reportedTokenErrors) }

    /// Seul ecrivain de la saisie au clavier : note qu'elle a change, sans en garder de copie.
    private var tokenInput: Binding<String> {
        Binding(get: { newToken }, set: { value in
            if value != newToken { tokenMark.inputChanged() }
            newToken = value
        })
    }

    var body: some View {
        let github = app.github
        ScrollView {
            VStack(alignment: .leading, spacing: HubSpace.s4) {
                Label("GitHub", systemImage: "chevron.left.forwardslash.chevron.right")
                    .hubFont(HubFont.title2)
                    .foregroundStyle(HubColor.ink)
                    .accessibilityAddTraits(.isHeader)
                Text("Un compte GitHub n’est nécessaire que pour cloner des dépôts privés. Les dépôts publics se clonent sans compte. Le jeton est enregistré dans le Trousseau de ce Mac ; Luina Harness ne l’affiche jamais en entier et ne l’envoie qu’à GitHub.")
                    .hubFont(HubFont.callout).foregroundStyle(HubColor.ink2).fixedSize(horizontal: false, vertical: true)
                card(github)
                privacyNote
            }
            .padding(HubSpace.s5)
        }
        .frame(width: 640)
        .frame(minHeight: 420, idealHeight: 620, maxHeight: 820)
        .background(HubColor.listBackground)
        .task { await github.load() }
        // Redirection : une demande de focus encore en attente est abandonnee.
        .onChange(of: github.tokenEntryHeld) {
            if github.tokenEntryHeld {
                servedFocusRequests = focusRequests
                tokenFocused = false
            }
        }
        .sheet(isPresented: $confirmDeletion) {
            ConfirmSheet(
                title: String(localized: "Supprimer le jeton GitHub se terminant par \(github.last4 ?? "") ?"),
                message: String(localized: "Les dépôts déjà clonés ne sont pas touchés. Vous ne pourrez plus cloner de dépôts privés."),
                confirmTitle: "Supprimer le jeton"
            ) { github.delete() }
        }
        .accessibilityIdentifier("github-settings")
    }

    // MARK: Carte

    private func card(_ github: GitHubModel) -> some View {
        HubCard(.provider) {
            HStack(spacing: HubMetrics.cardHeaderSpacing) {
                HubAvatar(Text("G"), fill: HubColor.ink2)
                Text("GitHub").hubFont(HubFont.title3).foregroundStyle(HubColor.ink)
                Spacer()
                GitHubStatusBadge(state: github.state)
            }
            switch github.state {
            case .notConfigured: notConfigured(github)
            case .editing: editor(github)
            case .testing: testing(github)
            case .valid, .invalid, .unverified: stored(github)
            }
            Rectangle().fill(HubColor.separator).frame(height: 1)
            help
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("GitHub"))
        .accessibilityIdentifier("github-card")
    }

    private func notConfigured(_ github: GitHubModel) -> some View {
        VStack(alignment: .leading, spacing: HubSpace.s2) {
            Text("Aucun jeton enregistré. Ajoutez un jeton pour cloner des dépôts privés. Les dépôts publics n’en ont pas besoin.")
                .hubFont(HubFont.callout).foregroundStyle(HubColor.ink2)
                .fixedSize(horizontal: false, vertical: true)
            Button("Ajouter un jeton…") { openTokenEntry(github) }
                .hubSecondary()
                .accessibilityLabel(Text("Ajouter un jeton, GitHub"))
                .accessibilityIdentifier("github-add")
        }
    }

    private func editor(_ github: GitHubModel) -> some View {
        VStack(alignment: .leading, spacing: HubSpace.s2) {
            // Pas de libelle visible au-dessus du champ : le texte d'invite le nomme.
            HubFormField {
                if github.tokenEntryHeld {
                    heldTokenField(github)
                } else {
                    // Champ securise : pas de bouton « afficher », correction automatique desactivee, valeur effacee apres envoi.
                    SecureField("Nouveau jeton d’accès", text: tokenInput)
                        .textFieldStyle(.roundedBorder)
                        .autocorrectionDisabled()
                        .focused($tokenFocused)
                        .hubFieldInvalid(!tokenFieldErrors.isEmpty)
                        .accessibilityLabel(Text("Nouveau jeton d’accès"))
                        .accessibilityHint(Text(verbatim: FieldErrorText.hint(
                            String(localized: "Collez le jeton complet. Il commence en général par « github_pat_ » ou « ghp_ »."),
                            errors: tokenFieldErrors)))
                        .accessibilityIdentifier("github-token-field")
                        .onSubmit { submit(github) }
                }
            } message: {
                HubFieldHelp(Text("Collez le jeton complet ; il commence en général par « github_pat_ » ou « ghp_ ». Ce préfixe est une aide, jamais une règle de blocage."))
            }
            if let failure = github.editFailure {
                failureMessage(failure, firstAdd: github.last4 == nil).accessibilityIdentifier("github-edit-failure")
            }
            HStack {
                Button("Annuler") { newToken = ""; Task { await github.cancelEditing() } }
                    .hubSecondary()
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("github-cancel-edit")
                Button("Enregistrer et tester") { submit(github) }
                    .hubPrimary()
                    // Champ retenu : la saisie conservee n'est pas visible, elle ne doit pas pouvoir partir.
                    .disabled(github.tokenEntryHeld || newToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("github-save")
            }
        }
        // Seulement apres un geste de l'utilisateur, jamais a la simple apparition. Une pose de focus faite avant que le champ soit
        // dans la fenetre est perdue sans que `tokenFocused` le dise : remise a zero, puis pose au tour suivant.
        .task(id: focusRequests) {
            guard focusRequests != servedFocusRequests, !github.tokenEntryHeld else { return }
            tokenFocused = false
            try? await Task.sleep(for: Self.focusDelay)
            guard !Task.isCancelled, !github.tokenEntryHeld else { return }
            tokenFocused = true
            servedFocusRequests = focusRequests
        }
        // Un refus est deja annonce par `GitHubModel` : seule l'erreur de champ qu'il n'annonce pas l'est ici.
        .announcesFieldError(github.editFailure == .malformedToken ? tokenFieldErrors : [],
                             shown: github.editFailure == .malformedToken ? reportedTokenErrors : [], attempt: tokenMark.attempts)
    }

    /// Place du champ apres une redirection : un bouton a l'allure du champ, AUCUNE saisie de texte. Ni `tokenFocused`, ni un
    /// reaffichage, ni le premier repondeur par defaut d'AppKit ne peuvent donc envoyer au jeton une frappe destinee ailleurs.
    /// Une saisie deja commencee est conservee (montree par des points, sans en reveler la longueur).
    private func heldTokenField(_ github: GitHubModel) -> some View {
        let shape = RoundedRectangle(cornerRadius: HubRadius.small, style: .continuous)
        return Button { openTokenEntry(github) } label: {
            Text(verbatim: newToken.isEmpty ? String(localized: "Cliquez pour saisir le jeton") : "••••••••")
                .hubFont(HubFont.callout)
                .foregroundStyle(HubColor.ink3)
                .frame(maxWidth: .infinity, minHeight: HubMetrics.minHitTarget, alignment: .leading)
                .padding(.horizontal, HubSpace.s2)
                .background(HubColor.fieldBackground, in: shape)
                .overlay { shape.strokeBorder(HubColor.fieldBorder) }
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .hubFieldInvalid(!tokenFieldErrors.isEmpty)
        .accessibilityLabel(Text("Nouveau jeton d’accès"))
        .accessibilityHint(Text(verbatim: FieldErrorText.hint(String(localized: "Activez pour saisir le jeton."), errors: tokenFieldErrors)))
        .accessibilityIdentifier("github-token-activate")
    }

    /// Geste explicite qui demande le champ du jeton. Apres une redirection, une activation par une TOUCHE (un bouton qui aurait le
    /// focus avec la navigation au clavier) presente le champ sans le focaliser : une frappe destinee ailleurs ne doit pas l'ouvrir
    /// puis le remplir.
    private func openTokenEntry(_ github: GitHubModel) {
        if !github.tokenEntryHeld || Self.focusesTokenField(after: NSApp.currentEvent?.type) {
            focusRequests += 1
        } else {
            servedFocusRequests = focusRequests
        }
        github.releaseTokenEntry()
        if github.state != .editing { Task { await github.beginEditing() } }
    }

    /// Pointeur ou technologie d'assistance : oui ; touche : non.
    static func focusesTokenField(after event: NSEvent.EventType?) -> Bool { event != .keyDown && event != .keyUp }

    private func testing(_ github: GitHubModel) -> some View {
        VStack(alignment: .leading, spacing: HubSpace.s2) {
            HStack(spacing: HubSpace.s2) {
                ProgressView().controlSize(.small)
                Text("Connexion à GitHub en cours… (10 s maximum)").hubFont(HubFont.callout)
            }
            .accessibilityElement(children: .combine)
            Button("Annuler le test") { github.cancelTest() }.hubSecondary().accessibilityIdentifier("github-cancel-test")
        }
    }

    private func stored(_ github: GitHubModel) -> some View {
        VStack(alignment: .leading, spacing: HubSpace.s2) {
            if let last4 = github.last4 {
                HStack(spacing: HubSpace.s2) {
                    Text("Jeton d’accès").hubFont(HubFont.callout.weight(.semibold)).foregroundStyle(HubColor.ink2)
                    HubMaskedValue(
                        masked: ProjectText.maskedToken(last4: last4),
                        spoken: Text(verbatim: ProjectText.maskedTokenAccessibilityLabel(last4: last4))
                    )
                    .accessibilityIdentifier("github-masked-token")
                }
            }
            statusMessage(github)
            HStack {
                let invalid = github.state == .invalid
                Button(github.state == .unverified ? "Réessayer le test" : "Tester la connexion") { github.test() }
                    .hubSecondary()
                    .accessibilityLabel(Text(github.state == .unverified ? "Réessayer le test, GitHub" : "Tester la connexion, GitHub"))
                    .accessibilityIdentifier("github-test")
                Button("Modifier le jeton…") { openTokenEntry(github) }
                    .hubProminence(invalid)
                    .accessibilityLabel(Text("Modifier le jeton, GitHub"))
                    .accessibilityIdentifier("github-edit")
                Spacer()
                HubDangerButton { confirmDeletion = true } label: { Text("Supprimer le jeton…") }
                    .accessibilityLabel(Text("Supprimer le jeton, GitHub"))
                    .accessibilityIdentifier("github-delete")
            }
        }
    }

    @ViewBuilder
    private func statusMessage(_ github: GitHubModel) -> some View {
        switch github.state {
        case .valid:
            if let date = github.testedAt {
                ResultBanner(content: .init(status: .success, message: String(localized: "Connexion réussie. Testée aujourd’hui à \(date.formatted(date: .omitted, time: .shortened)).")))
            }
            if github.showsWriteWarning {
                // Avertissement NON bloquant : une lecture seule suffit pour cloner. [Texte propose, absent de l'addendum.]
                ResultBanner(content: .init(status: .warning, message: String(localized: "Ce jeton semble donner des droits d’écriture. Pour cloner, la lecture seule suffit : un jeton en lecture seule limite les dégâts s’il fuit.")))
                    .accessibilityIdentifier("github-write-warning")
            }
        case .invalid:
            ResultBanner(content: .init(status: .error, message: String(localized: "Jeton refusé par GitHub. Il est peut-être expiré ou révoqué. Créez un nouveau jeton, puis modifiez-le ici.")))
        case .unverified:
            if let content = Self.unverifiedContent(for: github.unverifiedReason) {
                ResultBanner(content: content)
            } else {
                Text("Jeton enregistré. Testez la connexion pour le vérifier.").hubFont(HubFont.callout).foregroundStyle(HubColor.ink2)
            }
        default:
            EmptyView()
        }
    }

    /// `nil` : jeton jamais teste (simple phrase, sans bandeau).
    static func unverifiedContent(for reason: GitHubUnverifiedReason?) -> ResultContent? {
        switch reason {
        case .offline:
            .init(status: .neutral(symbol: "wifi.slash"), message: String(localized: "Impossible de tester : pas de connexion Internet."))
        case .timeout:
            .init(status: .neutral(symbol: "clock"), message: String(localized: "GitHub n’a pas répondu dans les 10 secondes. Réessayez."))
        case .unavailable:
            .init(status: .neutral(symbol: "exclamationmark.circle"),
                  message: String(localized: "Impossible de tester : GitHub est momentanément indisponible. Réessayez."))
        case .notTested, nil:
            nil
        }
    }

    @ViewBuilder
    private func failureMessage(_ outcome: GitHubTestOutcome, firstAdd: Bool) -> some View {
        if let content = Self.failureContent(for: outcome, firstAdd: firstAdd) {
            ResultBanner(content: content)
        }
    }

    static func failureContent(for outcome: GitHubTestOutcome, firstAdd: Bool) -> ResultContent? {
        switch outcome {
        case .rejected:
            .init(status: .error, message: firstAdd
                ? String(localized: "Jeton refusé par GitHub. Il n’a pas été enregistré. Vérifiez qu’il est complet et qu’il n’a pas expiré, puis corrigez-le.")
                : String(localized: "Jeton refusé par GitHub. Votre jeton actuel est conservé. Vérifiez que le nouveau est complet et qu’il n’a pas expiré, puis corrigez-le."))
        case .unreachable:
            .init(status: .neutral(symbol: "wifi.slash"), message: String(localized: "Impossible de tester : pas de connexion Internet."))
        case .timedOut:
            .init(status: .neutral(symbol: "clock"), message: String(localized: "GitHub n’a pas répondu dans les 10 secondes. Réessayez."))
        case .unavailable:
            .init(status: .neutral(symbol: "exclamationmark.circle"),
                  message: String(localized: "Impossible de tester : GitHub est momentanément indisponible. Réessayez."))
        case .malformedToken:
            .init(status: .error, message: String(localized: "Le jeton est vide ou mal formé."))
        case .storageFailed:
            .init(status: .error, message: String(localized: "Le Trousseau a refusé l’enregistrement du jeton."))
        case .valid, .busy, .cancelled:
            nil
        }
    }

    /// La saisie elle-meme est en cause (et non le reseau ou le Trousseau).
    static func isFieldError(_ outcome: GitHubTestOutcome) -> Bool {
        outcome == .rejected || outcome == .malformedToken
    }

    private func submit(_ github: GitHubModel) {
        let token = newToken
        // Champ retenu : rien ne part, y compris une touche Entree traitee avant que le champ ait quitte la fenetre.
        guard !github.tokenEntryHeld, !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        github.saveAndTest(token)
        newToken = ""        // la saisie ne reste pas dans l'etat de la vue : elle est transmise au service
        tokenMark.submitted()
        // Refus : le champ qui revient reprend le focus (la demande est abandonnee si une redirection survient entre-temps).
        focusRequests += 1
    }

    // MARK: Aide et confidentialite

    /// [CONTENU NON VERIFIE, A VERIFIER] Les intitules decrits (portee limitee, expiration, permission de contenu en lecture seule) sont
    /// repris de l'addendum, ecrits de memoire : a confirmer sur la page GitHub actuelle avant livraison (PJ-4).
    private var help: some View {
        DisclosureGroup(isExpanded: $helpExpanded) {
            VStack(alignment: .leading, spacing: HubSpace.s2) {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .firstTextBaseline, spacing: HubSpace.s2) {
                        Text("\(index + 1).").hubFont(HubFont.callout.tabular()).foregroundStyle(HubColor.ink3)
                        Text(step).hubFont(HubFont.callout).foregroundStyle(HubColor.ink).fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
                if let url = Self.tokenCreationURL {
                    Link("Créer un jeton sur GitHub", destination: url)
                        .hubLink()
                        .hubFont(HubFont.callout)
                        .accessibilityHint(Text("Ouvre la page de GitHub dans le navigateur"))
                        .accessibilityIdentifier("github-create-token")
                }
                Text("Le bouton ouvre la page de GitHub dans votre navigateur. Les intitulés exacts de la page GitHub peuvent changer : en cas de doute, suivez l’aide de GitHub.")
                    .hubFont(HubFont.caption.proportional()).foregroundStyle(HubColor.ink3).fixedSize(horizontal: false, vertical: true)
            }
            // Largeur de la carte : sans elle, la derniere precision reste sur une ligne et la fin de la phrase est perdue.
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, HubSpace.s2)
        } label: {
            Text("Comment créer un jeton").hubFont(HubFont.callout.weight(.medium)).foregroundStyle(HubColor.ink)
        }
        .accessibilityIdentifier("github-help")
    }

    private var steps: [String] {
        [
            String(localized: "Ouvrez les réglages de jetons d’accès personnels sur GitHub (bouton ci-dessous)."),
            String(localized: "Choisissez un jeton à portée limitée (« fine-grained ») et une date d’expiration."),
            String(localized: "Limitez l’accès aux seuls dépôts privés que vous voulez cloner."),
            String(localized: "Donnez la permission la plus basse : lecture seule du contenu des dépôts. N’accordez aucune permission d’écriture."),
            String(localized: "Copiez le jeton affiché une seule fois et collez-le dans « Modifier le jeton… »."),
        ]
    }

    private var privacyNote: some View {
        // PA-22 : la phrase sur les droits de l'utilisateur et le Trousseau est validee telle quelle ; exacte jusqu'a la mise en
        // place du trousseau « data protection » (PA-25, avant le lot 4b-2).
        HubBanner(
            .info,
            message: Text("Confidentialité. Le jeton sert uniquement à télécharger des dépôts depuis GitHub. Luina Harness ne l’affiche jamais, ne le copie nulle part et ne l’écrit pas dans ses journaux. Luina Harness n’envoie pas le contenu de vos dépôts aux modèles d’IA. Un agent lancé sur un projet (le CLI Claude Code) envoie, lui, à Anthropic ce qu’il lit. Un agent en autonomie complète agit avec vos droits et pourrait accéder à d’autres données de votre Mac, y compris au Trousseau où ce jeton est enregistré.")
        )
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("github-privacy")
    }
}

/// Badge d'etat : toujours icone + libelle.
struct GitHubStatusBadge: View {
    let state: GitHubModel.State

    private var content: (String, HubStatus) {
        switch state {
        case .notConfigured: (String(localized: "Non configuré"), .neutral(symbol: "circle.dashed"))
        case .editing: (String(localized: "Modification en cours"), .neutral(symbol: "pencil"))
        case .testing: (String(localized: "Test en cours…"), .running)
        case .valid: (String(localized: "Valide"), .success)
        case .invalid: (String(localized: "Invalide"), .error)
        case .unverified: (String(localized: "Non vérifié"), .neutral(symbol: "wifi.slash"))
        }
    }

    var body: some View {
        let (title, badge) = content
        HubStatusBadge(badge, label: Text(verbatim: title))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(String(localized: "Statut : \(title)"))
            .accessibilityIdentifier("github-status-badge")
    }
}
