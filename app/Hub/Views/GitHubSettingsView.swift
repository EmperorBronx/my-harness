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
        .hubTint()
    }
}

/// Reglages > GitHub (maquette 30) : une carte, six etats. Le jeton va au Trousseau par `GitHubAccount` ; l'interface ne connait que les
/// 4 derniers caracteres. Champ securise sans bouton « afficher » ; la valeur saisie est effacee des l'envoi.
struct GitHubSettingsView: View {
    @Environment(AppState.self) private var app
    @State private var newToken = ""
    @State private var confirmDeletion = false
    @State private var helpExpanded = false
    @FocusState private var tokenFocused: Bool

    /// [A VERIFIER] Page de creation d'un jeton « a granularite fine » sur GitHub, ecrite de memoire (addendum PJ-4, point ouvert).
    private static let tokenCreationURL = URL(string: "https://github.com/settings/personal-access-tokens/new")

    var body: some View {
        let github = app.github
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Label("GitHub", systemImage: "chevron.left.forwardslash.chevron.right")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                Text("Un compte GitHub n’est nécessaire que pour cloner des dépôts privés. Les dépôts publics se clonent sans compte. Le jeton est enregistré dans le Trousseau de ce Mac ; Luina Harness ne l’affiche jamais en entier et ne l’envoie qu’à GitHub.")
                    .font(.callout).foregroundStyle(Theme.ink2).fixedSize(horizontal: false, vertical: true)
                card(github)
                privacyNote
            }
            .padding(20)
        }
        .frame(width: 640)
        .frame(minHeight: 420, idealHeight: 620, maxHeight: 820)
        .background(Theme.listBackground)
        .hubTint()
        .task { await github.load() }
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
            HStack(spacing: 10) {
                HubAvatar(Text("G"), fill: Theme.ink2)
                Text("GitHub").hubFont(HubFont.title3).foregroundStyle(Theme.ink)
                Spacer()
                GitHubStatusBadge(state: github.state)
            }
            switch github.state {
            case .notConfigured: notConfigured(github)
            case .editing: editor(github)
            case .testing: testing(github)
            case .valid, .invalid, .unverified: stored(github)
            }
            Rectangle().fill(Theme.separator).frame(height: 1)
            help
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("GitHub"))
        .accessibilityIdentifier("github-card")
    }

    private func notConfigured(_ github: GitHubModel) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Aucun jeton enregistré. Ajoutez un jeton pour cloner des dépôts privés. Les dépôts publics n’en ont pas besoin.")
                .font(.callout).foregroundStyle(Theme.ink2)
            Button("Ajouter un jeton…") { Task { await github.beginEditing() } }
                .accessibilityLabel(Text("Ajouter un jeton, GitHub"))
                .accessibilityIdentifier("github-add")
        }
    }

    private func editor(_ github: GitHubModel) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            // Champ securise : pas de bouton « afficher », correction automatique desactivee, valeur effacee apres envoi.
            SecureField("Nouveau jeton d’accès", text: $newToken)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .focused($tokenFocused)
                .accessibilityLabel(Text("Nouveau jeton d’accès"))
                .accessibilityHint(Text("Collez le jeton complet. Il commence en général par « github_pat_ » ou « ghp_ »."))
                .accessibilityIdentifier("github-token-field")
                .onSubmit { submit(github) }
            Text("Collez le jeton complet ; il commence en général par « github_pat_ » ou « ghp_ ». Ce préfixe est une aide, jamais une règle de blocage.")
                .font(.caption).foregroundStyle(Theme.ink3).fixedSize(horizontal: false, vertical: true)
            if let failure = github.editFailure {
                failureMessage(failure, firstAdd: github.last4 == nil).accessibilityIdentifier("github-edit-failure")
            }
            HStack {
                Button("Annuler") { newToken = ""; Task { await github.cancelEditing() } }
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("github-cancel-edit")
                Button("Enregistrer et tester") { submit(github) }
                    .buttonStyle(.borderedProminent)
                    .disabled(newToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("github-save")
            }
        }
        .onAppear { tokenFocused = true }
    }

    private func testing(_ github: GitHubModel) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Connexion à GitHub en cours… (10 s maximum)").font(.callout)
            }
            .accessibilityElement(children: .combine)
            Button("Annuler le test") { github.cancelTest() }.accessibilityIdentifier("github-cancel-test")
        }
    }

    private func stored(_ github: GitHubModel) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if let last4 = github.last4 {
                HStack {
                    Text("Jeton d’accès").font(.callout).foregroundStyle(Theme.ink2)
                    Text(verbatim: ProjectText.maskedToken(last4: last4))
                        .font(.system(.callout, design: .monospaced))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(Theme.fieldMuted, in: RoundedRectangle(cornerRadius: Theme.Radius.small))
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(verbatim: ProjectText.maskedTokenAccessibilityLabel(last4: last4)))
                        .accessibilityIdentifier("github-masked-token")
                }
            }
            statusMessage(github)
            HStack {
                let invalid = github.state == .invalid
                Button(github.state == .unverified ? "Réessayer le test" : "Tester la connexion") { github.test() }
                    .accessibilityLabel(Text(github.state == .unverified ? "Réessayer le test, GitHub" : "Tester la connexion, GitHub"))
                    .accessibilityIdentifier("github-test")
                Button("Modifier le jeton…") { Task { await github.beginEditing() } }
                    .prominent(invalid)
                    .accessibilityLabel(Text("Modifier le jeton, GitHub"))
                    .accessibilityIdentifier("github-edit")
                Spacer()
                Button("Supprimer le jeton…", role: .destructive) { confirmDeletion = true }
                    .foregroundStyle(Theme.err)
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
                Label("Connexion réussie. Testée aujourd’hui à \(date.formatted(date: .omitted, time: .shortened)).", systemImage: "checkmark.circle.fill").resultLine(.ok)
            }
            if github.showsWriteWarning {
                // Avertissement NON bloquant : une lecture seule suffit pour cloner. [Texte propose, absent de l'addendum.]
                Label("Ce jeton semble donner des droits d’écriture. Pour cloner, la lecture seule suffit : un jeton en lecture seule limite les dégâts s’il fuit.", systemImage: "exclamationmark.triangle")
                    .resultLine(.warn).accessibilityIdentifier("github-write-warning")
            }
        case .invalid:
            Label("Jeton refusé par GitHub. Il est peut-être expiré ou révoqué. Créez un nouveau jeton, puis modifiez-le ici.", systemImage: "xmark.octagon").resultLine(.err)
        case .unverified:
            switch github.unverifiedReason {
            case .offline: Label("Impossible de tester : pas de connexion Internet.", systemImage: "wifi.slash").resultLine(.neutral)
            case .timeout: Label("GitHub n’a pas répondu dans les 10 secondes. Réessayez.", systemImage: "clock").resultLine(.neutral)
            case .unavailable: Label("Impossible de tester : GitHub est momentanément indisponible. Réessayez.", systemImage: "exclamationmark.circle").resultLine(.neutral)
            case .notTested, nil: Text("Jeton enregistré. Testez la connexion pour le vérifier.").font(.callout).foregroundStyle(Theme.ink2)
            }
        default:
            EmptyView()
        }
    }

    @ViewBuilder
    private func failureMessage(_ outcome: GitHubTestOutcome, firstAdd: Bool) -> some View {
        switch outcome {
        case .rejected:
            if firstAdd {
                Label("Jeton refusé par GitHub. Il n’a pas été enregistré. Vérifiez qu’il est complet et qu’il n’a pas expiré, puis corrigez-le.", systemImage: "xmark.octagon").resultLine(.err)
            } else {
                Label("Jeton refusé par GitHub. Votre jeton actuel est conservé. Vérifiez que le nouveau est complet et qu’il n’a pas expiré, puis corrigez-le.", systemImage: "xmark.octagon").resultLine(.err)
            }
        case .unreachable:
            Label("Impossible de tester : pas de connexion Internet.", systemImage: "wifi.slash").resultLine(.neutral)
        case .timedOut:
            Label("GitHub n’a pas répondu dans les 10 secondes. Réessayez.", systemImage: "clock").resultLine(.neutral)
        case .unavailable:
            Label("Impossible de tester : GitHub est momentanément indisponible. Réessayez.", systemImage: "exclamationmark.circle").resultLine(.neutral)
        case .malformedToken:
            Label("Le jeton est vide ou mal formé.", systemImage: "xmark.octagon").resultLine(.err)
        case .storageFailed:
            Label("Le Trousseau a refusé l’enregistrement du jeton.", systemImage: "xmark.octagon").resultLine(.err)
        case .valid, .busy, .cancelled:
            EmptyView()
        }
    }

    private func submit(_ github: GitHubModel) {
        let token = newToken
        guard !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        github.saveAndTest(token)
        newToken = ""        // la saisie ne reste pas dans l'etat de la vue : elle est transmise au service
    }

    // MARK: Aide et confidentialite

    /// [CONTENU NON VERIFIE, A VERIFIER] Les intitules decrits (portee limitee, expiration, permission de contenu en lecture seule) sont
    /// repris de l'addendum, ecrits de memoire : a confirmer sur la page GitHub actuelle avant livraison (PJ-4).
    private var help: some View {
        DisclosureGroup(isExpanded: $helpExpanded) {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(index + 1).").font(.callout.monospacedDigit()).foregroundStyle(Theme.ink3)
                        Text(step).font(.callout).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
                if let url = Self.tokenCreationURL {
                    Link("Créer un jeton sur GitHub", destination: url)
                        .accessibilityHint(Text("Ouvre la page de GitHub dans le navigateur"))
                        .accessibilityIdentifier("github-create-token")
                }
                Text("Le bouton ouvre la page de GitHub dans votre navigateur. Les intitulés exacts de la page GitHub peuvent changer : en cas de doute, suivez l’aide de GitHub.")
                    .font(.caption).foregroundStyle(Theme.ink3).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 6)
        } label: {
            Text("Comment créer un jeton").font(.callout.weight(.medium)).foregroundStyle(Theme.ink)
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
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "info.circle").foregroundStyle(Theme.ink3).accessibilityHidden(true)
            // PA-22 : la phrase sur les droits de l'utilisateur et le Trousseau est validee telle quelle ; exacte jusqu'a la mise en
            // place du trousseau « data protection » (PA-25, avant le lot 4b-2).
            Text("Confidentialité. Le jeton sert uniquement à télécharger des dépôts depuis GitHub. Luina Harness ne l’affiche jamais, ne le copie nulle part et ne l’écrit pas dans ses journaux. Luina Harness n’envoie pas le contenu de vos dépôts aux modèles d’IA. Un agent lancé sur un projet (le CLI Claude Code) envoie, lui, à Anthropic ce qu’il lit. Un agent en autonomie complète agit avec vos droits et pourrait accéder à d’autres données de votre Mac, y compris au Trousseau où ce jeton est enregistré.")
                .font(.caption).foregroundStyle(Theme.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.fieldMuted, in: RoundedRectangle(cornerRadius: Theme.Radius.medium))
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
