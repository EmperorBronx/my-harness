---
name: using-messageui-in-swift
description: Guides the use of the native MessageUI framework in Swift 6 and SwiftUI—MFMailComposeViewController and MFMessageComposeViewController wrapped in UIViewControllerRepresentable, canSendMail/canSendText checks, delegates, and alternatives (ShareLink, mailto URLs). Use when a feature lets the user compose an email or SMS from the app on iOS 17+.
---

# Utiliser MessageUI en Swift 6

## Objectif principal
Fournir à `developer-swift` l'ouverture de l'éditeur système d'e-mail/SMS pré-rempli, en SwiftUI et Swift 6 strict. L'utilisateur garde le contrôle de l'envoi : l'app ne peut ni envoyer en silence ni lire le message.

## Déclencheurs
- « Contacter le support » avec un e-mail pré-rempli (sujet, destinataire, informations de diagnostic).
- Inviter un contact par SMS.
- Choix entre MessageUI, `ShareLink` (partage système) et URL `mailto:`.

## Données d'entrée
- **Obligatoire :** destinataires, sujet, corps, pièces jointes éventuelles.
- **Optionnel :** iOS minimal (défaut : 17).

## Disponibilité
- `import MessageUI` ; `MFMailComposeViewController` **iOS 3.0**, `MFMessageComposeViewController` **iOS 4.0**, `canSendMail()` (iOS 3.0), `canSendText()` (iOS 4.0), délégués `mailComposeDelegate`/`messageComposeDelegate` (confirmés).
- Aucune permission, aucune clé `Info.plist`, aucune capacité Xcode. Nécessite un compte Mail configuré / un appareil capable de SMS (pas l'iPad sans iMessage ni le simulateur pour les SMS).

## Instructions de fonctionnement
- **Vérifier avant :** `MFMailComposeViewController.canSendMail()` et `MFMessageComposeViewController.canSendText()` ; sinon proposer `ShareLink`, copie, ou une URL `mailto:` via `openURL` (comportement de repli à valider).
- **Intégration SwiftUI :** `UIViewControllerRepresentable` qui crée le contrôleur (`setToRecipients`, `setSubject`, `setMessageBody` : noms à vérifier ; `recipients`, `body` pour SMS) ; le `Coordinator` implémente le délégué (résultat d'envoi : envoyé, annulé, échec) et ferme la présentation (`Binding<Bool>`).
- **Présentation :** `.sheet(isPresented:)`.
- **Swift 6 :** contrôleurs et délégués sont `@MainActor` (UI) ; le coordinateur est `@MainActor` ; le résultat est converti en un `enum` `Sendable` transmis à l'appelant.
- **Accessibilité :** libellé explicite du bouton (« Écrire au support »), gestion du retour (message de confirmation lisible), Dynamic Type.
- **Confidentialité :** n'insérer dans le corps que des informations de diagnostic **non sensibles** et expliquées à l'utilisateur ; jamais de jeton ni de mot de passe ; l'utilisateur voit et peut modifier le contenu.

## Déroulé
1. Tester `canSend…` ; choisir le repli.
2. Construire le contrôleur depuis des valeurs reçues du serveur/configuration.
3. Gérer le résultat et fermer la feuille.
4. Tester sur appareil avec et sans compte Mail.

## Format de sortie
Représentable SwiftUI + repli `ShareLink`/`mailto`.

## Règles de qualité
- Adresse de support, modèles de message et règles d'envoi viennent de la configuration/du serveur, pas codés en dur ni dupliqués ; aucun secret en dur.
- Si un brouillon est nécessaire, le garder en cache local avant ouverture.
- Textes dans `Localizable.xcstrings`. Swift 6 strict, aucune API inventée.

## Gestion des exceptions
- **Aucun compte Mail / SMS non disponible :** repli explicite, ne pas afficher un écran vide.
- **Simulateur :** SMS indisponibles ; Mail limité.
- **Dépréciations :** aucune confirmée dans les pages lues ; pour le partage de contenu, `ShareLink` (SwiftUI) est généralement préférable (à vérifier).

## Exemples pratiques (non compilés)
```swift
import SwiftUI
import MessageUI

struct MailComposer: UIViewControllerRepresentable {
    let recipient: String
    let subject: String
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let controller = MFMailComposeViewController()
        controller.mailComposeDelegate = context.coordinator
        controller.setToRecipients([recipient])
        controller.setSubject(subject)
        return controller
    }
    func updateUIViewController(_ controller: MFMailComposeViewController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(dismiss: { dismiss() }) }

    final class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
        let dismiss: () -> Void
        init(dismiss: @escaping () -> Void) { self.dismiss = dismiss }
        func mailComposeController(_ controller: MFMailComposeViewController,
                                   didFinishWith result: MFMailComposeResult, error: Error?) { dismiss() }
    }
}
```
Isolation du coordinateur sous Swift 6 : à valider à la compilation.

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/messageui (+ `/mfmailcomposeviewcontroller`, `/mfmailcomposeviewcontroller/cansendmail()`, `/mfmailcomposeviewcontrollerdelegate`, `/mfmessagecomposeviewcontroller`, `/mfmessagecomposeviewcontroller/cansendtext()`, `/mfmessagecomposeviewcontrollerdelegate`)
- Référence : iOS 17 cible, doc iOS 26 ; Xcode non vérifié.
