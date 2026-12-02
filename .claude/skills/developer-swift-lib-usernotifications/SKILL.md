---
name: using-usernotifications-in-swift
description: Guides the use of the native UserNotifications framework in Swift 6 and SwiftUI—authorization, local notifications (triggers), foreground presentation and tap handling via UNUserNotificationCenterDelegate, categories and actions, badge, interruption levels, and the APNs registration, entitlement and service extension for remote notifications. Use when a feature schedules local alerts, receives push notifications or handles notification taps on iOS 17+.
---

# Utiliser UserNotifications en Swift 6

## Objectif principal
Fournir à `developer-swift` les API UserNotifications confirmées par la documentation Apple pour demander l'autorisation, planifier des notifications locales, traiter les notifications reçues et préparer la réception de notifications push (APNs), en Swift 6 strict.

## Déclencheurs
- Rappel local (minuterie, date, lieu), badge d'icône, notification actionnable.
- Réception de push (jeton d'appareil, entitlement, extension de service), traitement du toucher sur une notification, navigation profonde.
- Demande d'autorisation, refus, autorisation provisoire, niveau d'interruption.

## Données d'entrée
- **Obligatoire :** type de notification (locale ou distante) et événement déclencheur.
- **Optionnel :** iOS minimal (défaut : 17), actions, contenu enrichi, besoin d'alerte critique ou « time sensitive ».

## Disponibilité
- `import UserNotifications` (framework iOS 10.0). `UNUserNotificationCenter`, `UNNotificationRequest`, triggers, `UNAuthorizationOptions` : iOS 10.0 ; `UNNotificationInterruptionLevel` : iOS 15.0 ; `setBadgeCount(_:)` : **iOS 16.0** (confirmé). Hypothèse iOS 17 : tout disponible.
- **Permission utilisateur :** `requestAuthorization(options:)` (invite système). Aucune clé `Info.plist` de texte d'usage (le texte de l'invite n'est pas personnalisable : à vérifier).
- **Push distant :** capacité Xcode *Push Notifications* (ajoute l'entitlement `aps-environment`) (confirmé) ; *Background Modes* > « Remote notifications » pour les push silencieux (à vérifier). Extension *Notification Service* (cible séparée, `mutable-content: 1`). Un serveur fournisseur envoyant via APNs est requis (hors app).
- Options d'autorisation : `.alert`, `.badge`, `.sound`, `.provisional`, `.criticalAlert`, `.carPlay`, `.providesAppNotificationSettings` ; `.timeSensitive` et `.announcement` sont **dépréciées** dans `UNAuthorizationOptions` (confirmé, remplaçant : à vérifier). L'alerte critique exige une autorisation spéciale d'Apple (à vérifier).

## Instructions de fonctionnement
- **Autorisation :** `try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])` au moment où l'utilisateur en comprend l'intérêt, jamais au lancement ; la première demande seule affiche l'invite. `.provisional` : livraison silencieuse dans le centre de notifications pour essai. État : `await center.notificationSettings()` → `authorizationStatus` (`UNAuthorizationStatus`), `alertSetting`, etc.
- **Planifier (local) :** `UNMutableNotificationContent` (`title`, `body`, `sound`, `badge`, `userInfo`, `categoryIdentifier`, `threadIdentifier`, `interruptionLevel`) + trigger (`UNTimeIntervalNotificationTrigger(timeInterval:repeats:)`, `UNCalendarNotificationTrigger`, `UNLocationNotificationTrigger`) → `UNNotificationRequest(identifier:content:trigger:)` → `try await center.add(request)`. Un identifiant stable permet de remplacer/annuler : `removePendingNotificationRequests(withIdentifiers:)`, `getPendingNotificationRequests`, `removeDeliveredNotifications(withIdentifiers:)`.
- **Délégué :** adopter `UNUserNotificationCenterDelegate`, l'assigner à `center.delegate` **avant** toute autre opération et dès le lancement. `userNotificationCenter(_:willPresent:)` async → `UNNotificationPresentationOptions` (`.banner`, `.list`, `.sound`, `.badge`) pour l'avant-plan (sans implémentation : rien n'est affiché) ; `userNotificationCenter(_:didReceive:)` pour le toucher/les actions (`actionIdentifier`, `userInfo`). Variantes `async` documentées (confirmé).
- **Actions :** `UNNotificationCategory`, `UNNotificationAction`, `UNTextInputNotificationAction`, `center.setNotificationCategories(_:)`.
- **Badge :** `try await center.setBadgeCount(n)` (iOS 16).
- **Push distant :** depuis l'app, appeler `UIApplication.shared.registerForRemoteNotifications()` (à chaque lancement) ; recevoir le jeton dans `application(_:didRegisterForRemoteNotificationsWithDeviceToken:)` (via `UIApplicationDelegateAdaptor`) et l'envoyer au serveur ; gérer `didFailToRegisterForRemoteNotificationsWithError`. Charge utile `aps` générée par le serveur ; authentification APNs par jeton côté serveur uniquement.
- **Extension de service :** `UNNotificationServiceExtension.didReceive(_:withContentHandler:)` et `serviceExtensionTimeWillExpire()` (temps limité).
- **Navigation profonde :** passer un identifiant (pas de données sensibles) dans `userInfo`, le mettre dans un état de routage `@MainActor` ; exécuter l'action métier côté serveur.
- **Swift 6 :** `UNUserNotificationCenter` est utilisable depuis tout thread (confirmé) ; le délégué (`NSObject`) : le déclarer `@MainActor` si on touche à l'UI, et préférer les méthodes `async` ; les closures de complétion sont `@Sendable` (confirmé). `Sendable` des types `UN*` non confirmé : extraire des valeurs simples (identifiant, `userInfo` décodé) avant de franchir un acteur.
- **Accessibilité :** titre et corps courts et informatifs (VoiceOver lit le contenu), actions avec libellés clairs, ne pas dépendre d'un son seul.
- **Confidentialité :** pas de donnée personnelle ni de secret dans la charge utile ou `userInfo` (visible sur l'écran verrouillé, transite par APNs) ; permettre à l'utilisateur de désactiver chaque catégorie dans l'app (voir `developer-swift-params`).

## Déroulé
1. Définir les catégories de notification, locales ou distantes, et le moment de la demande d'autorisation.
2. Installer le délégué au lancement ; déclarer capacités/entitlements.
3. Implémenter autorisation, planification/réception, routage au toucher.
4. Gérer refus (désactiver la fonction, lien vers les Réglages), mise à jour du jeton, suppression à la déconnexion.
5. Tester sur appareil (le push réel exige un appareil et un serveur ou la console de test APNs).

## Format de sortie
Code Swift 6 (service de notifications, délégué, routage) + capacités/entitlements à ajouter + points à valider dans Xcode.

## Règles de qualité
- **Cache local d'abord** : les notifications signalent, ne portent pas la donnée ; à l'ouverture, afficher le cache puis rafraîchir depuis le serveur (source de vérité) ; voir `developer-front-cache`.
- Tous les textes de notification locale dans `Localizable.xcstrings` (les push distants : localisation côté serveur ou `loc-key`, à vérifier).
- Aucune règle métier dupliquée côté client (quand et à qui notifier : serveur) ; le client n'invente pas d'événement.
- Aucun secret en clair (clé/jeton APNs uniquement côté serveur) ; Swift 6 strict ; aucune API non listée ici sans vérification.

## Gestion des exceptions
- **Refus :** `authorizationStatus == .denied` : ne pas redemander ; proposer d'ouvrir les Réglages.
- **Limites :** le système peut limiter le nombre de notifications locales en attente (valeur : à vérifier) ; la livraison n'est pas garantie (confirmé).
- **Simulateur vs appareil :** notifications locales testables au simulateur ; jeton APNs et push réels sur appareil.
- **Premier plan :** sans `willPresent`, rien ne s'affiche.
- **Dépréciations :** `UNAuthorizationOptions.timeSensitive` / `.announcement`.
- **Alternatives :** PushKit (VoIP/complications), `WidgetKit` pour des mises à jour visuelles, ActivityKit : hors périmètre ; tâches d'arrière-plan : voir `developer-swift-lib-backgroundtasks`.

## Exemples pratiques (non compilés)
```swift
import UserNotifications

struct ReminderService {
    func requestAuthorization() async throws -> Bool {
        try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
    }

    func schedule(id: String, title: String, body: String, in seconds: TimeInterval) async throws {
        let content = UNMutableNotificationContent()
        content.title = title            // texte localisé via String(localized:)
        content.body = body
        content.userInfo = ["itemID": id]
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        try await UNUserNotificationCenter.current()
            .add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}

@MainActor
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
// Assigner : UNUserNotificationCenter.current().delegate = delegate (au lancement).
// Conformité d'un délégué @MainActor aux méthodes nonisolated du protocole : à vérifier en Swift 6.
```

## Sources (consultées le 2026-11-28, via l'API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/usernotifications (et `/unusernotificationcenter`, `/unnotificationsettings`, `/asking-permission-to-use-notifications`, `/unnotificationcontent`, `/unnotificationrequest`, `/untimeintervalnotificationtrigger`, `/unusernotificationcenterdelegate`, `/unauthorizationoptions`, `/unnotificationserviceextension`, `/unnotificationinterruptionlevel`, `/unnotificationpresentationoptions`)
- https://developer.apple.com/documentation/usernotifications/registering-your-app-with-apns, `/setting-up-a-remote-notification-server`, `/handling-notifications-and-notification-related-actions`
- Méthodes précises : `/unusernotificationcenter/add(_:withcompletionhandler:)`, `/getnotificationsettings(completionhandler:)`, `/setbadgecount(_:withcompletionhandler:)`, `/usernotificationcenter(_:willpresent:withcompletionhandler:)`
- Non consultées (à vérifier) : alertes critiques/time sensitive, communication notifications, `UNLocationNotificationTrigger`, limites de planification, console de test APNs.
- Pages HTML rendues en JavaScript : non exploitables ; sessions WWDC non consultées ; Xcode non vérifié. Référence : iOS 17 (cible), doc avec API iOS 26.
