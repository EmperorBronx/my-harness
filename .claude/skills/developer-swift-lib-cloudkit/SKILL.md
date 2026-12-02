---
name: using-cloudkit-in-swift
description: Guides the use of the native CloudKit framework in Swift 6—CKContainer, private/public/shared databases, CKRecord, CKQuery, CKSyncEngine, subscriptions, CKShare sharing, account status, CKError handling, iCloud entitlements and schema deployment. Use when a feature syncs user data across a person's devices via iCloud or reads public CloudKit data on iOS 17+.
---

# Utiliser CloudKit en Swift 6

## Objectif principal
Fournir à `developer-swift` les API CloudKit confirmées pour synchroniser des données par utilisateur via iCloud (base privée), partager des enregistrements et lire une base publique, en Swift 6 strict. CloudKit n'est **pas** un back-end applicatif : si la donnée métier appartient au serveur du projet (API Node.js), CloudKit ne la remplace pas. Pour synchroniser un modèle SwiftData ou Core Data, préférer leurs intégrations CloudKit (skills `developer-swift-lib-swiftdata`, `developer-swift-lib-coredata`).

## Déclencheurs
- Synchroniser des préférences ou documents d'un utilisateur entre ses appareils sans serveur propre.
- Partage collaboratif d'enregistrements (`CKShare`), notifications silencieuses de changement.
- Lecture de données publiques gérées via CloudKit Dashboard.

## Données d'entrée
- **Obligatoire :** type de données, portée (privée, partagée, publique), volume.
- **Optionnel :** iOS minimal (défaut : 17), contraintes de résolution de conflits, besoin de partage.

## Disponibilité
- `import CloudKit` ; framework **iOS 8.0** ; `CKShare` iOS 10 ; `records(matching:inZoneWith:desiredKeys:resultsLimit:)` (`async`) iOS 15 ; **`CKSyncEngine` iOS 17.0** (confirmé).
- **Capacités Xcode (Signing & Capabilities) :** *iCloud* → case *CloudKit* + conteneur ; entitlements `com.apple.developer.icloud-container-identifiers` et `com.apple.developer.icloud-services` (confirmés) ; *Push Notifications* et *Background Modes → Remote notifications* pour les abonnements (à vérifier).
- Aucune clé `Info.plist` obligatoire ; l'utilisateur doit être connecté à iCloud. Les schémas de développement doivent être **déployés en production** dans CloudKit Dashboard avant publication (à vérifier dans « Designing and Creating a CloudKit Database »).

## Instructions de fonctionnement
- **Conteneur/bases :** `CKContainer.default()` ou `CKContainer(identifier:)` ; `privateCloudDatabase`, `publicCloudDatabase`, `sharedCloudDatabase` (`CKDatabase`). Enregistrements : `CKRecord` (type, champs, `recordID`).
- **Compte :** `CKContainer.accountStatus()` (`async`, à vérifier) → `CKAccountStatus` (`.available`, `.noAccount`, `.restricted`, `.couldNotDetermine`, `.temporarilyUnavailable` : valeurs à vérifier). Écouter les changements de compte (`CKAccountChanged` : à vérifier) et vider le cache local si l'utilisateur change.
- **Requêtes :** `CKQuery(recordType:predicate:)` ; `database.records(matching:inZoneWith:desiredKeys:resultsLimit:)` (confirmé). Les champs filtrés/triés doivent être **indexés** dans le Dashboard.
- **Synchronisation moderne :** `CKSyncEngine` gère l'envoi/réception, les jetons de changement et les notifications (« gère la synchronisation des données locales et distantes », confirmé). On implémente son délégué (gestion des événements d'état et fourniture du prochain lot d'envoi : noms exacts à vérifier) et on persiste son état de sérialisation.
- **Abonnements :** `CKSubscription` (types de requête, base, zone) pour être notifié ; résultats via notification silencieuse.
- **Partage :** `CKShare` ; présentation par `UICloudSharingController` (à vérifier) avec un `UIViewControllerRepresentable`.
- **Erreurs :** `CKError` (code `networkUnavailable`, `networkFailure`, `serverRecordChanged` conflit, `quotaExceeded`, `notAuthenticated`, `requestRateLimited` avec `retryAfterSeconds` : noms à vérifier). Rejouer avec attente exponentielle ; résoudre `serverRecordChanged` en fusionnant à partir de l'enregistrement serveur.
- **Swift 6 :** `CKRecord` est une classe mutable : ne pas la partager entre isolations, la convertir en **modèle `Sendable`** (struct) à la frontière. Encapsuler les appels dans un acteur `CloudStore` ; l'UI observe un `@Observable @MainActor`. Sendabilité des types CloudKit : à vérifier.
- **Accessibilité :** états de synchronisation (en cours, erreur, hors ligne) annoncés par du texte, pas par la seule couleur ; message clair « connectez-vous à iCloud ».
- **Confidentialité :** la base privée est chiffrée côté iCloud mais les données de la base publique sont visibles de tous ; ne jamais y mettre de donnée personnelle ; déclarer l'usage dans la politique de confidentialité.

## Déroulé
1. Décider si CloudKit est pertinent (sinon API du serveur, ou SwiftData/Core Data + CloudKit).
2. Configurer le conteneur et les capacités ; définir les types d'enregistrements et index.
3. Lire d'abord le cache local, puis synchroniser en arrière-plan ; gérer le compte et les erreurs.
4. Déployer le schéma en production, tester avec deux appareils/comptes.

## Format de sortie
Code Swift 6 (acteur de synchronisation + modèles `Sendable`) + liste des capacités, types et index + stratégie de conflits.

## Règles de qualité
- **Règles métier et données autoritatives côté serveur** quand il existe ; CloudKit ne sert qu'aux données propres à l'utilisateur ; aucune règle métier dupliquée.
- **Cache local affiché d'abord** (SwiftData/Core Data/fichier), synchronisation ensuite ; l'app fonctionne hors ligne.
- Aucun secret en dur ; jamais de jeton dans un enregistrement public.
- Textes dans `Localizable.xcstrings`. Swift 6 strict, aucune API inventée.

## Gestion des exceptions
- **Pas de compte iCloud / restreint :** mode local seul + message ; ne pas bloquer l'app.
- **Quota dépassé, limitation de débit, réseau :** relancer selon `CKError`, informer.
- **Simulateur :** nécessite un compte iCloud connecté ; comportement des notifications à vérifier sur appareil.
- **Dépréciations :** `CKFetchRecordsOperation`-style opérations remplacées par les API `async` (iOS 15+) pour les nouveaux développements (à vérifier) ; `CKSyncEngine` recommandé pour la synchronisation personnalisée.

## Exemples pratiques (non compilés)
```swift
import CloudKit

struct NoteDTO: Sendable { let id: String; let title: String }

actor CloudStore {
    private let database = CKContainer.default().privateCloudDatabase

    func fetchNotes() async throws -> [NoteDTO] {
        let query = CKQuery(recordType: "Note", predicate: NSPredicate(value: true))
        let result = try await database.records(matching: query, inZoneWith: nil,
                                                desiredKeys: ["title"], resultsLimit: 50)
        return result.matchResults.compactMap { _, item in
            guard case .success(let record) = item, let title = record["title"] as? String else { return nil }
            return NoteDTO(id: record.recordID.recordName, title: title)
        }
    }
}
```
Structure du résultat (`matchResults`) et noms des champs : à valider à la compilation.

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/cloudkit (+ `/ckcontainer`, `/ckdatabase`, `/ckrecord`, `/ckquery`, `/cksubscription`, `/ckshare`, `/ckerror`, `/ckaccountstatus`, `/ckdatabase/records(matching:inzonewith:desiredkeys:resultslimit:)`, `/cksyncengine`)
- Pages existantes non lues : `/enabling-cloudkit-in-your-app`, `/designing-and-creating-a-cloudkit-database`, `/remote-records`
- https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.icloud-container-identifiers (+ `icloud-services`)
- Référence : iOS 17 cible, doc iOS 26 ; Xcode non vérifié.
