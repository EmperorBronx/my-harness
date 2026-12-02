---
name: using-healthkit-in-swift
description: Guides the use of the native HealthKit framework in Swift 6—HKHealthStore availability, requestAuthorization, read authorization privacy model, async query descriptors (HKSampleQueryDescriptor, HKStatisticsQueryDescriptor, HKStatisticsCollectionQueryDescriptor, HKAnchoredObjectQueryDescriptor), saving samples, background delivery, workouts, entitlements and usage descriptions. Use when a feature reads or writes health and fitness data on iOS 17+.
---

# Utiliser HealthKit en Swift 6

## Objectif principal
Fournir à `developer-swift` l'accès sûr aux données de santé (pas, fréquence cardiaque, sommeil, entraînements) via HealthKit, en Swift 6 strict. Les données de santé sont parmi les plus sensibles : minimisation, consentement explicite, aucune transmission non nécessaire. Toute règle métier (objectifs, scores, seuils médicaux) est décidée côté serveur ou documentée, jamais déduite arbitrairement par le client.

## Déclencheurs
- Lecture de pas, distance, énergie, fréquence cardiaque, sommeil ; écriture d'un échantillon ou d'un entraînement.
- Statistiques par jour/semaine (graphiques : voir `developer-swift-lib-charts`), livraison en arrière-plan de nouvelles données.
- Séances d'entraînement (`HKWorkoutSession`).

## Données d'entrée
- **Obligatoire :** types de données lus/écrits et finalité affichée à l'utilisateur.
- **Optionnel :** iOS minimal (défaut : 17), besoin d'arrière-plan, appareil Apple Watch.

## Disponibilité
- `import HealthKit` ; `HKHealthStore` iOS 8.0 ; `requestAuthorization(toShare:read:)` (`async`) iOS 15.0 ; descripteurs de requêtes `HKSampleQueryDescriptor`, `HKStatisticsQueryDescriptor`, `HKStatisticsCollectionQueryDescriptor`, `HKAnchoredObjectQueryDescriptor` : **iOS 15.4** ; `HKWorkoutSession` : iOS 17.0 ; `HKLiveWorkoutBuilder` : iOS 26.0 (tous confirmés).
- **Capacité Xcode :** *HealthKit* (entitlement `com.apple.developer.healthkit`, confirmé) ; livraison en arrière-plan : entitlement `com.apple.developer.healthkit.background-delivery` (iOS 15, confirmé).
- **Info.plist :** `NSHealthShareUsageDescription` (lecture) et `NSHealthUpdateUsageDescription` (écriture) — confirmés ; textes précis et localisés.
- HealthKit indisponible sur certains appareils (à vérifier) : toujours tester `HKHealthStore.isHealthDataAvailable()` (confirmé).

## Instructions de fonctionnement
- **Instance :** une seule `HKHealthStore` réutilisée.
- **Autorisation :** `try await store.requestAuthorization(toShare:read:)` avec des ensembles minimaux de `HKObjectType`/`HKQuantityType` (ex. `HKQuantityType(.stepCount)`). Pour la **lecture**, l'app ne peut pas savoir si l'accès est refusé (confidentialité) : un résultat vide est normal ; `authorizationStatus(for:)` (confirmé) ne renseigne que l'**écriture**.
- **Requêtes `async` :** `HKSampleQueryDescriptor(predicates:sortDescriptors:limit:)` puis `try await descriptor.result(for: store)` ; `HKStatisticsQueryDescriptor` (somme, moyenne) ; `HKStatisticsCollectionQueryDescriptor` pour des séries par intervalle (`results(for:)` séquence asynchrone) ; `HKAnchoredObjectQueryDescriptor` pour les changements incrémentaux. (Initialiseurs et méthodes exacts : à vérifier à la compilation.)
- **Écriture :** créer un `HKQuantitySample` (type, `HKQuantity` avec `HKUnit`, dates) et l'enregistrer avec `store.save(_:)` (forme `async`, à vérifier). Ne pas écrire des données dont l'app n'est pas la source.
- **Arrière-plan :** `enableBackgroundDelivery(for:frequency:)` (signature à vérifier ; variante avec `withCompletion` confirmée) avec `HKObserverQuery` ; nécessite l'entitlement dédié ; l'app est réveillée brièvement : terminer rapidement (voir `developer-swift-lib-backgroundtasks`).
- **Entraînements :** `HKWorkoutSession` + builder (iOS 17 pour la session ; `HKLiveWorkoutBuilder` indexé iOS 26.0 : valider la disponibilité réelle par plateforme avec `#available`).
- **Swift 6 :** `HKHealthStore` partagée dans un **acteur `HealthRepository`** ; renvoyer des **structs `Sendable`** (valeur Double + unité + dates), jamais des `HKSample` à l'UI (conformité `Sendable` non confirmée). État d'UI en `@Observable @MainActor`.
- **Accessibilité :** présenter les valeurs avec unités lisibles par VoiceOver (« 8 000 pas »), graphiques avec `accessibilityLabel`/audio graphs (skill charts), ne pas interpréter médicalement les résultats.
- **Confidentialité :** ne demander que les types utilisés, au moment où la fonctionnalité en a besoin ; ne jamais envoyer de données de santé à un serveur ou outil d'analyse sans consentement explicite et base légale (RGPD : audit `security-data-privacy`) ; ne pas les stocker en clair ni les journaliser ; aucune publicité.

## Déroulé
1. Lister les types minimaux ; ajouter capacité et deux clés d'usage.
2. Vérifier la disponibilité, demander l'autorisation à l'entrée de la fonctionnalité.
3. Lire via descripteurs asynchrones, agréger côté acteur, publier des valeurs `Sendable`.
4. Gérer l'état « aucune donnée » (refus indistinguable), tester sur appareil avec données réelles.

## Format de sortie
Code Swift 6 (acteur de dépôt + types `Sendable`) + liste des types, clés `Info.plist`, capacités + note de confidentialité.

## Règles de qualité
- Règles métier et objectifs côté serveur ; le client lit/affiche des mesures, il n'implémente pas de logique médicale dupliquée.
- Cache local affiché d'abord (agrégats déjà calculés), mise à jour ensuite ; hors ligne OK (HealthKit est local).
- Aucun secret en dur ; données de santé hors `UserDefaults`/logs.
- Textes dans `Localizable.xcstrings`. Swift 6 strict, aucune API inventée.

## Gestion des exceptions
- **Données indisponibles/refusées :** état vide explicatif avec lien vers Réglages > Santé.
- **iPad/simulateur :** disponibilité et données réelles limitées ; tester sur iPhone.
- **Appareil verrouillé :** les données de santé sont chiffrées tant que l'appareil est verrouillé (à vérifier) : différer les lectures d'arrière-plan.
- **Dépréciations :** `HKSampleQuery`/`HKStatisticsQuery` à blocs → descripteurs `async` (iOS 15.4+).

## Exemples pratiques (non compilés)
```swift
import HealthKit

actor HealthRepository {
    private let store = HKHealthStore()

    func requestSteps() async throws {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        let steps = HKQuantityType(.stepCount)
        try await store.requestAuthorization(toShare: [], read: [steps])
    }
}
```
Les requêtes (`HKStatisticsQueryDescriptor`) sont à écrire avec la signature exacte validée par compilation.

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/healthkit (+ `/hkhealthstore`, `/hkhealthstore/ishealthdataavailable()`, `/hkhealthstore/requestauthorization(toshare:read:)`, `/hkhealthstore/authorizationstatus(for:)`, `/hksamplequerydescriptor`, `/hkstatisticsquerydescriptor`, `/hkstatisticscollectionquerydescriptor`, `/hkanchoredobjectquerydescriptor`, `/hkobserverquery`, `/hkworkoutsession`, `/hkliveworkoutbuilder`)
- Pages existantes non lues : `/setting-up-healthkit`, `/protecting-user-privacy`
- https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.healthkit (+ `healthkit.background-delivery`) et `information-property-list/nshealthshareusagedescription`, `nshealthupdateusagedescription`
- Référence : iOS 17 cible, doc iOS 26 ; Xcode non vérifié.
