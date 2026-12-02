---
name: using-activitykit-in-swift
description: Guides the use of the native ActivityKit framework in Swift 6—Live Activities lifecycle (Activity.request, update, end), ActivityAttributes and ContentState, ActivityContent with stale dates, authorization, push tokens and ActivityKit push notifications (update, push-to-start, channels), 8-hour limit and Info.plist keys. Use when a feature shows live, time-sensitive state on the Lock Screen and Dynamic Island on iOS 17+.
---

# Utiliser ActivityKit (Live Activities) en Swift 6

## Objectif principal
Fournir à `developer-swift` le cycle de vie complet d'une Live Activity avec ActivityKit, en Swift 6 strict. L'interface d'une Live Activity est écrite avec WidgetKit/SwiftUI dans l'extension widget : voir `developer-swift-lib-widgetkit` (déjà couvert) ; cette skill couvre le **pilotage** (démarrer, mettre à jour, terminer, notifications push). Les données et règles métier viennent du serveur ; le client n'affiche que l'état reçu.

## Déclencheurs
- Suivi en direct (livraison, course, score, minuteur, entraînement) sur l'écran verrouillé et la Dynamic Island.
- Mise à jour distante d'une activité (APNs), démarrage à distance (push-to-start).
- Observation de l'état (active, terminée, obsolète) et de l'autorisation utilisateur.

## Données d'entrée
- **Obligatoire :** événement suivi, données statiques vs dynamiques, source des mises à jour (app ou serveur).
- **Optionnel :** iOS minimal (défaut : 17), besoin de mises à jour fréquentes, diffusion à grande échelle (channels).

## Disponibilité
- `import ActivityKit` ; framework **iOS 16.1** ; `Activity.request(attributes:content:pushType:)`, `update(_:)`, `end(_:dismissalPolicy:)`, `ActivityContent` : **iOS 16.2** (confirmé).
- Démarrage à distance (`pushToStartToken`) : doc indique qu'avant iOS/iPadOS 17.2 on ne peut pas démarrer par push mais seulement mettre à jour et terminer (confirmé : « 17.1 et antérieur »).
- **Info.plist :** `NSSupportsLiveActivities` (iOS 16.1) à `YES` ; `NSSupportsLiveActivitiesFrequentUpdates` (iOS 16.2) pour des mises à jour fréquentes (confirmé).
- **Capacité Xcode :** *Push Notifications* pour les mises à jour distantes ; on **n'utilise pas UserNotifications** pour enregistrer une Live Activity, mais ActivityKit pour obtenir le jeton (confirmé).
- Une extension widget (WidgetKit) est requise pour l'interface.

## Instructions de fonctionnement
- **Modèle :** type conforme à `ActivityAttributes` (données statiques) avec `ContentState: Codable & Hashable` (données dynamiques). Définir le type dans une cible partagée app + extension.
- **Autorisation :** `ActivityAuthorizationInfo().areActivitiesEnabled` (type confirmé) ; l'utilisateur peut désactiver les Live Activities : proposer une alternative (notification).
- **Démarrer :** `try Activity.request(attributes:content:pushType:)` avec `ActivityContent(state:staleDate:)` ; `pushType: .token` pour recevoir des mises à jour distantes, `nil` sinon. **Démarrage uniquement au premier plan**, sauf via App Intents ou push-to-start (confirmé). Erreur : `ActivityAuthorizationError`.
- **Mettre à jour / terminer :** `await activity.update(content)` ; `await activity.end(content, dismissalPolicy:)` (`ActivityUIDismissalPolicy`). Possible en arrière-plan (confirmé).
- **Observer :** `activity.activityStateUpdates` (`ActivityState` : active, terminée, rejetée, obsolète…), `contentUpdates`, `Activity<…>.activityUpdates` pour les activités en cours, `Activity<…>.activities`. Reprendre les activités existantes au lancement.
- **Push :** `activity.pushTokenUpdates` (séquence asynchrone) : le jeton n'est pas disponible immédiatement et **peut changer** ; envoyer chaque nouveau jeton au serveur et invalider l'ancien (confirmé). `Activity<…>.pushToStartTokenUpdates` pour démarrer à distance. Channels (diffusion) : API de gestion de channels APNs (`pushType` channel : détails à vérifier).
- **Charge APNs :** en-têtes et JSON des notifications ActivityKit documentés dans « Starting and updating Live Activities with ActivityKit push notifications » (page partiellement lue : `apns-push-type`/`topic` à vérifier avec le serveur).
- **Contraintes :** durée active **8 heures** maximum ; ensuite fin automatique, retrait de la Dynamic Island, maintien possible sur l'écran verrouillé (confirmé). Une Live Activity **ne peut pas accéder au réseau ni à la localisation** (confirmé) ; images ≤ taille de présentation sinon démarrage possible en échec (confirmé). Supporter toutes les présentations (verrouillé, compacte, minimale, étendue).
- **Swift 6 :** `Activity` et `ContentState` sont `Sendable` si le contenu l'est ; garder `ContentState` en valeurs simples. Les boucles `for await` sur `pushTokenUpdates` tournent dans une `Task` stockée et annulée proprement ; exposer l'état à l'UI via un `@Observable @MainActor`.
- **Accessibilité :** ajouter des descriptions accessibles aux éléments (page Apple « Adding accessible descriptions to widgets and Live Activities »), Dynamic Type, contraste, ne pas porter l'information par la couleur seule.
- **Confidentialité :** l'écran verrouillé est visible par des tiers : ne pas y mettre de donnée sensible (soldes, santé) ; ne pas journaliser les jetons.

## Déroulé
1. Définir `ActivityAttributes`/`ContentState` partagés, activer `NSSupportsLiveActivities`.
2. Écrire l'interface dans l'extension widget (skill widgetkit).
3. Démarrer au premier plan, stocker l'identifiant, observer l'état.
4. Si distant : envoyer le jeton au serveur, définir côté serveur le contrat des mises à jour.
5. Terminer explicitement (état final puis `dismissalPolicy`), tester sur appareil.

## Format de sortie
Code Swift 6 (attributs + gestionnaire d'activité `@MainActor`) + contrat serveur (jeton, payload) + clés `Info.plist`.

## Règles de qualité
- Règles métier et état de vérité côté serveur ; la Live Activity est un affichage : pas de calcul métier dupliqué, `staleDate` pour signaler une donnée périmée.
- Cache : afficher le dernier `ContentState` connu ; ne pas bloquer sur le réseau (la Live Activity n'a pas de réseau).
- Aucun secret en dur (clé APNs : côté serveur uniquement).
- Textes dans `Localizable.xcstrings` (extension comprise). Swift 6 strict, aucune API inventée.

## Gestion des exceptions
- **Activités désactivées / limite atteinte :** `request` lève une erreur : repli notification.
- **Jeton absent ou changé :** attendre `pushTokenUpdates`, resynchroniser le serveur.
- **Simulateur :** comportement push limité (à vérifier) ; valider sur appareil.
- **Dépréciations :** `request(attributes:content:pushType:style:alertConfiguration:startDate:)` déprécié (confirmé) → variante `start:`.

## Exemples pratiques (non compilés)
```swift
import ActivityKit

struct DeliveryAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable { var status: String; var etaMinutes: Int }
    var orderID: String
}

@MainActor
final class DeliveryActivityController {
    private var activity: Activity<DeliveryAttributes>?

    func start(orderID: String, state: DeliveryAttributes.ContentState) throws {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let content = ActivityContent(state: state, staleDate: nil)
        activity = try Activity.request(attributes: DeliveryAttributes(orderID: orderID),
                                        content: content, pushType: .token)
    }
    func update(_ state: DeliveryAttributes.ContentState) async {
        await activity?.update(ActivityContent(state: state, staleDate: nil))
    }
    func end() async { await activity?.end(nil, dismissalPolicy: .immediate) }
}
```
Valeur `.immediate` et argument `nil` de `end` : à vérifier à la compilation.

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/activitykit (+ `/activity`, `/activityattributes`, `/activitycontent`, `/activityauthorizationinfo`, `/activitystate`)
- https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities
- https://developer.apple.com/documentation/activitykit/starting-and-updating-live-activities-with-activitykit-push-notifications
- https://developer.apple.com/documentation/bundleresources/information-property-list/nssupportsliveactivities (+ `…frequentupdates`)
- Non lus : payload APNs détaillé, WWDC. Référence : iOS 17 cible, doc iOS 26 ; Xcode non vérifié.
