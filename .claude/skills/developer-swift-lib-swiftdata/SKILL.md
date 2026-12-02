---
name: using-swiftdata-in-swift
description: Guides the use of the native SwiftData framework in Swift 6 and SwiftUI—@Model classes, ModelContainer, ModelContext, @Query, FetchDescriptor, #Predicate, ModelActor for background work, schema migration and CloudKit sync—mainly as a local cache of server data. Use when a feature persists data locally on iOS 17+, caches remote data offline or migrates a SwiftData schema.
---

# Utiliser SwiftData en Swift 6

## Objectif principal
Fournir à `developer-swift` les API SwiftData confirmées par la documentation Apple pour persister localement des données (surtout comme **cache local de données serveur**), les afficher en SwiftUI et les manipuler en Swift 6 strict.

## Déclencheurs
- Persistance locale, cache hors ligne, liste alimentée par une base locale (`@Query`).
- Migration de schéma, contrainte d'unicité, index, synchronisation iCloud.
- Écriture en arrière-plan (import de la réponse serveur) sans bloquer l'interface.

## Données d'entrée
- **Obligatoire :** modèles à persister et leur source de vérité (serveur ou local).
- **Optionnel :** iOS minimal (défaut : 17), besoin de synchronisation iCloud, volumétrie, version de schéma existante.

## Disponibilité
- `import SwiftData`. Framework, `@Model`, `ModelContainer`, `ModelContext`, `@Query`, `FetchDescriptor`, `ModelConfiguration`, `Schema`, `MigrationStage`, `@ModelActor`, `@Attribute(.unique)` : **iOS 17.0** (confirmé, hypothèse du projet validée).
- **Écart de disponibilité :** les macros `#Unique` et `#Index` sont **iOS 18.0** (confirmé) ; sous iOS 17, utiliser `@Attribute(.unique)` (iOS 17) et ne pas supposer d'index déclaré.
- Capacités Xcode : aucune pour un stockage local. Pour la synchronisation CloudKit : *iCloud* (CloudKit) + *Background Modes* (remote notifications) (confirmé). Pas de clé `Info.plist` propre.
- Contraintes CloudKit (confirmé) : contraintes d'unicité et relations non optionnelles non prises en charge ; le schéma CloudKit promu en production est additif seulement.

## Instructions de fonctionnement
- **Modèle :** `@Model class Quake { @Attribute(.unique) var code: String ... }` ; la macro ajoute `Observable`, `PersistentModel` et `Sendable` (conformances déclarées dans la macro). Écrire un `init` explicite. `@Attribute(_:originalName:hashModifier:)` pour unicité/renommage ; `@Relationship(...)` avec `deleteRule` et `inverse` ; `@Transient` pour non persisté.
- **Conteneur :** `.modelContainer(for: Recipe.self)` sur la scène/vue (fournit aussi `\.modelContext` aux vues), ou `ModelContainer(for:migrationPlan:configurations:)`. `ModelConfiguration(isStoredInMemoryOnly: true)` pour previews et tests. `container.mainContext` est lié au main actor.
- **Lecture SwiftUI :** `@Query(filter:sort:order:animation:)` (`@MainActor`, iOS 17) ; `@Query(FetchDescriptor)` pour un descripteur dynamique. `@Environment(\.modelContext)` pour obtenir le contexte.
- **Écriture :** `context.insert(_:)`, `context.delete(_:)`, `delete(model:where:includeSubclasses:)`. Pas de méthode « update » : les changements sont suivis automatiquement. `context.save()` explicite possible (`hasChanges`, `autosaveEnabled`, `transaction(block:)`, `rollback()`). Insérer la racine d'un graphe suffit.
- **Récupération :** `FetchDescriptor<T>(predicate: #Predicate { ... }, sortBy: [...])` avec `fetchLimit`, `fetchOffset` ; `context.fetch(_:)`, `fetchCount(_:)`, `fetchIdentifiers(_:)`. `#Predicate` est une macro Foundation : toutes les expressions ne sont pas prises en charge (erreurs `SwiftDataError.unsupportedPredicate`, `unsupportedKeyPath`, `unsupportedSortDescriptor`).
- **Arrière-plan :** `@ModelActor actor Importer { ... }` (macro iOS 17 générant `modelContainer`, `modelExecutor`, `init`) ; accéder au contexte via `modelContext` à l'intérieur de l'acteur. Franchir les frontières d'acteur avec `PersistentIdentifier` (struct d'identité, `Sendable` : à vérifier) et non avec des instances de modèle.
- **Migration :** `Schema(versionedSchema:)` / `VersionedSchema`, `SchemaMigrationPlan`, `MigrationStage.lightweight(fromVersion:toVersion:)` ou `.custom(fromVersion:toVersion:willMigrate:didMigrate:)`. La migration automatique couvre les changements simples ; au-delà, fournir un plan (confirmé). Versionner le schéma dès la première livraison.
- **Cache de données serveur (cas du projet) :** doc officielle « Maintaining a local copy of server data » : modèle avec identifiant unique serveur (`@Attribute(.unique)`), import par `ModelActor`, le serveur reste source de vérité. Stratégie d'upsert (insérer ou mettre à jour par identifiant) et suppression des éléments disparus côté serveur : à définir avec l'API ; détails de l'upsert via `.unique` : à vérifier.
- **Swift 6 :** vues et `mainContext` sur `@MainActor` ; ne pas transmettre un `ModelContext` entre acteurs (`Sendable` non confirmé) ; passer des DTO `Sendable` (structs) ou des `PersistentIdentifier`. Les modèles `@Model` portent `Sendable` via la macro, mais l'accès concurrent reste à limiter au contexte propriétaire (à vérifier dans Xcode avec la concurrence stricte).
- **Accessibilité / UI :** états vide, chargement, erreur ; libellés localisés sur les lignes `@Query` ; actions de suppression avec alternative VoiceOver (`.accessibilityAction`).
- **Confidentialité :** SwiftData n'est pas un coffre : aucun secret (jeton, mot de passe) dans les modèles, utiliser le Trousseau (voir `developer-swift-params`) ; données personnelles : minimiser, prévoir la suppression (`deleteAllData()`, `erase()` du conteneur).

## Déroulé
1. Confirmer iOS minimal et si le magasin est un cache serveur ou une donnée propre à l'appareil.
2. Définir les modèles (identifiant serveur unique) et la version de schéma initiale.
3. Installer le conteneur, `@Query` pour l'affichage (cache d'abord), `ModelActor` pour l'import réseau.
4. Gérer migrations, erreurs de `fetch`/`save`, états vide/erreur.
5. Tester avec `isStoredInMemoryOnly` (voir `developer-swift-test`) ; vérifier migrations sur données réelles.

## Format de sortie
Code SwiftUI/Swift 6 (modèles, conteneur, vues, acteur d'import) + plan de migration + points à valider dans Xcode.

## Règles de qualité
- **Cache local d'abord** (voir `developer-front-cache`) : l'interface lit la base locale puis rafraîchit depuis le serveur, source de vérité ; en cas d'écart le serveur l'emporte.
- Tous les textes dans `Localizable.xcstrings`.
- Aucune règle métier dupliquée côté client (calculs de prix, éligibilité, statuts : serveur) ; le modèle local stocke ce que le serveur renvoie.
- Aucun secret en clair dans la base ; Swift 6 strict ; aucune API non listée ici sans vérification.

## Gestion des exceptions
- **Échec `save`/`fetch` :** capturer, journaliser sans données personnelles, afficher l'état d'erreur et conserver le cache existant.
- **Échec d'initialisation du conteneur** (`SwiftDataError.loadIssueModelContainer`) : ne pas `try!` ; prévoir un repli (stockage en mémoire, réinitialisation proposée). Migration manquante : voir `SwiftDataError.unknownSchema`/`backwardMigration`.
- **CloudKit :** schéma incompatible (unicité, relations non optionnelles) ; test sur appareil connecté à iCloud.
- **Dépréciations :** aucune confirmée pour les API listées ; `Core Data` reste l'alternative pour iOS < 17 ou besoins non couverts.
- **Alternatives :** Core Data, GRDB/SQLite (tiers : décision de l'utilisateur), fichiers `Codable` pour un petit volume.

## Exemples pratiques (non compilés)
```swift
import SwiftData
import SwiftUI

@Model
final class Article {
    @Attribute(.unique) var serverID: String
    var title: String
    var updatedAt: Date
    init(serverID: String, title: String, updatedAt: Date) {
        self.serverID = serverID; self.title = title; self.updatedAt = updatedAt
    }
}

struct ArticleDTO: Sendable { let id: String; let title: String; let updatedAt: Date }

@ModelActor
actor ArticleImporter {
    func upsert(_ dtos: [ArticleDTO]) throws {
        for dto in dtos {
            let id = dto.id
            var d = FetchDescriptor<Article>(predicate: #Predicate { $0.serverID == id })
            d.fetchLimit = 1
            if let existing = try modelContext.fetch(d).first {
                existing.title = dto.title; existing.updatedAt = dto.updatedAt
            } else {
                modelContext.insert(Article(serverID: dto.id, title: dto.title, updatedAt: dto.updatedAt))
            }
        }
        try modelContext.save()
    }
}

struct ArticleList: View {
    @Query(sort: \Article.updatedAt, order: .reverse) private var articles: [Article]
    var body: some View {
        List(articles) { Text($0.title) }
    }
}
// App : WindowGroup { ArticleList() }.modelContainer(for: Article.self)
// Import : ArticleImporter(modelContainer: container) (init généré par @ModelActor : à vérifier)
```

## Sources (consultées le 2026-11-28, via l'API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/swiftdata (et `/modelcontainer`, `/modelcontext`, `/query`, `/fetchdescriptor`, `/modelconfiguration`, `/schema`, `/migrationstage`, `/model()`, `/modelactor`, `/modelactor()`, `/attribute(_:originalname:hashmodifier:)`, `/unique(_:)`, `/index(_:)-74ia2`, `/persistentmodel`, `/persistentidentifier`, `/swiftdataerror`)
- https://developer.apple.com/documentation/swiftdata/maintaining-a-local-copy-of-server-data
- https://developer.apple.com/documentation/swiftdata/syncing-model-data-across-a-persons-devices
- https://developer.apple.com/documentation/swiftdata/filtering-and-sorting-persistent-data
- Pages HTML rendues en JavaScript : non exploitables ; contenu issu de l'API JSON. Sessions WWDC non consultées. Xcode non vérifié.
- Référence : iOS 17 (cible), doc consultée avec API iOS 26.
