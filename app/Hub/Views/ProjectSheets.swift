import SwiftUI
import HubCore
import HubShared
import HubDesign

/// Erreurs des champs de la feuille « Cloner un depot », telles qu'elles sont affichees sous chacun d'eux. Presentation seule : les
/// causes viennent du cœur et de `CloneForm`. Aucun message ne recopie la saisie.
enum CloneFieldErrors {
    /// Adresse refusee, ou envoi sans adresse.
    static func address(_ form: CloneForm) -> String? {
        if case .invalid(let message) = form.urlValidation, !form.urlText.isEmpty { return message }
        if form.submitAttempted, case .empty = form.urlValidation {
            return String(localized: "Cette adresse de dépôt n’est pas valide. Exemple : https://github.com/propriétaire/dépôt")
        }
        return nil
    }

    /// Depot ou dossier deja present dans les projets.
    static func duplicate(_ form: CloneForm) -> String? {
        guard case .duplicate(let existing, let isFolder)? = form.startProblem else { return nil }
        return isFolder
            ? String(localized: "Ce dossier est déjà un projet : « \(existing.name) ».")
            : String(localized: "Ce dépôt est déjà dans vos projets sous le nom « \(existing.name) ».")
    }

    /// Pause de frappe apres laquelle une adresse refusee met le champ en erreur.
    static let typingPause = Duration.seconds(1)

    /// Messages qui mettent le champ d'adresse en erreur (contour, indice, annonce). La validation est non bloquante a la frappe
    /// (addendum Projets) : il faut un envoi ou une pause. Le doublon vient d'un envoi et tombe des que l'adresse change. Les
    /// messages AFFICHES, eux, restent `address` et `duplicate`.
    static func addressMarks(_ form: CloneForm, pausedRevision: Int?) -> [String] {
        let submitted = form.submittedURLRevision == form.urlRevision
        var marks: [String] = []
        if let message = address(form), submitted || pausedRevision == form.urlRevision { marks.append(message) }
        if let message = duplicate(form), submitted { marks.append(message) }
        return marks
    }

    static func destination(_ form: CloneForm) -> String? {
        if case .destination(let message)? = form.startProblem { return message }
        return nil
    }

    static func name(_ form: CloneForm) -> String? { form.nameValidation ?? form.nameProblem }
}

// MARK: - Cloner un depot (maquette 25)

struct CloneSheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.openSettings) private var openSettings
    @FocusState private var focus: Field?
    private enum Field { case url, name }
    /// Adresse (par sa revision, jamais par une copie) restee inchangee le temps d'une pause.
    @State private var pausedURLRevision: Int?

    var body: some View {
        @Bindable var projects = app.projects
        VStack(alignment: .leading, spacing: HubSpace.s3) {
            Text("Cloner un dépôt").hubFont(HubFont.title2).foregroundStyle(HubColor.ink).accessibilityAddTraits(.isHeader)
            switch projects.service {
            case .commandLineToolsMissing:
                // Variante H : la feuille est remplacee par l'etat ; « Cloner » n'est pas propose.
                ServiceStateCard(status: .commandLineToolsMissing)
                HStack { Spacer(); Button("Annuler") { projects.closeCloneSheet() }.hubSecondary().keyboardShortcut(.cancelAction) }
            case .available:
                form(projects)
            case .some(let status):
                ServiceStateCard(status: status)
                HStack { Spacer(); Button("Annuler") { projects.closeCloneSheet() }.hubSecondary().keyboardShortcut(.cancelAction) }
            case .none:
                ProgressView().controlSize(.small)
            }
        }
        .padding(HubSpace.s6)
        .frame(width: 520)
        .background(HubColor.contentBackground)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityLabel(Text("Cloner un dépôt"))
        .task { focus = .url }       // focus initial : adresse (jamais de collage automatique du presse-papiers)
        .onChange(of: projects.urlFocusTick) { focus = .url }
    }

    @ViewBuilder
    private func form(_ projects: ProjectsModel) -> some View {
        @Bindable var projects = projects
        let validation = projects.form.urlValidation
        let addressError = CloneFieldErrors.address(projects.form)
        let duplicateError = CloneFieldErrors.duplicate(projects.form)
        let shownAddressErrors = [addressError, duplicateError].compactMap { $0 }
        let addressErrors = CloneFieldErrors.addressMarks(projects.form, pausedRevision: pausedURLRevision)
        let destinationErrors = [CloneFieldErrors.destination(projects.form)].compactMap { $0 }
        let nameErrors = [CloneFieldErrors.name(projects.form)].compactMap { $0 }
        Text("Luina Harness télécharge une copie du dépôt GitHub dans un dossier de ce Mac. Luina Harness n’envoie pas le contenu du dépôt aux modèles d’IA. Si vous lancez ensuite un agent, le CLI Claude Code enverra à Anthropic ce qu’il lit.")
            .hubFont(HubFont.callout).foregroundStyle(HubColor.ink2).fixedSize(horizontal: false, vertical: true)

        HubFormField(Text("Adresse du dépôt")) {
            TextField("https://github.com/propriétaire/dépôt", text: $projects.form.urlText)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .focused($focus, equals: .url)
                .hubFieldInvalid(!addressErrors.isEmpty)
                .accessibilityLabel(Text("Adresse du dépôt"))
                .accessibilityHint(Text(verbatim: FieldErrorText.hint(errors: addressErrors)))
                .accessibilityIdentifier("clone-url")
        } message: {
            if let addressError {
                if case .invalid = validation {
                    HubFieldError(Text(verbatim: addressError)).accessibilityIdentifier("clone-url-error")
                } else {
                    HubFieldError(Text(verbatim: addressError))
                }
            } else {
                HubFieldHelp(Text("Adresse de la forme https://github.com/propriétaire/dépôt (avec ou sans .git)."))
            }
            if let duplicateError, case .duplicate(let existing, _)? = projects.form.startProblem {
                HubFieldError(Text(verbatim: duplicateError))
                Button("Ouvrir le projet « \(existing.name) »") { projects.openExisting(existing) }
                    .hubSecondary()
                    .accessibilityIdentifier("clone-open-existing")
            }
        }
        .task(id: projects.form.urlRevision) {
            let revision = projects.form.urlRevision
            try? await Task.sleep(for: CloneFieldErrors.typingPause)
            if !Task.isCancelled { pausedURLRevision = revision }
        }
        .announcesFieldError(addressErrors, shown: shownAddressErrors, attempt: projects.form.submitCount)

        HubFormField(Text("Dossier de destination")) {
            HStack(spacing: HubSpace.s2) {
                Text(verbatim: projects.form.parentLabel ?? String(localized: "Aucun dossier choisi"))
                    .hubFont(projects.form.parentLabel == nil ? HubFont.callout : HubFont.rowPath)
                    .foregroundStyle(projects.form.parentLabel == nil ? HubColor.ink3 : HubColor.ink)
                    .lineLimit(1).truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .hubValueSurface()
                    .hubFieldInvalid(!destinationErrors.isEmpty)
                    .help(projects.form.parentPath ?? "")
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("Dossier de destination, \(projects.form.parentLabel ?? String(localized: "aucun dossier choisi"))"))
                    .accessibilityHint(Text(verbatim: FieldErrorText.hint(errors: destinationErrors)))
                Button("Choisir…") { Task { await projects.chooseDestination() } }
                    .hubSecondary()
                    .accessibilityLabel(Text("Choisir un dossier de destination"))
                    .accessibilityIdentifier("clone-choose-destination")
            }
        } message: {
            if let label = projects.form.parentLabel, case .valid(let repository) = validation {
                HubFieldHelp(Text("Le dépôt sera copié dans « \(label)/\(repository.name) »."))
            }
            ForEach(destinationErrors, id: \.self) { HubFieldError(Text(verbatim: $0)) }
        }
        .announcesFieldError(destinationErrors)

        HubFormField(Text("Nom du projet")) {
            TextField(projects.form.effectiveName.isEmpty ? String(localized: "Nom du dépôt") : projects.form.effectiveName,
                      text: Binding(
                        get: { projects.form.nameEdited ? projects.form.name : projects.form.effectiveName },
                        set: { projects.form.name = $0; projects.form.nameEdited = true; projects.form.nameProblem = nil }))
                .textFieldStyle(.roundedBorder)
                .focused($focus, equals: .name)
                .hubFieldInvalid(!nameErrors.isEmpty)
                .accessibilityLabel(Text("Nom du projet"))
                .accessibilityHint(Text(verbatim: FieldErrorText.hint(errors: nameErrors)))
                .accessibilityIdentifier("clone-name")
        } message: {
            if let problem = CloneFieldErrors.name(projects.form) {
                HubFieldError(Text(verbatim: problem))
            } else {
                HubFieldHelp(Text("1 à 60 caractères. Par défaut, le nom du dépôt. Le dossier garde le nom du dépôt."))
            }
        }
        // Le message contient la longueur du nom : annonce a l'apparition de l'erreur, pas a chaque frappe.
        .announcesFieldError(nameErrors, policy: .appearance)

        accessNote(projects)

        if projects.form.startProblem == .token {
            ProblemCardView(content: CloneProblemMessages.content(for: .tokenUnavailable, context: .init(repository: "", folderName: "", parentLabel: "", hasAccount: true))) { action in
                if action == .openGitHubSettings { app.settingsTab = .github; openSettings() }
            }
        }
        if projects.form.startProblem == .service {
            ServiceStateCard(status: projects.service ?? .unreachable)
        }

        HStack {
            Spacer()
            Button("Annuler") { projects.closeCloneSheet() }
                .hubSecondary()
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("clone-cancel")
            Button("Cloner") { projects.submitClone() }
                .keyboardShortcut(.defaultAction)
                .hubPrimary()
                .disabled(projects.form.isStarting)        // double clic : une seule action
                .accessibilityIdentifier("clone-submit")
        }
        .controlSize(.large)
    }

    private func accessNote(_ projects: ProjectsModel) -> some View {
        HubBanner(
            .info,
            message: Text("Accès GitHub. Un dépôt public se clone sans compte. Un dépôt privé demande un compte GitHub configuré dans Réglages > GitHub."),
            detail: {
                if projects.hasGitHubAccount {
                    Text("Compte GitHub : configuré.").hubFont(HubFont.caption.weight(.semibold).proportional()).foregroundStyle(HubColor.ink2)
                } else {
                    HStack(spacing: HubSpace.s2) {
                        Text("Aucun compte GitHub configuré.").hubFont(HubFont.caption.weight(.semibold).proportional()).foregroundStyle(HubColor.ink2)
                        Button { app.settingsTab = .github; openSettings() } label: {
                            // `accentText` pose aussi sur le libelle : le style `.link` ignore `tint`.
                            Text("Ouvrir Réglages > GitHub").foregroundStyle(HubColor.accentText)
                        }
                        .hubLink()
                        .hubFont(HubFont.caption.proportional())
                    }
                }
            },
            actions: { EmptyView() }
        )
        .accessibilityElement(children: .contain)
    }
}

// MARK: - Ajouter un dossier existant (maquette 25 E et F)

struct AddFolderSheet: View {
    @Environment(AppState.self) private var app
    @FocusState private var nameFocused: Bool

    var body: some View {
        @Bindable var projects = app.projects
        let nameErrors = projects.addNameFieldErrors
        VStack(alignment: .leading, spacing: HubSpace.s3) {
            switch projects.addState {
            case .ready(let inspection)?:
                Text("Ajouter un dossier existant").hubFont(HubFont.title2).foregroundStyle(HubColor.ink).accessibilityAddTraits(.isHeader)
                Text("Luina Harness retient l’emplacement de ce dossier. Aucun fichier n’est copié, déplacé ou modifié.")
                    .hubFont(HubFont.callout).foregroundStyle(HubColor.ink2).fixedSize(horizontal: false, vertical: true)
                HubFormField(Text("Dossier")) {
                    Text(verbatim: inspection.label)
                        .hubFont(HubFont.rowPath)
                        .foregroundStyle(HubColor.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .hubValueSurface()
                        .help(inspection.path)
                        .accessibilityLabel(Text("Dossier, \(inspection.label)"))
                } message: {
                    HubFieldHelp(Text("Dépôt d’origine détecté : github.com/\(inspection.repository.owner)/\(inspection.repository.name)."))
                }
                HubFormField(Text("Nom du projet")) {
                    TextField("Nom du projet", text: $projects.addName)
                        .textFieldStyle(.roundedBorder)
                        .focused($nameFocused)
                        .onSubmit { projects.confirmAddFolder() }
                        .hubFieldInvalid(!nameErrors.isEmpty)
                        .accessibilityHint(Text(verbatim: FieldErrorText.hint(errors: nameErrors)))
                        .accessibilityIdentifier("add-name")
                } message: {
                    if let problem = projects.addNameProblem { HubFieldError(Text(verbatim: problem)) }
                    else { HubFieldHelp(Text("1 à 60 caractères. Le dossier sur le disque n’est pas renommé.")) }
                }
                .announcesFieldError(nameErrors, shown: [projects.addNameProblem].compactMap { $0 },
                                     attempt: projects.addNameReports, policy: .appearance)
                HStack {
                    Spacer()
                    Button("Annuler") { projects.closeAddSheet() }.hubSecondary().keyboardShortcut(.cancelAction)
                    Button("Ajouter le projet") { projects.confirmAddFolder() }
                        .keyboardShortcut(.defaultAction)
                        .hubPrimary()
                        .disabled(projects.isAdding)
                        .accessibilityIdentifier("add-submit")
                }
                .controlSize(.large)
            case .refused(let refusal)?:
                HubBanner(.error, title: Text(refusal.title), message: Text(refusal.message))
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("add-refused")
                HStack {
                    Spacer()
                    Button("Annuler") { projects.closeAddSheet() }.hubSecondary().keyboardShortcut(.cancelAction)
                    if let existing = refusal.existing {
                        Button("Ouvrir le projet « \(existing.name) »") { projects.openExisting(existing) }
                            .keyboardShortcut(.defaultAction).hubPrimary()
                    } else if !refusal.isServiceProblem {
                        Button("Choisir un autre dossier…") { Task { await projects.chooseAnotherFolderForAdd() } }
                            .keyboardShortcut(.defaultAction).hubPrimary()
                            .accessibilityIdentifier("add-choose-another")
                    }
                }
                .controlSize(.large)
            case nil:
                ProgressView().controlSize(.small)
            }
        }
        .padding(HubSpace.s6)
        .frame(width: 480)
        .background(HubColor.contentBackground)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .task { nameFocused = true }
    }
}

// MARK: - Rattacher a un projet (maquette 31 E) : feuille avec recherche

struct ProjectPickerSheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    let conversationID: UUID
    @State private var query = ""
    @State private var chosen: UUID?

    var body: some View {
        let projects = app.projects
        let ready = projects.allProjects.filter { $0.project.cloneState == .ready }
        let filtered = query.trimmingCharacters(in: .whitespaces).isEmpty ? ready : ready.filter {
            $0.project.name.localizedStandardContains(query) || $0.project.repoKey.localizedStandardContains(query)
        }
        VStack(alignment: .leading, spacing: HubSpace.s3) {
            Text("Rattacher à un projet").hubFont(HubFont.title2).foregroundStyle(HubColor.ink).accessibilityAddTraits(.isHeader)
            TextField("Rechercher dans les projets", text: $query)
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("picker-search")
            List(selection: $chosen) {
                ForEach(filtered) { summary in
                    VStack(alignment: .leading, spacing: HubMetrics.rowSpacing) {
                        Text(verbatim: summary.project.name).hubFont(HubFont.headline).hubRowForeground(HubColor.ink)
                        // `onAccent` plein sous la selection systeme (E20).
                        Text(verbatim: summary.project.folderLabel).hubFont(HubFont.rowPath).hubRowForeground(HubColor.ink3)
                    }
                    .tag(summary.id)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(verbatim: "\(summary.project.name), \(summary.project.folderLabel)"))
                }
            }
            .frame(height: 220)
            .accessibilityLabel(Text("Liste des projets"))
            HStack {
                Spacer()
                Button("Annuler") { dismiss() }.hubSecondary().keyboardShortcut(.cancelAction)
                Button("Rattacher") {
                    if let id = chosen, let summary = ready.first(where: { $0.id == id }) { projects.attach(conversation: conversationID, to: summary) }
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .hubPrimary()
                .disabled(chosen == nil)
            }
        }
        .padding(HubSpace.s6)
        .frame(width: 420)
        .background(HubColor.contentBackground)
        .accessibilityAddTraits(.isModal)
    }
}

// MARK: - Bandeau « pret » et confirmation de fermeture

/// Bandeau flottant en bas de la fenetre (`HubToast`, couche fonctionnelle) : reste jusqu'a fermeture ou ouverture, ne prend jamais
/// le focus, apparait et disparait en fondu.
struct ReadyToastView: View {
    @Environment(AppState.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if let toast = app.projects.readyToast {
                HubToast(
                    title: Text("« \(toast.name) » est prêt."),
                    closeLabel: Text("Fermer"),
                    onClose: { app.projects.dismissToast() }
                ) {
                    Button("Ouvrir le projet") { app.projects.openReadyProject() }       // remplissage plein : jamais de verre sur verre
                        .hubPrimary()
                        .accessibilityIdentifier("toast-open")
                }
                .padding(.horizontal, HubSpace.s4)
                .padding(.bottom, HubSpace.s4)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(Text("\(toast.name) est prêt"))
                .accessibilityAddTraits(.updatesFrequently)
                .accessibilityIdentifier("ready-toast")
                .transition(.opacity)
            }
        }
        // Fondu seul : conserve sous « Reduire les animations » (opacite, aucun deplacement).
        .animation(HubMotion.animation(HubMotion.easeOut(), reduceMotion: reduceMotion, fadeWhenReduced: true),
                   value: app.projects.readyToast)
    }
}
