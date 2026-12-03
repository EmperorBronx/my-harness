import SwiftUI
import HubDesign

/// Confirmation destructive : feuille modale dont le bouton par defaut est Annuler (SPEC 4 `ConfirmAlert`).
/// Une feuille plutot que `.alert` : sur macOS, `.alert` fait de « Supprimer » le bouton par defaut (Entree) ;
/// ici Entree = Annuler et Echap ferme la feuille. Presentation : `HubConfirmDialog` (charte C30).
struct ConfirmSheet: View {
    @Environment(\.dismiss) private var dismiss
    @FocusState private var cancelFocused: Bool
    let title: String
    let message: String
    let confirmTitle: LocalizedStringKey
    /// Libelle du bouton par defaut (Annuler, ou « Continuer le clonage » a la fermeture de l'app).
    var cancelTitle: LocalizedStringKey = "Annuler"
    let onConfirm: () -> Void

    var body: some View {
        HubConfirmDialog(title: title, message: message) {
            Button {
                dismiss()
            } label: {
                Text(cancelTitle).frame(maxWidth: .infinity)
            }
            .hubPrimary()
            .keyboardShortcut(.defaultAction)
            .focused($cancelFocused)
            .accessibilityIdentifier("confirm-cancel")
            HubDangerButton {
                onConfirm()
                dismiss()
            } label: {
                Text(confirmTitle).frame(maxWidth: .infinity)
            }
            .accessibilityIdentifier("confirm-delete")
        }
        .controlSize(.large)
        .defaultFocus($cancelFocused, true)
        .background(HubColor.contentBackground)
    }
}
