import SwiftUI

/// Confirmation destructive : feuille modale dont le bouton par defaut est Annuler (SPEC 4 `ConfirmAlert`).
/// Une feuille plutot que `.alert` : sur macOS, `.alert` fait de « Supprimer » le bouton par defaut (Entree) ;
/// ici Entree = Annuler et Echap ferme la feuille.
struct ConfirmSheet: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let message: String
    let confirmTitle: LocalizedStringKey
    /// Libelle du bouton par defaut (Annuler, ou « Continuer le clonage » a la fermeture de l'app).
    var cancelTitle: LocalizedStringKey = "Annuler"
    let onConfirm: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 30))
                .foregroundStyle(Theme.err)
                .frame(width: 56, height: 56)
                .background(Theme.errBackground, in: Circle())
                .accessibilityHidden(true)
            Text(title).font(.headline).foregroundStyle(Theme.ink).multilineTextAlignment(.center)
            Text(message)
                .font(.callout)
                .foregroundStyle(Theme.ink2)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Button(cancelTitle) { dismiss() }
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("confirm-cancel")
                Button(confirmTitle, role: .destructive) {
                    onConfirm()
                    dismiss()
                }
                .accessibilityIdentifier("confirm-delete")
            }
            .controlSize(.large)
        }
        .padding(24)
        .frame(width: 380)
        .background(Theme.contentBackground)
        .hubTint()
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }
}
