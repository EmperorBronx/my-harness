---
name: using-datastore-in-android
description: Guides the use of Jetpack DataStore (androidx.datastore 1.3.0) in Kotlin with coroutines and Flow—Preferences DataStore, typed DataStore with JSON or Proto serializers, singleton rules, corruption handling, backup rules, ViewModel and Jetpack Compose integration. Use when a feature stores small key-value settings or a small typed object locally on Android, or replaces SharedPreferences.
---

# Utiliser Jetpack DataStore en Kotlin (coroutines, Flow, Compose)

## Objectif principal
Fournir à `developer-android` les API DataStore confirmées pour stocker de petits réglages ou un petit objet typé de façon asynchrone, cohérente et transactionnelle, exposés en `Flow` à l'interface Compose via un ViewModel.

## Déclencheurs
- Préférences utilisateur (thème, langue, drapeaux d'affichage), état d'onboarding, dernier filtre choisi.
- Remplacement de `SharedPreferences`.
- Petit objet typé persistant (JSON ou Protocol Buffers).

## Données d'entrée
- **Obligatoire :** nature des données (clé-valeur ou objet typé) et volume.
- **Optionnel :** `minSdk` (projet : 26), accès multi-processus, données existantes dans `SharedPreferences`, besoin de sauvegarde ou d'exclusion de la sauvegarde.

## Disponibilité
- **Version** : `androidx.datastore` **1.3.0** stable (page des versions AndroidX, mise à jour le 21 octobre 2026 ; consultée le 2026-11-28) ; aucune version candidate, bêta ou alpha listée.
- **Coordonnées** (Kotlin DSL) :
  - Préférences : `implementation("androidx.datastore:datastore-preferences:1.3.0")` (ou `datastore-preferences-core` sans dépendance Android).
  - Typé (JSON/Proto) : `implementation("androidx.datastore:datastore:1.3.0")` (ou `datastore-core`).
  - Sérialisation JSON : plugin `org.jetbrains.kotlin.plugin.serialization` (2.2.20 dans la doc) + `org.jetbrains.kotlinx:kotlinx-serialization-json:1.9.0` (versions de la doc, à aligner sur le projet).
  - Protobuf : plugin `com.google.protobuf` 0.9.5, `com.google.protobuf:protobuf-kotlin-lite:4.32.1`, `protoc` 4.32.1, fichier `.proto` dans `src/main/proto/`.
  - RxJava : hors périmètre.
- **`minSdk`** : non indiqué dans les pages consultées ; 26 du projet à confirmer lors de l'ajout (à vérifier).
- **`compileSdk`** : hypothèse 36 (à vérifier).
- **Permissions et manifeste** : aucune ; entrée de manifeste uniquement pour le multi-processus (un `<service android:process=":service" ...>`).
- **Catalogue** : `androidx-datastore-preferences = { module = "androidx.datastore:datastore-preferences", version.ref = "datastore" }` avec `datastore = "1.3.0"`.

## Instructions de fonctionnement
- **Règles impératives** (doc) : (1) une seule instance de `DataStore` par fichier et par processus (sinon `IllegalStateException`) ; (2) le type `T` est **immuable** ; (3) ne pas mélanger `SingleProcessDataStore` et `MultiProcessDataStore` sur un même fichier.
- **Création Preferences** : au niveau supérieur d'un fichier Kotlin, `val Context.dataStore: DataStore<Preferences> by preferencesDataStore(name = "settings")` (l'appeler une seule fois, c'est ce qui garantit le singleton). Avec injection (Hilt), fournir une instance unique par processus (`@Singleton`).
- **Création JSON/Proto** : `val Context.dataStore: DataStore<Settings> by dataStore(fileName = "settings.json", serializer = SettingsSerializer, scope = CoroutineScope(Dispatchers.IO + SupervisorJob()))` (Proto : `fileName = "settings.pb"`).
- **Clés** : `intPreferencesKey("name")` et équivalents par type (seul `intPreferencesKey` est confirmé dans cette session ; autres types : à vérifier).
- **Lecture** : `dataStore.data.map { prefs -> prefs[KEY] ?: valeurParDéfaut }` retourne un `Flow`.
- **Écriture** : `dataStore.updateData { ... }` (transaction atomique lecture-modification-écriture) ; pour Preferences, `edit { prefs -> prefs[KEY] = ... }` (suspend, mentionné par la doc ; signature exacte : à vérifier).
- **Sérialiseur** : `object SettingsSerializer : Serializer<Settings>` avec `defaultValue`, `readFrom(input)` qui lève `CorruptionException` en cas d'erreur de décodage, `writeTo(t, output)`.
- **Corruption** : par défaut aucune récupération ; fournir `corruptionHandler = ReplaceFileCorruptionHandler { valeurParDéfaut }` à `dataStore(...)` ou `DataStoreFactory.create(...)`.
- **Multi-processus** (depuis 1.1.0) : `MultiProcessDataStoreFactory.create(serializer, produceFile = { context.dataStoreFile("time.pb") }, corruptionHandler = null)`.
- **Compose** (doc) : DataStore dans la couche de données (dépôt) ; le ViewModel convertit le `Flow` en `StateFlow` (`stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), valeurInitiale)`) ; le composable utilise `collectAsStateWithLifecycle()` ; les écritures passent par `viewModelScope.launch { ... }`. Ne jamais lire ou écrire directement dans un composable.
- **Migration depuis `SharedPreferences`** : la doc recommande d'y migrer ; l'API de migration (`SharedPreferencesMigration`) n'a pas été consultée : à vérifier.
- **Sauvegarde** : les fichiers vont dans `files/datastore/` et sont inclus par défaut dans Auto Backup et le transfert d'appareil à appareil. Séparer réglages inoffensifs et état sensible en fichiers distincts et configurer `res/xml/data_extraction_rules.xml` (`<include>`/`<exclude domain="file" path="datastore/....preferences_pb"/>`).
- **Accessibilité** : DataStore n'a pas d'UI ; si l'utilisateur règle taille de texte, contraste ou animations, respecter aussi les réglages système et rester compatible TalkBack.
- **Confidentialité** : DataStore n'est pas un coffre-fort : le chiffrement n'est pas décrit par la doc consultée (à vérifier). Ne pas y stocker mots de passe, jetons ou clés d'API ; utiliser le Keystore Android pour les secrets (voir `security-mobile-audit`).

## Déroulé
1. Vérifier que DataStore convient : petites données, pas de requête, pas de relation (sinon `developer-android-lib-room`).
2. Choisir Preferences (sans schéma) ou typé (JSON/Proto) ; ajouter les dépendances.
3. Déclarer l'instance unique, lire en `Flow`, écrire avec `updateData`/`edit`.
4. Exposer par le dépôt et le ViewModel ; collecter dans Compose avec `collectAsStateWithLifecycle`.
5. Prévoir corruption, valeurs par défaut, règles de sauvegarde ; faire compiler et tester par `developer-android`.

## Format de sortie
Dépôt de préférences + ViewModel + composable d'exemple + dépendances Gradle + règles de sauvegarde éventuelles.

## Règles de qualité
- **Cache local d'abord** : DataStore ne remplace pas le cache de données distantes (réservé à Room) ; le serveur reste la source de vérité des données métier.
- Réglages purement locaux uniquement ; aucune règle métier (tarifs, droits, éligibilité) copiée côté client ; les indicateurs de fonctionnalité viennent du serveur (voir `developer-android-params`).
- Textes d'interface dans `strings.xml` ; aucun secret ni clé d'API dans DataStore ou le dépôt.
- Type immuable ; un seul `DataStore` par fichier ; aucune API non listée ici sans vérification.

## Gestion des exceptions
- **Lecture : `IOException` et `CorruptionException` :** intercepter avec `catch` sur le `Flow` pour émettre les valeurs par défaut (motif standard, non détaillé par la page consultée : à vérifier) ou configurer `ReplaceFileCorruptionHandler`.
- **Plusieurs instances du même fichier :** `IllegalStateException` à la lecture ou à l'écriture.
- **Multi-processus :** ne pas utiliser le délégué mono-processus sur le même fichier.
- **Dépréciations :** `SharedPreferences` est à migrer ; aucune API DataStore dépréciée confirmée dans les pages consultées.
- **Émulateur vs appareil :** comportement identique ; tester la sauvegarde/restauration sur appareil.

## Exemples pratiques (non compilés)
```kotlin
import android.content.Context
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.preferencesDataStore
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

private val Context.settingsDataStore: DataStore<Preferences> by preferencesDataStore(name = "settings")

class SettingsRepository(private val context: Context) {
    private val compactListKey = booleanPreferencesKey("compact_list")

    val compactList: Flow<Boolean> =
        context.settingsDataStore.data.map { it[compactListKey] ?: false }

    suspend fun setCompactList(value: Boolean) {
        context.settingsDataStore.edit { it[compactListKey] = value }
    }
}
```
`booleanPreferencesKey` : non listé explicitement par les pages (le type `int` l'est) ; non compilé, à valider.

## Sources (consultées le 2026-11-28)
- https://developer.android.com/jetpack/androidx/releases/datastore (1.3.0, 21 octobre 2026)
- https://developer.android.com/topic/libraries/architecture/datastore (guide : configurations, règles, création, lecture/écriture, Compose, multi-processus, corruption, sauvegarde)
- Contexte : AndroidX DataStore 1.3.0, rédigée le 2026-11-28. Notes de version complètes et `minSdk` non lus (page tronquée). Context7 non utilisé (indisponible).
