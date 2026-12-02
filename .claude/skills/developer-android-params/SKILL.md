---
name: managing-android-app-settings-and-schemas
description: Designs, implements, and refactors Android application settings, runtime/build configurations (flavors, BuildConfig), encrypted secret storage, and data/persistence schemas with type safety, defaults, validation, and migration awareness. Use when managing app settings, Preferences DataStore/SharedPreferences, feature flags, Android Keystore secret boundaries, or Room/DataStore schema definitions and migrations.
---

# Managing Android App Settings and Schemas

## Objectif principal
Concevoir et écrire du code Kotlin propre, fortement typé et maintenable pour gérer les paramètres d'application, la configuration et les schémas (données, configuration ou persistance) sur Android, prêt à être intégré dans Android Studio ou un module Gradle.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De créer, structurer ou faire évoluer les paramètres d'une application Android (réglages utilisateur/app, Preferences `DataStore`, Proto DataStore, `SharedPreferences`, `AppSettings`, feature flags).
- De concevoir ou valider une configuration d'application (environnements dev/staging/prod, `buildTypes`, `productFlavors`, `BuildConfig`, fichiers de configuration JSON, validation au démarrage).
- De définir ou faire évoluer des schémas (schéma de configuration, schéma de données/JSON, schéma Room, versionnement et stratégies/étapes de migration).
- De stocker des secrets/tokens de façon sécurisée (Android Keystore, `EncryptedSharedPreferences` / stockage chiffré).
- D'utiliser `/android-settings-schema` ou de demander « paramètres Android / configuration app / flavors / schéma Room / migration... ».

## Données d'entrée
- **Obligatoire :** Le besoin de paramètre, de configuration ou de schéma (ou le code Kotlin existant à créer, étendre ou corriger).
- **Optionnel (à utiliser directement si fourni) :** Version Kotlin / `minSdk` cible, mécanisme de stockage (`DataStore`, `SharedPreferences`, `Room`, JSON, Keystore), flavors Gradle, règles de validation, valeurs par défaut, contraintes de compatibilité ascendante, conventions de nommage.

## Instructions de fonctionnement
- **Typage fort, clés centralisées & valeurs par défaut :**
  - Éviter les chaînes magiques dispersées pour les clés de préférences ou de configuration : centraliser les clés dans des types dédiés (`object` de clés `preferencesKey`, `enum class`, constantes typées) et définir des valeurs par défaut explicites et sûres.
  - Valider explicitement les configurations ou schémas (plages valides, URLs/formats, champs requis, versions) et gérer proprement les erreurs via des types d'erreur explicites (`sealed interface`, `require`/`check`).
- **Sécurité des secrets & séparation des couches :**
  - Ne jamais stocker de tokens, mots de passe ou clés secrètes sensibles en clair dans `SharedPreferences`, `DataStore` non chiffré, `BuildConfig` ou fichiers versionnés ; isoler les secrets via Android Keystore / stockage chiffré ou une abstraction dédiée, et ne jamais coder de secrets en dur ni les commiter.
  - Garder la logique de chargement, validation et schéma séparée des composables/vues et des appels réseau directs ; exposer les paramètres via un `Repository` et un `Flow`.
- **Évolution des schémas & migrations :**
  - Expliciter la version de schéma (`schemaVersion`, `@Database(version = ...)`, `exportSchema = true`) lorsqu'un format stocké ou configuré peut évoluer.
  - Prévoir des chemins de migration sûrs (`Migration`, `AutoMigration`, `DataStoreFactory` avec `migrations`, valeurs de repli, conversion explicite d'anciens champs, `corruptionHandler`, absence de perte silencieuse) et distinguer ce qui relève de la conception du schéma vs de l'exécution réelle de migration.
- **Concurrence & sobriété :**
  - Garder l'accès aux préférences asynchrone et non bloquant sur le thread principal (`Flow`, `suspend`, dispatcher injecté) ; éviter `runBlocking` et les lectures synchrones de `SharedPreferences` sur le thread UI.
  - Fournir une implémentation principale complète et directe par défaut, sans multiplier les variantes non demandées.
- **Permissions et configuration des bibliothèques Android :** `developer-android-lib-play-services-location`, `-notifications`, `-maps-compose` (clé Maps hors dépôt), `-credentials` (ID client OAuth Web), `-play-billing`, `-workmanager`, `-shortcuts`, `-camerax`, `-bluetooth-le`, `-health-connect`, `-sensors`, `-device-providers`, `-nearby`, `-live-updates`, `-backup-blockstore` (règles de sauvegarde), `-play-integrity` (numéro de projet Cloud) (préfixe `developer-android-lib-`) : permissions et entrées de manifeste à déclarer, textes dans `strings.xml`.

## Déroulé
1. **Analyser le périmètre :** Identifier s'il s'agit de paramètres utilisateur/app, de configuration d'environnement/build, de secrets, de schéma de données/configuration ou de migration de schéma, ainsi que les contraintes de sécurité et de concurrence.
2. **Définir le schéma et les clés :** Structurer les types de configuration/paramètres, clés typées, valeurs par défaut, version de schéma et règles de validation.
3. **Écrire le code Kotlin :** Rédiger l'implémentation complète (modèles, repository/gestionnaire, validation, éventuel mapping/migration et exemple d'usage).
4. **Vérifier les points critiques :** Contrôler l'absence de clés dispersées/secrets en clair, la gestion des valeurs manquantes/invalides ou corrompues, l'accès non bloquant et l'absence de `!!` non justifié.
5. **Conclure brièvement :** Résumer les choix de conception et les hypothèses prises, sans poser de questions superflues.

## Format de sortie
Structurer la réponse en 3 sections :
1. **Paramètres, Configuration & Schéma Android** : code Kotlin/Gradle complet prêt à copier-coller avec les imports nécessaires.
2. **Conception & Points clés** : 3 à 5 puces maximum sur le schéma/typage, la validation/sécurité, l'évolution/migration et la concurrence.
3. **Hypothèses & intégration** : uniquement si des choix par défaut ont été faits (ex. mécanisme de stockage, valeurs par défaut, version de schéma) ou si une vérification Android Studio/Gradle/tests est requise.

## Règles de qualité
- Employer une terminologie Android et Kotlin cohérente (paramètre, configuration, schéma, migration, clé typée, valeur par défaut, validation, `DataStore`, `SharedPreferences`, `BuildConfig`, Android Keystore, `Room`).
- Écrire un code idiomatique, clair, sans `!!` non justifié et sans logique UI dans les schémas ou gestionnaires.
- Fournir des chemins de migration explicites lors de changements de version de schéma.
- Ne jamais inventer de propriétés, clés système ou API non confirmées.

## Gestion des exceptions
- **Spécification incomplète ou vague :** Choisir une structure typée et sûre par défaut (ex. `data class` de paramètres immuable avec clés centralisées, `DataStore` exposé en `Flow`, valeurs par défaut explicites et validation), le documenter dans **Hypothèses & intégration**, et livrer un code complet.
- **Configuration ou schéma existant fragile/non typé :** Identifier les failles (clés `String` dispersées, `SharedPreferences` lues sur le thread principal, absence de validation, secrets mal placés, schéma non versionné), corriger en priorité, puis expliquer brièvement.
- **Comportement dépendant de l'environnement, du stockage ou de la migration :** Préciser ce qui doit être validé via Android Studio / Gradle, tests unitaires ou tests de migration Room (`MigrationTestHelper`) sans inventer de résultat d'exécution.

## Exemples pratiques
- `/android-settings-schema Crée un schéma de configuration d'application Android (environnement, URL de base, timeout, feature flags) avec flavors Gradle, validation et erreurs typées.`
- `Structure les paramètres utilisateur et d'apparence avec Preferences DataStore : clés typées, valeurs par défaut et exposition en Flow.`
- `Définis une migration Room versionnée (v2 → v3) avec test de migration pour ajouter une colonne sans casser les anciennes données.`
