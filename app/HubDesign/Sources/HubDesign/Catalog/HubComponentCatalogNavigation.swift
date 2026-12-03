#if DEBUG
import SwiftUI

// Planche de la coque et des listes. Memes regles que `HubComponentCatalog.swift` : outil de developpement, absent des builds
// Release, echantillons `verbatim` jamais presentes a l'utilisateur.

private let longName = "outil-de-migration-des-donnees-clients-version-longue-pour-une-organisation-au-nom-interminable"

private struct CatalogNavigationSection<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: HubSpace.s2) {
            HubSectionLabel(Text(verbatim: title))
            content
        }
        .padding(HubSpace.s4)
        .frame(width: 300, alignment: .leading)
        .background(HubColor.listBackground)
    }
}

/// Boutons icone, en-tete, recherche, barre latérale, lignes, rail, squelette et bandeau flottant.
public struct HubComponentCatalogNavigation: View {
    public init() {}

    public var body: some View {
        VStack(spacing: 0) {
            header
            search
            sidebar
            rows
            rail
            floating
        }
    }

    private var header: some View {
        CatalogNavigationSection(title: "En-tête et boutons icône") {
            HubPaneHeader(Text(verbatim: "Conversations")) {
                HubIconButton(systemImage: "sidebar.left", label: Text(verbatim: "Réduire")) {}
                HubIconButton(systemImage: "square.and.pencil", label: Text(verbatim: "Nouvelle"), role: .primary) {}
                HubIconButton(systemImage: "plus", label: Text(verbatim: "Ajouter"), role: .primary) {}.disabled(true)
            }
        }
    }

    private var search: some View {
        CatalogNavigationSection(title: "Recherche") {
            field("Rechercher…", focused: false, text: "")
            field("Rechercher…", focused: true, text: "migration")
            field("Aucun élément", focused: false, text: "").opacity(0.6)
        }
    }

    private func field(_ prompt: String, focused: Bool, text: String) -> some View {
        HubSearchField(isFocused: focused, showsClear: !text.isEmpty, clearLabel: Text(verbatim: "Effacer"), onClear: {}) {
            TextField(text: .constant(text), prompt: Text(verbatim: prompt)) { Text(verbatim: prompt) }
        }
    }

    private var sidebar: some View {
        CatalogNavigationSection(title: "Barre latérale") {
            HubSidebarRow(Text(verbatim: "Chat"), systemImage: "bubble.left.and.bubble.right", icon: .section, isSelected: true)
                .padding(.horizontal, HubMetrics.sidebarRowPadding)
                .padding(.vertical, HubMetrics.sidebarNativeInsetVertical)
                .background { HubSelectionBackground(.sidebar, isSelected: true).padding(.horizontal, -HubMetrics.sidebarSelectionInset) }
            HubSidebarRow(Text(verbatim: "Mails"), systemImage: "envelope", icon: .upcoming) {
                HubTag(Text(verbatim: "Bientôt"), tone: .upcoming)
            }
            .padding(.horizontal, HubMetrics.sidebarRowPadding)
            Button(action: {}) { HubSidebarRow(Text(verbatim: "Réglages…"), systemImage: "gearshape", icon: .action) }
                .buttonStyle(.hubSidebar)
        }
    }

    private var rows: some View {
        CatalogNavigationSection(title: "Lignes") {
            row(longName, selected: true, prominent: false)
            row("atelier-web", selected: true, prominent: true)
            HubListRow(title: "carnet-recettes", in: .standalone) {
                HStack(spacing: HubSpace.s1) {
                    Image(systemName: "exclamationmark.triangle")
                    Text(verbatim: "Dossier introuvable")
                }
                .hubFont(HubFont.caption.weight(.semibold))
                .hubRowForeground(HubColor.warn)
            } content: {
                Text(verbatim: "~/Documents/une/très/longue/arborescence/carnet-recettes")
                    .hubFont(HubFont.rowPath)
                    .hubRowForeground(HubColor.ink2)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(HubFont.tabularDigits("mon-compte/carnet-recettes · 12 conversations", in: HubFont.caption))
                    .hubFont(HubFont.caption.proportional())
                    .hubRowForeground(HubColor.ink3)
                    .lineLimit(1)
            }
            HubListFooter { Text(verbatim: "128 conversations") }
        }
    }

    private func row(_ title: String, selected: Bool, prominent: Bool) -> some View {
        HubListRow(title: title, in: .standalone) {
            Text(verbatim: "14:32").hubFont(HubFont.caption).hubRowForeground(HubColor.ink3)
        } content: {
            Text(verbatim: "Voici un plan en trois temps : inventaire, double lecture, bascule par lots.")
                .hubFont(HubFont.callout)
                .hubRowForeground(HubColor.ink2)
                .lineLimit(2)
        }
        .background {
            if prominent {
                RoundedRectangle(cornerRadius: HubRadius.medium, style: .continuous).fill(HubColor.accent)
            }
            HubSelectionBackground(.row, isSelected: selected).padding(.horizontal, -HubMetrics.listSelectionInset)
        }
        .environment(\.backgroundProminence, prominent ? .increased : .standard)
    }

    private var rail: some View {
        CatalogNavigationSection(title: "Rail") {
            HStack(spacing: 0) {
                HubRailPill(initial: Text(verbatim: "A"), isSelected: false) {}
                HubRailPill(initial: Text(verbatim: "R"), isSelected: true, indicator: .running) {}
                HubRailPill(initial: Text(verbatim: "E"), isSelected: false, indicator: .error) {}
                HubRailPill(initial: Text(verbatim: "L"), isSelected: false, indicator: .warning) {}
                HubRailPill(initial: Text(verbatim: "M"), isSelected: true, indicator: .warning) {}
            }
        }
    }

    private var floating: some View {
        CatalogNavigationSection(title: "Squelette et bandeau flottant") {
            HubSkeleton(rows: 2)
            HubToast(title: Text(verbatim: "« atelier-web » est prêt."), closeLabel: Text(verbatim: "Fermer"), onClose: {}) {
                Button(action: {}) { Text(verbatim: "Ouvrir") }.hubPrimary()
            }
            HubToast(title: Text(verbatim: "« \(longName) » est prêt."), detail: Text(verbatim: "Cloné dans ~/Developer"),
                     closeLabel: Text(verbatim: "Fermer"), onClose: {}) {
                Button(action: {}) { Text(verbatim: "Ouvrir") }.hubPrimary()
            }
        }
    }
}
#endif
