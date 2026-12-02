---
name: using-room-in-android
description: Guides the use of Room (KSP) in Kotlin and Jetpack Compose—entities, DAOs returning Flow, suspend queries, Upsert, transactions, type converters, auto and manual migrations with exported schemas, and Room as a local cache displayed before network requests. Use when a feature persists structured data on-device, caches remote data for offline display or changes a local database schema.
---

# Utiliser Room (KSP) en Kotlin

## Objectif principal
Fournir à `developer-android` les API Room confirmées par la documentation officielle pour persister des données structurées, les observer en `Flow` et migrer le schéma, en l'utilisant comme **cache local affiché avant les requêtes réseau** (le serveur reste la source de vérité).

## Déclencheurs
- Cache hors ligne de données distantes, liste/détail affichés sans réseau.
- Persistance structurée locale (brouillons, file d'attente de synchronisation).
- Changement de schéma (nouvelle colonne/table) nécessitant une migration.

## Données d'entrée
- **Obligatoire :** entités à persister et origine des données (réseau, saisie locale).
- **Optionnel :** version de Room (2.x existante ou 3.x), `minSdk`, volumétrie, pagination, besoin de chiffrement.

## Disponibilité
Deux lignes de versions coexistent dans la documentation consultée ; **choix à valider avec `developer-android-architect`** (projet neuf : Room 3, guide officiel actuel ; projet existant en 2.x : rester en 2.x jusqu'à migration planifiée).
- **Room 3 (`androidx.room3`)** : stable **3.0.3** (2026-09-09) ; alpha 3.1.0-alpha04 (2026-11-18, à éviter en production). `implementation("androidx.room3:room3-runtime:3.0.3")` et `ksp("androidx.room3:room3-compiler:3.0.3")`. Autres artefacts : `room3-paging`, `room3-testing`, `room3-sqlite-wrapper`, `room3-livedata`, `room3-rxjava3`, `room3-guava`. **KSP obligatoire** (plus de KAPT), génération Kotlin uniquement, `SQLiteDriver` obligatoire, API de base de données en coroutines. Plugin Gradle : `id("androidx.room3")` et `room3 { schemaDirectory("$projectDir/schemas") }`. `minSdk` : **à vérifier**.
- **Room 2.x (`androidx.room`)** : stable **2.8.5** (2026-09-09) ; `room-runtime`, `ksp("androidx.room:room-compiler:…")`, optionnels `room-testing`, `room-paging` ; `room-ktx` est vide depuis 2.7.0 (API fusionnées dans `room-runtime`). Room 2.8.0 a relevé le `minSdk` à **23** ; plugin `androidx.room` exigeant AGP 8.4+ ; Kotlin 2.0+ requis depuis 2.7.0.
- Catalogue `libs.versions.toml` : `room = "3.0.3"` (ou `2.8.5`), plugin KSP déclaré à part (version compatible avec le Kotlin du projet : à vérifier).
- Manifeste : aucune permission. Aucune clé d'API.

## Instructions de fonctionnement
- **Composants :** classe `@Database(entities = […], version = n)` abstraite héritant de `RoomDatabase` avec une fonction abstraite par DAO ; `@Entity` avec `@PrimaryKey` ; `@Dao` (interface). Ne pas créer plusieurs instances de base dans un même processus (singleton, ex. injecté) ; multi-processus : `enableMultiInstanceInvalidation()`.
- **Construction (Room 3, doc) :** `Room.databaseBuilder<AppDatabase>(applicationContext, "database-name").setDriver(AndroidSQLiteDriver()).build()` (import de `AndroidSQLiteDriver` : à vérifier). Pas de `Executor` : un `CoroutineContext`/dispatcher se configure sur le builder.
- **DAO :** `@Insert`, `@Update`, `@Delete`, `@Upsert` (insère ou met à jour), `@Query` vérifiée à la compilation. Room 3 : toute fonction DAO est `suspend` **sauf** si elle renvoie un type réactif (`Flow`, type personnalisé). Lecture observable : `@Query("SELECT * FROM item ORDER BY name") fun observeAll(): Flow<List<Item>>` — réémis à chaque changement des tables lues. Sous-ensemble de colonnes : data class dédiée ; multimap `Map<A, List<B>>` ; paramètre collection auto-développé (`IN (:ids)`).
- **Transactions (Room 3) :** `db.withWriteTransaction { … }` / `withReadTransaction { … }` ; accès bas niveau `useReaderConnection` / `useWriterConnection` (+ `immediateTransaction`). Room 2.x : `@Transaction`, `runInTransaction` (remplacé en 3.x).
- **Pas de références d'objets entre entités :** modéliser les relations par requêtes/jointures et data classes dédiées (`@Relation`/`@Embedded` pour les agrégats). Aucun accès disque sur le thread principal (les `suspend`/`Flow` Room s'en chargent).
- **TypeConverters :** Room 3 : `@ColumnTypeConverter` (renommé depuis `@TypeConverter` en 3.0.0-rc01) sur les fonctions d'un `object`, enregistré avec `@ColumnTypeConverters(Converters::class)` sur la base, un DAO ou une entité ; `@ProvidedColumnTypeConverter` + `addColumnTypeConverter` si le convertisseur a des dépendances. Room 2.x : `@TypeConverter` / `@TypeConverters`. Les enums sont gérés par défaut.
- **Migrations :** incrémenter `version`, exporter les schémas JSON (plugin Gradle + `schemaDirectory`, **versionnés dans git**) ; `autoMigrations = [AutoMigration(from = 1, to = 2)]` pour les cas simples (échec si `exportSchema = false`) ; renommage/suppression ambigus : `AutoMigrationSpec` avec `@RenameTable`, `@DeleteTable`, `@RenameColumn`, `@DeleteColumn`. Cas complexes : `Migration(1, 2)` ; Room 3 : `override suspend fun migrate(connection: SQLiteConnection)` avec `connection.executeSQL("…")` puis `addMigrations(…)`. Utiliser des requêtes SQL complètes (pas de constantes partagées). Tester avec `MigrationTestHelper` (`room3-testing`) : un test par migration + un test de toutes les migrations.
- **`fallbackToDestructiveMigration`** : supprime toutes les données ; acceptable **uniquement** pour un cache entièrement reconstruisible depuis le serveur, jamais pour des données locales uniques (brouillons non synchronisés).
- **Cache d'abord, serveur source de vérité :**
  1. L'écran collecte `dao.observeAll()` (`Flow`) via le dépôt → affichage immédiat des données locales.
  2. En parallèle, le dépôt appelle le réseau (`developer-android-network`) ; en cas de succès, il **remplace/upsert** les lignes dans une transaction (le serveur gagne en cas de divergence).
  3. L'UI ne lit jamais la réponse réseau directement : elle ne voit que la base. Les erreurs réseau produisent un état « données possiblement périmées » sans vider le cache.
  4. Stocker un horodatage de dernière synchronisation (en-tête serveur ou champ renvoyé), pas une règle métier recalculée côté client.
  5. Écritures locales hors ligne : file d'opérations avec statut, rejouées vers le serveur, qui valide.
- **Compose :** `val items by viewModel.items.collectAsStateWithLifecycle()` ; le `Flow` du DAO est transformé en `StateFlow` (`stateIn`) dans le ViewModel ; jamais d'accès DAO depuis un composable. Pagination : `room-paging` / `room3-paging` (`PagingSource`, converter `PagingSourceDaoReturnTypeConverter` en Room 3).
- **DataStore (renvoi uniquement) :** préférences et petits états clé-valeur ne relèvent pas de Room ; voir `developer-android-lib-datastore` (et `developer-android-params` pour les réglages).
- **Accessibilité :** les états vide/chargement/obsolète issus du cache doivent être annoncés (texte visible et `contentDescription`/rôle, pas la couleur seule) ; voir `designer-mobile-accessibility`.
- **Confidentialité :** Room ne chiffre pas la base ; données sensibles ou personnelles : ne pas les cacher sans besoin, vérifier l'exclusion des sauvegardes et le chiffrement avec `security-mobile-audit` / `security-data-privacy` (solutions de chiffrement tierces : décision de l'utilisateur).

## Déroulé
1. Définir quelles données sont cachées (lecture seule vs écriture locale) et leur durée de vie.
2. Modéliser entités/DAO ; choisir Room 3 ou 2.x avec l'architecte.
3. Configurer KSP, plugin Room, `schemaDirectory` et versionner les schémas.
4. Implémenter le dépôt « base locale → UI, réseau → base ».
5. Écrire les migrations et leurs tests ; tester hors ligne et après mise à jour.

## Format de sortie
Entités, DAO, base, dépôt et ViewModel Kotlin + extrait Gradle/catalogue + plan de migration + points à valider sur appareil.

## Règles de qualité
- **Cache local d'abord** : l'UI lit la base, le réseau la met à jour ; voir `developer-front-cache`.
- Tous les textes dans `strings.xml` (aucun libellé stocké « en dur » dans la base si localisable).
- Aucune règle métier dupliquée côté client : la base reflète les décisions du serveur.
- Aucun secret en clair dans la base ni dans le dépôt ; aucune API non listée ici sans vérification ; ne jamais committer de base de données de production.

## Gestion des exceptions
- **Migration manquante :** `IllegalStateException` à l'ouverture ; fournir la migration plutôt que le mode destructif.
- **Base fermée :** en Room 3, les requêtes suspend lèvent `IllegalStateException` après fermeture.
- **Erreur de compilation KSP/Kotlin :** vérifier les versions (Room 2.7+ : Kotlin 2.0+).
- **Dépréciations/remplacements :** `@TypeConverter` → `@ColumnTypeConverter` (Room 3) ; `runInTransaction` → `withWriteTransaction` ; `SupportSQLiteDatabase`/`Cursor` → `SQLiteConnection` ou artefact `room3-sqlite-wrapper` pour migrer progressivement ; KAPT non supporté en Room 3.
- **Émulateur vs appareil :** comportement identique ; tester les migrations avec un schéma réel sur appareil.
- **Alternatives :** SQLDelight, Realm (tiers : décision de l'utilisateur, à signaler au manager).

## Exemples pratiques (non compilés, syntaxe Room 3)
```kotlin
@Entity
data class ArticleEntity(
    @PrimaryKey val id: String,
    val title: String,
    val updatedAt: Long,
)

@Dao
interface ArticleDao {
    @Query("SELECT * FROM ArticleEntity ORDER BY updatedAt DESC")
    fun observeAll(): Flow<List<ArticleEntity>>

    @Upsert
    suspend fun upsertAll(items: List<ArticleEntity>)

    @Query("DELETE FROM ArticleEntity WHERE id NOT IN (:keepIds)")
    suspend fun deleteMissing(keepIds: List<String>)
}

@Database(entities = [ArticleEntity::class], version = 1)
abstract class AppDatabase : RoomDatabase() {
    abstract fun articleDao(): ArticleDao
}

class ArticleRepository(
    private val db: AppDatabase,
    private val api: ArticleApi, // couche réseau : developer-android-network
) {
    val articles: Flow<List<ArticleEntity>> = db.articleDao().observeAll() // cache d'abord

    suspend fun refresh() {
        val remote = api.fetchArticles() // le serveur est la source de vérité
        db.withWriteTransaction {
            db.articleDao().upsertAll(remote.map { it.toEntity() })
            db.articleDao().deleteMissing(remote.map { it.id })
        }
    }
}
```
Vérification d'un exemple (KSP, `withWriteTransaction`, import du driver) à confier à `developer-android`.

## Sources (consultées le 2026-11-28)
- https://developer.android.com/training/data-storage/room (Room 3.0.3, KSP, entité/DAO/base)
- https://developer.android.com/training/data-storage/room/accessing-data (DAO, Upsert, Flow, transactions, Paging)
- https://developer.android.com/training/data-storage/room/referencing-data (`@ColumnTypeConverter`, pas de références d'objets)
- https://developer.android.com/training/data-storage/room/migrating-db-versions (auto-migrations, `Migration`, schémas, tests, destructif)
- https://developer.android.com/jetpack/androidx/releases/room (Room 2.8.5, `minSdk` 23, KSP)
- https://developer.android.com/jetpack/androidx/releases/room3 (Room 3.0.3, alpha 3.1.0-alpha04, changements majeurs)
- Non consultées (à vérifier) : `minSdk` de Room 3, import de `AndroidSQLiteDriver`, guide de migration 2.x → 3.x, tests de DAO, FTS, `@Relation`.
- Référence : Room 3.0.3 / 2.8.5, Android API 23+.
