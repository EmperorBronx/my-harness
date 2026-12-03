import SwiftUI
import HubCore
import HubDesign

/// Section « Modeles » d'un bloc fournisseur (addendum 18) : resume toujours visible, liste repliable, actions, filtre.
struct ModelsSectionView: View {
    @Environment(AppState.self) private var app
    let providerID: ProviderID
    @FocusState private var focusedRow: String?

    private var models: ModelsModel { app.models }
    private var entry: ProviderModels? { models.provider(providerID) }
    private var name: String { entry?.provider.displayName ?? providerID.rawValue }

    var body: some View {
        if let entry {
            let expanded = Binding(
                get: { _ = models.revision; return models.isExpanded(providerID) },
                set: { models.setExpanded(providerID, $0) }
            )
            DisclosureGroup(isExpanded: expanded) {
                VStack(alignment: .leading, spacing: HubSpace.s3) {
                    actions(entry)
                    status(entry)
                    list(entry)
                }
                .padding(.top, HubSpace.s2)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Modèles").hubFont(HubFont.headline).foregroundStyle(HubColor.ink)
                    // Chiffres de chasse egale pour les compteurs seuls.
                    Text(HubFont.tabularDigits(summary(entry), in: HubFont.caption.proportional()))
                        .hubFont(HubFont.caption.proportional()).foregroundStyle(HubColor.ink3)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("Modèles, \(name). \(summary(entry))"))
                .accessibilityIdentifier("models-summary-\(providerID.rawValue)")
            }
            .onChange(of: models.focusedRow) {
                if let row = models.focusedRow { focusedRow = row; models.clearFocus() }
            }
        }
    }

    // MARK: Resume

    private func summary(_ entry: ProviderModels) -> String {
        let total = entry.entries.count
        guard total > 0 else { return String(localized: "Aucun modèle") }
        var text = String(localized: "\(total) modèles")
        let manual = entry.manualCount
        let hidden = entry.hiddenCount
        if manual > 0 { text += " " + String(localized: "dont \(manual) ajouté manuellement") }
        if hidden > 0 { text += manual > 0 ? ", " + String(localized: "\(hidden) masqué") : " " + String(localized: "dont \(hidden) masqué") }
        return text
    }

    // MARK: Actions

    private func actions(_ entry: ProviderModels) -> some View {
        let refreshing = models.refreshing.contains(providerID)
        return HStack {
            Button {
                models.refresh(providerID)
            } label: {
                if refreshing {
                    HStack(spacing: HubSpace.s2) { ProgressView().controlSize(.small); Text("Actualisation…") }
                } else {
                    Text("Actualiser la liste")
                }
            }
            .hubSecondary()
            .disabled(refreshing || !entry.hasKey)
            .accessibilityLabel(Text("Actualiser la liste, \(name)"))
            .accessibilityIdentifier("refresh-models-\(providerID.rawValue)")
            Button("Ajouter un modèle…") { models.beginAdd(provider: providerID) }
                .hubSecondary()
                .accessibilityLabel(Text("Ajouter un modèle, \(name)"))
                .accessibilityIdentifier("add-model-\(providerID.rawValue)")
            Spacer()
        }
    }

    // MARK: Etat de la liste

    @ViewBuilder
    private func status(_ entry: ProviderModels) -> some View {
        if !entry.hasKey {
            Label("Ajoutez une clé pour récupérer la liste du fournisseur.", systemImage: "key")
                .hubFont(HubFont.caption.proportional()).foregroundStyle(HubColor.ink3)
        } else if entry.isFallback {
            ResultBanner(content: .init(status: .warning, message: String(localized: "Liste de secours : le fournisseur n’a pas répondu.")))
                .accessibilityIdentifier("models-fallback-\(providerID.rawValue)")
        } else if entry.isStale, let date = entry.fetchedAt {
            ResultBanner(content: .init(status: .warning, message: String(localized: "Liste non actualisée : \(causeText(entry.refreshFailure)). Dernière liste du \(date.formatted(date: .abbreviated, time: .shortened)).")))
                .accessibilityIdentifier("models-stale-\(providerID.rawValue)")
        } else if let date = entry.fetchedAt {
            Text(HubFont.tabularDigits(String(localized: "Liste actualisée le \(date.formatted(date: .abbreviated, time: .shortened))."), in: HubFont.caption.proportional()))
                .hubFont(HubFont.caption.proportional()).foregroundStyle(HubColor.ink3)
                .accessibilityIdentifier("models-fresh-\(providerID.rawValue)")
        }
    }

    private func causeText(_ failure: ChatFailureKind?) -> String {
        switch failure {
        case .network: String(localized: "pas de connexion Internet")
        case .keyRejected, .keyMissing: String(localized: "clé refusée")
        case .keyNotScopedToWorkspace: String(localized: "clé sans espace de travail")
        case .rateLimited, .quota: String(localized: "limite atteinte")
        default: String(localized: "fournisseur indisponible")
        }
    }

    // MARK: Liste

    /// Liste paresseuse au-dela de 40 lignes seulement : en dessous, une pile simple (arbre d'accessibilite complet).
    @ViewBuilder
    private func rowStack(_ rows: [ManagedModel], _ entry: ProviderModels) -> some View {
        if rows.count > 40 {
            LazyVStack(alignment: .leading, spacing: 0) { rowContent(rows, entry) }
        } else {
            VStack(alignment: .leading, spacing: 0) { rowContent(rows, entry) }
        }
    }

    @ViewBuilder
    private func rowContent(_ rows: [ManagedModel], _ entry: ProviderModels) -> some View {
        ForEach(rows) { model in
            ModelRowView(model: model, provider: entry, focus: $focusedRow)
            if model.id != rows.last?.id { Rectangle().fill(HubColor.separator).frame(height: 1) }
        }
    }

    @ViewBuilder
    private func list(_ entry: ProviderModels) -> some View {
        let filter = models.filters[providerID] ?? ""
        let rows = entry.entries.filter { filter.isEmpty || $0.displayName.localizedCaseInsensitiveContains(filter) || $0.modelID.localizedCaseInsensitiveContains(filter) }
        if models.showsSkeleton.contains(providerID) && entry.entries.isEmpty {
            HubSkeleton(rows: 3, isFlush: true)
                .accessibilityHidden(true)
        } else {
            if entry.entries.count >= 8 {
                TextField("Filtrer les modèles", text: Binding(get: { filter }, set: { models.filters[providerID] = $0 }))
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("filter-models-\(providerID.rawValue)")
            }
            if entry.entries.isEmpty {
                Text("Aucun modèle. Ajoutez-en un manuellement ou actualisez la liste.")
                    .hubFont(HubFont.caption.proportional()).foregroundStyle(HubColor.ink3)
            } else if rows.isEmpty {
                Text("Aucun modèle ne correspond au filtre.").hubFont(HubFont.caption.proportional()).foregroundStyle(HubColor.ink3)
            }
            rowStack(rows, entry)
                .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("Modèles \(name)"))
            .accessibilityIdentifier("models-list-\(providerID.rawValue)")
        }
    }
}

/// Ligne de modele : nom, identifiant, etiquettes (texte + icone), interrupteur « Afficher dans le selecteur », menu « … » (modeles manuels).
struct ModelRowView: View {
    @Environment(AppState.self) private var app
    let model: ManagedModel
    let provider: ProviderModels
    var focus: FocusState<String?>.Binding

    private var providerName: String { provider.provider.displayName }
    private var hasTags: Bool { model.isManual || model.isHidden || model.isRejected || !provider.hasKey }

    var body: some View {
        let models = app.models
        HStack(alignment: .top, spacing: HubMetrics.rowColumnSpacing) {
            // Le nom passe a la ligne : il n'est jamais tronque (R-T2).
            HubListRow(title: model.displayName, in: .flush, wrapsTitle: true) {
                EmptyView()
            } content: {
                if model.displayName != model.modelID {
                    Text(verbatim: model.modelID).hubFont(HubFont.rowPath).foregroundStyle(HubColor.ink3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if hasTags {
                    // Etiquettes masquees a VoiceOver : leur information est portee par le libelle de la ligne.
                    HubFlowLayout(spacing: HubMetrics.rowFooterSpacing) {
                        if model.isManual { HubTag(Text("Ajouté manuellement"), tone: .manual) }
                        if model.isHidden { HubTag(Text("Masqué"), tone: .neutral, systemImage: "eye.slash") }
                        if model.isRejected { HubTag(Text("Rejeté par \(providerName) au dernier envoi"), tone: .warning) }
                        if !provider.hasKey { HubTag(Text("Non proposé dans le Chat : aucune clé"), tone: .neutral, systemImage: "key") }
                    }
                    .padding(.top, HubMetrics.rowFooterTopPadding)
                }
            }
            .textSelection(.enabled)
            HStack(spacing: HubMetrics.rowColumnSpacing) {
                Toggle(isOn: Binding(get: { !model.isHidden }, set: { models.setHidden(model, hidden: !$0) })) {
                    Text("Afficher dans le sélecteur")
                }
                .toggleStyle(.switch)
                .labelsHidden()
                .controlSize(.small)
                .help("Afficher dans le sélecteur")
                .accessibilityLabel(Text("Afficher dans le sélecteur, \(model.displayName)"))
                .accessibilityIdentifier("toggle-\(model.modelID)")
                // Zone reservee pour l'alignement meme sans menu.
                Group {
                    if model.isManual {
                        Menu {
                            Button("Modifier le modèle…") { models.beginEdit(model) }
                            Button("Supprimer le modèle…", role: .destructive) { models.requestDeletion(model) }
                        } label: {
                            HubIconLabel(Text("Actions pour \(model.displayName)"), systemImage: "ellipsis.circle")
                        }
                        // `.borderlessButton` ignore le cadre de l'etiquette : forme de bouton pour la cible de 28 pt (E6).
                        .menuStyle(.button)
                        .buttonStyle(.hubIcon(size: HubMetrics.minHitTarget))
                        .menuIndicator(.hidden)
                        .fixedSize()
                        .help("Actions pour \(model.displayName)")
                        .accessibilityIdentifier("menu-\(model.modelID)")
                    } else {
                        Color.clear
                    }
                }
                .frame(width: HubMetrics.minHitTarget, height: HubMetrics.minHitTarget)
            }
            .padding(.top, HubSpace.s1)
        }
        .contentShape(Rectangle())
        .focusable()
        .focused(focus, equals: model.id)
        // ↩ modifie, ⌘⌫ supprime : seulement quand la ligne elle-meme a le focus (jamais dans un champ de texte).
        .onKeyPress(.return) {
            guard model.isManual else { return .ignored }
            models.beginEdit(model)
            return .handled
        }
        .onKeyPress(.delete, phases: .down) { press in
            guard model.isManual, press.modifiers.contains(.command) else { return .ignored }
            models.requestDeletion(model)
            return .handled
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(rowLabel))
        .accessibilityAction(named: Text("Modifier le modèle")) { if model.isManual { models.beginEdit(model) } }
        .accessibilityAction(named: Text("Supprimer le modèle")) { if model.isManual { models.requestDeletion(model) } }
        .accessibilityIdentifier("model-row-\(model.modelID)")
    }

    /// « {nom}, {identifiant si different}, ajoute manuellement, masque, rejete au dernier envoi » : segments absents omis.
    private var rowLabel: String {
        var parts = [model.displayName]
        if model.displayName != model.modelID { parts.append(model.modelID) }
        if model.isManual { parts.append(String(localized: "ajouté manuellement")) }
        if model.isHidden { parts.append(String(localized: "masqué")) }
        if model.isRejected { parts.append(String(localized: "rejeté au dernier envoi")) }
        return parts.joined(separator: ", ")
    }
}
