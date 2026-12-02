---
name: using-coredata-in-swift
description: Guides the use of the native Core Data framework in Swift 6—NSPersistentContainer and NSPersistentCloudKitContainer, NSManagedObjectContext and perform, background contexts, NSFetchRequest, SwiftUI FetchRequest, NSBatchInsertRequest, persistent history, lightweight migration and Sendable-safe patterns with NSManagedObjectID. Use when a feature maintains an existing Core Data stack or needs Core Data instead of SwiftData on iOS 17+.
---

# Utiliser Core Data en Swift 6

## Objectif principal
Fournir à `developer-swift` l'usage de Core Data (pile existante, migrations, synchronisation CloudKit) en Swift 6 strict. **Pour un nouveau projet iOS 17+, préférer SwiftData** (`developer-swift-lib-swiftdata`, `developer-swift-6-model`) ; cette skill sert à maintenir ou migrer une pile Core Data. La base locale est un **cache** de données serveur : le serveur reste maître.

## Déclencheurs
- Application existante avec `.xcdatamodeld`, `NSManagedObject`, `NSFetchedResultsController`.
- Besoin de requêtes en lot, d'historique persistant, de partage avec des extensions.
- Synchronisation iCloud via `NSPersistentCloudKitContainer` (voir `developer-swift-lib-cloudkit`).

## Données d'entrée
- **Obligatoire :** modèle de données, volumétrie, besoin de synchronisation.
- **Optionnel :** migration depuis/vers SwiftData, groupe d'app partagé, iOS minimal (défaut : 17).

## Disponibilité
- `import CoreData` ; framework **iOS 3.0** ; `NSPersistentContainer` iOS 10 ; `NSPersistentCloudKitContainer` iOS 13 ; `NSBatchInsertRequest` iOS 13 ; `NSPersistentHistoryChange` iOS 11 ; `perform(schedule:_:)` (async) iOS 15 ; SwiftUI `FetchRequest`/`environment(\.managedObjectContext)` iOS 13, `SectionedFetchRequest` iOS 15 (confirmés).
- Aucune permission ni clé `Info.plist` ; CloudKit : capacités iCloud + notifications (voir skill cloudkit).

## Instructions de fonctionnement
- **Pile :** `NSPersistentContainer(name:)` puis `loadPersistentStores(completionHandler:)` (confirmé) ; `viewContext` (principal) ; `newBackgroundContext()` (confirmé) pour le travail lourd.
- **Migration :** `shouldMigrateStoreAutomatically` et `shouldInferMappingModelAutomatically` (iOS 10, confirmés) pour la migration légère ; versionner le modèle ; tester chaque migration avec des données réelles.
- **Contextes et fils :** un `NSManagedObjectContext` ne s'utilise que via `perform`/`performAndWait` (confirmé, `perform(_:)` iOS 5 ; `perform(schedule:_:)` async iOS 15). `automaticallyMergesChangesFromParent` (confirmé) et `mergePolicy` (confirmé, ex. `NSMergePolicy`) pour fusionner les écritures d'arrière-plan.
- **Requêtes :** `NSFetchRequest` typée, `fetchBatchSize`, prédicats indexés ; `NSBatchInsertRequest` pour l'import massif (confirmé).
- **SwiftUI :** `@FetchRequest(sortDescriptors:)` et `@Environment(\.managedObjectContext)` ; `viewContext` injecté à la racine.
- **Swift 6 :** `NSManagedObject` n'est **pas** `Sendable` et est lié à son contexte : ne jamais le passer entre acteurs. Passer des **`NSManagedObjectID`** (confirmé, utilisable pour ré-obtenir l'objet dans un autre contexte) ou des `struct` DTO `Sendable`. Isoler le contexte de fond dans un acteur ou utiliser `perform` avec fermetures `@Sendable` ; `viewContext` reste `@MainActor`. Activer progressivement la concurrence stricte (diagnostics nombreux : prévoir une migration par étapes).
- **Accessibilité :** sans UI propre ; listes `FetchRequest` avec libellés, tri localisé.
- **Confidentialité :** données personnelles : protection de fichier (`NSFileProtection` via description de store : à vérifier), exclusion des sauvegardes si ce n'est qu'un cache, purge à la déconnexion.

## Déroulé
1. Décider : SwiftData (nouveau) ou Core Data (existant) ; documenter le choix.
2. Configurer la pile, les contextes et la politique de fusion.
3. Écrire les importations en contexte de fond via DTO `Sendable` ; lire via `viewContext`.
4. Tester migrations, concurrence (Thread Sanitizer), volumes.

## Format de sortie
Pile Core Data Swift 6 + schéma des contextes + plan de migration.

## Règles de qualité
- **Base locale = cache** : règles métier et données de référence côté serveur ; pas de règle dupliquée dans les entités ; résolution de conflits : serveur gagnant sauf spécification.
- **Afficher le cache local d'abord**, rafraîchir par le réseau ensuite (`developer-front-cache`).
- Aucun secret en dur ni dans le store non chiffré (Keychain pour les secrets). Textes dans `Localizable.xcstrings`. Swift 6 strict, aucune API inventée.

## Gestion des exceptions
- **Échec de chargement du store :** migration impossible → reconstruire le cache depuis le serveur (jamais d'efface silencieux de données non synchronisées).
- **Conflit de fusion :** appliquer la politique choisie, journaliser sans données personnelles.
- **Accès hors de la file du contexte :** crash/exception → utiliser `perform`.
- **Dépréciations :** aucune confirmée pour la pile ; `NSPersistentContainer.performBackgroundTask` (page non trouvée : à vérifier).

## Exemples pratiques (non compilés)
```swift
import CoreData

struct ItemDTO: Sendable { let id: UUID; let title: String }

final class Persistence: @unchecked Sendable {   // le container est thread-safe pour les usages ci-dessous (à vérifier)
    let container = NSPersistentContainer(name: "Model")

    func load() async throws {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            container.loadPersistentStores { _, error in
                if let error { cont.resume(throwing: error) } else { cont.resume() }
            }
        }
        container.viewContext.automaticallyMergesChangesFromParent = true
    }

    func importItems(_ items: [ItemDTO]) async throws {
        let context = container.newBackgroundContext()
        try await context.perform {
            // créer les NSManagedObject ici, dans le contexte, à partir des DTO
            try context.save()
        }
    }
}
```
`@unchecked Sendable` et `perform` renvoyant une valeur : à valider à la compilation et en revue.

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/coredata (+ `/nspersistentcontainer`, `/nspersistentcontainer/loadpersistentstores(completionhandler:)`, `/nspersistentcontainer/newbackgroundcontext()`, `/nspersistentcloudkitcontainer`, `/nsmanagedobjectcontext`, `/nsmanagedobjectcontext/perform(schedule:_:)`, `/nsmanagedobjectcontext/automaticallymergeschangesfromparent`, `/nsmanagedobjectcontext/mergepolicy`, `/nsmanagedobjectid`, `/nsfetchrequest`, `/nsfetchedresultscontroller`, `/nsbatchinsertrequest`, `/nspersistenthistorychange`, `/nspersistentstoredescription/shouldmigratestoreautomatically`)
- https://developer.apple.com/documentation/swiftui/fetchrequest ; `/sectionedfetchrequest`
- Référence : iOS 17 cible, doc iOS 26 ; Xcode non vérifié.
