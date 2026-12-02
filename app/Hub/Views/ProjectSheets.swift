import SwiftUI
import HubCore
import HubShared
import HubDesign

/// Message de champ en erreur : icone + texte (jamais la couleur seule), lie au champ pour VoiceOver.
private struct FieldError: View {
    let message: String
    var body: some View {
        Label { Text(verbatim: message).fixedSize(horizontal: false, vertical: true) } icon: { Image(systemName: "xmark.octagon") }
            .font(.caption)
            .foregroundStyle(Theme.err)
            .accessibilityElement(children: .combine)
    }
}

// MARK: - Cloner un depot (maquette 25)

struct CloneSheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.openSettings) private var openSettings
    @FocusState private var focus: Field?
    private enum Field { case url, name }

    var body: some View {
        @Bindable var projects = app.projects
        VStack(alignment: .leading, spacing: 14) {
            Text("Cloner un dépôt").font(.title2.weight(.semibold)).foregroundStyle(Theme.ink).accessibilityAddTraits(.isHeader)
            switch projects.service {
            case .commandLineToolsMissing:
                // Variante H : la feuille est remplacee par l'etat ; « Cloner » n'est pas propose.
                ServiceStateCard(status: .commandLineToolsMissing)
                HStack { Spacer(); Button("Annuler") { projects.closeCloneSheet() }.keyboardShortcut(.cancelAction) }
            case .available:
                form(projects)
            case .some(let status):
                ServiceStateCard(status: status)
                HStack { Spacer(); Button("Annuler") { projects.closeCloneSheet() }.keyboardShortcut(.cancelAction) }
            case .none:
                ProgressView().controlSize(.small)
            }
        }
        .padding(24)
        .frame(width: 520)
        .background(Theme.contentBackground)
        .hubTint()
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
        Text("Luina Harness télécharge une copie du dépôt GitHub dans un dossier de ce Mac. Luina Harness n’envoie pas le contenu du dépôt aux modèles d’IA. Si vous lancez ensuite un agent, le CLI Claude Code enverra à Anthropic ce qu’il lit.")
            .font(.callout).foregroundStyle(Theme.ink2).fixedSize(horizontal: false, vertical: true)

        VStack(alignment: .leading, spacing: 4) {
            Text("Adresse du dépôt").font(.callout.weight(.medium)).foregroundStyle(Theme.ink)
            TextField("https://github.com/propriétaire/dépôt", text: $projects.form.urlText)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .focused($focus, equals: .url)
                .accessibilityLabel(Text("Adresse du dépôt"))
                .accessibilityIdentifier("clone-url")
            if case .invalid(let message) = validation, !projects.form.urlText.isEmpty {
                FieldError(message: message).accessibilityIdentifier("clone-url-error")
            } else if projects.form.submitAttempted, case .empty = validation {
                FieldError(message: String(localized: "Cette adresse de dépôt n’est pas valide. Exemple : https://github.com/propriétaire/dépôt"))
            } else {
                Text("Adresse de la forme https://github.com/propriétaire/dépôt (avec ou sans .git).").font(.caption).foregroundStyle(Theme.ink3)
            }
            if case .duplicate(let existing, let isFolder)? = projects.form.startProblem {
                FieldError(message: isFolder
                    ? String(localized: "Ce dossier est déjà un projet : « \(existing.name) ».")
                    : String(localized: "Ce dépôt est déjà dans vos projets sous le nom « \(existing.name) »."))
                Button("Ouvrir le projet « \(existing.name) »") { projects.openExisting(existing) }
                    .accessibilityIdentifier("clone-open-existing")
            }
        }

        VStack(alignment: .leading, spacing: 4) {
            Text("Dossier de destination").font(.callout.weight(.medium)).foregroundStyle(Theme.ink)
            HStack {
                Text(verbatim: projects.form.parentLabel ?? String(localized: "Aucun dossier choisi"))
                    .font(.callout)
                    .foregroundStyle(projects.form.parentLabel == nil ? Theme.ink3 : Theme.ink)
                    .lineLimit(1).truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 8).padding(.vertical, 5)
                    .background(Theme.fieldMuted, in: RoundedRectangle(cornerRadius: Theme.Radius.small))
                    .help(projects.form.parentPath ?? "")
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("Dossier de destination, \(projects.form.parentLabel ?? String(localized: "aucun dossier choisi"))"))
                Button("Choisir…") { Task { await projects.chooseDestination() } }
                    .accessibilityLabel(Text("Choisir un dossier de destination"))
                    .accessibilityIdentifier("clone-choose-destination")
            }
            if let label = projects.form.parentLabel, case .valid(let repository) = validation {
                Text("Le dépôt sera copié dans « \(label)/\(repository.name) ».").font(.caption).foregroundStyle(Theme.ink3)
            }
            if case .destination(let message)? = projects.form.startProblem { FieldError(message: message) }
        }

        VStack(alignment: .leading, spacing: 4) {
            Text("Nom du projet").font(.callout.weight(.medium)).foregroundStyle(Theme.ink)
            TextField(projects.form.effectiveName.isEmpty ? String(localized: "Nom du dépôt") : projects.form.effectiveName,
                      text: Binding(
                        get: { projects.form.nameEdited ? projects.form.name : projects.form.effectiveName },
                        set: { projects.form.name = $0; projects.form.nameEdited = true; projects.form.nameProblem = nil }))
                .textFieldStyle(.roundedBorder)
                .focused($focus, equals: .name)
                .accessibilityLabel(Text("Nom du projet"))
                .accessibilityIdentifier("clone-name")
            if let problem = projects.form.nameValidation ?? projects.form.nameProblem {
                FieldError(message: problem)
            } else {
                Text("1 à 60 caractères. Par défaut, le nom du dépôt. Le dossier garde le nom du dépôt.").font(.caption).foregroundStyle(Theme.ink3)
            }
        }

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
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("clone-cancel")
            Button("Cloner") { projects.submitClone() }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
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
                    Text("Compte GitHub : configuré.").hubFont(HubFont.caption.weight(.semibold).proportional()).foregroundStyle(Theme.ink2)
                } else {
                    HStack(spacing: 6) {
                        Text("Aucun compte GitHub configuré.").hubFont(HubFont.caption.weight(.semibold).proportional()).foregroundStyle(Theme.ink2)
                        Button { app.settingsTab = .github; openSettings() } label: {
                            // Lien : `accentText` pose sur le libelle (le style `.link` ignore `tint`).
                            Text("Ouvrir Réglages > GitHub").foregroundStyle(Theme.accentText)
                        }
                        .buttonStyle(.link)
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
        VStack(alignment: .leading, spacing: 14) {
            switch projects.addState {
            case .ready(let inspection)?:
                Text("Ajouter un dossier existant").font(.title2.weight(.semibold)).foregroundStyle(Theme.ink).accessibilityAddTraits(.isHeader)
                Text("Luina Harness retient l’emplacement de ce dossier. Aucun fichier n’est copié, déplacé ou modifié.")
                    .font(.callout).foregroundStyle(Theme.ink2).fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Dossier").font(.callout.weight(.medium)).foregroundStyle(Theme.ink)
                    Text(verbatim: inspection.label)
                        .font(.callout)
                        .padding(.horizontal, 8).padding(.vertical, 5)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.fieldMuted, in: RoundedRectangle(cornerRadius: Theme.Radius.small))
                        .help(inspection.path)
                        .accessibilityLabel(Text("Dossier, \(inspection.label)"))
                    Text("Dépôt d’origine détecté : github.com/\(inspection.repository.owner)/\(inspection.repository.name).")
                        .font(.caption).foregroundStyle(Theme.ink3)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Nom du projet").font(.callout.weight(.medium)).foregroundStyle(Theme.ink)
                    TextField("Nom du projet", text: $projects.addName)
                        .textFieldStyle(.roundedBorder)
                        .focused($nameFocused)
                        .onSubmit { projects.confirmAddFolder() }
                        .accessibilityIdentifier("add-name")
                    if let problem = projects.addNameProblem { FieldError(message: problem) }
                    else { Text("1 à 60 caractères. Le dossier sur le disque n’est pas renommé.").font(.caption).foregroundStyle(Theme.ink3) }
                }
                HStack {
                    Spacer()
                    Button("Annuler") { projects.closeAddSheet() }.keyboardShortcut(.cancelAction)
                    Button("Ajouter le projet") { projects.confirmAddFolder() }
                        .keyboardShortcut(.defaultAction)
                        .buttonStyle(.borderedProminent)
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
                    Button("Annuler") { projects.closeAddSheet() }.keyboardShortcut(.cancelAction)
                    if let existing = refusal.existing {
                        Button("Ouvrir le projet « \(existing.name) »") { projects.openExisting(existing) }
                            .keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent)
                    } else if !refusal.isServiceProblem {
                        Button("Choisir un autre dossier…") { Task { await projects.chooseAnotherFolderForAdd() } }
                            .keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent)
                            .accessibilityIdentifier("add-choose-another")
                    }
                }
                .controlSize(.large)
            case nil:
                ProgressView().controlSize(.small)
            }
        }
        .padding(24)
        .frame(width: 480)
        .background(Theme.contentBackground)
        .hubTint()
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
        VStack(alignment: .leading, spacing: 12) {
            Text("Rattacher à un projet").font(.title3.weight(.semibold)).foregroundStyle(Theme.ink).accessibilityAddTraits(.isHeader)
            TextField("Rechercher dans les projets", text: $query)
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("picker-search")
            List(selection: $chosen) {
                ForEach(filtered) { summary in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(verbatim: summary.project.name).font(.headline)
                        Text(verbatim: summary.project.folderLabel).font(.caption).foregroundStyle(Theme.ink3)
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
                Button("Annuler") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Rattacher") {
                    if let id = chosen, let summary = ready.first(where: { $0.id == id }) { projects.attach(conversation: conversationID, to: summary) }
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
                .disabled(chosen == nil)
            }
        }
        .padding(24)
        .frame(width: 420)
        .background(Theme.contentBackground)
        .hubTint()
        .accessibilityAddTraits(.isModal)
    }
}

// MARK: - Bandeau « pret » et confirmation de fermeture

/// Bandeau flottant en bas de la fenetre (couche fonctionnelle, verre) : reste jusqu'a fermeture ou ouverture, ne prend jamais le focus.
struct ReadyToastView: View {
    @Environment(AppState.self) private var app
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        if let toast = app.projects.readyToast {
            let shape = RoundedRectangle(cornerRadius: Theme.Radius.capsule)
            HStack(spacing: 12) {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.ok).accessibilityHidden(true)
                Text("« \(toast.name) » est prêt.").font(.callout.weight(.medium)).foregroundStyle(Theme.ink)
                Button("Ouvrir le projet") { app.projects.openReadyProject() }       // remplissage plein : jamais de verre sur verre
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("toast-open")
                Button { app.projects.dismissToast() } label: {
                    Image(systemName: "xmark").foregroundStyle(Theme.ink2).frame(width: 24, height: 24).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Fermer")
                .help("Fermer")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .modifier(ToastSurface(reduceTransparency: reduceTransparency, highContrast: contrast == .increased, shape: shape))
            .padding(.bottom, 18)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("\(toast.name) est prêt"))
            .accessibilityAddTraits(.updatesFrequently)
            .accessibilityIdentifier("ready-toast")
        }
    }
}

private struct ToastSurface: ViewModifier {
    let reduceTransparency: Bool
    let highContrast: Bool
    let shape: RoundedRectangle

    func body(content: Content) -> some View {
        if reduceTransparency {
            content.background(Theme.glassOpaqueStrong, in: shape).overlay(shape.strokeBorder(Theme.fieldBorder))
        } else {
            content.glassEffect(.regular, in: shape).overlay(shape.strokeBorder(highContrast ? Theme.fieldBorder : Theme.glassStroke))
        }
    }
}
