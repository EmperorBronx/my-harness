---
name: managing-swift-app-settings-and-schemas
description: Designs, implements, and refactors Swift application settings, runtime/build configurations, and data/persistence schemas with type safety, defaults, validation, and migration awareness. Use when managing app settings, UserDefaults/@AppStorage, config structs/files, feature flags, Keychain secret boundaries, or data/schema definitions and migrations in Swift.
---

# Managing Swift App Settings and Schemas

## Objectif principal
Concevoir et écrire du code Swift propre, fortement typé et maintenable pour gérer les paramètres d'application, la configuration et les schémas (données, configuration ou persistance), prêt à être intégré dans Xcode ou un Swift Package.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De créer, structurer ou faire évoluer les paramètres d'une application Swift (réglages utilisateur/app, `UserDefaults`, `@AppStorage`, `AppSettings`, feature flags).
- De concevoir ou valider une configuration d'application (environnements dev/staging/prod, `xcconfig`/build settings, fichiers JSON/plist de configuration, validation au démarrage).
- De définir ou faire évoluer des schémas en Swift (schéma de configuration, schéma de données/JSON, versionnement de schéma et stratégies/étapes de migration).
- D'utiliser `/swift-settings-schema` ou de demander « paramètres Swift / configuration app Swift / schéma Swift / migration de schéma... ».

## Données d'entrée
- **Obligatoire :** Le besoin de paramètre, de configuration ou de schéma (ou le code Swift existant à créer, étendre ou corriger).
- **Optionnel (à utiliser directement si fourni) :** Version Swift / plateforme cible (ex. Swift 6, iOS 17+/18+), mécanisme de stockage (`UserDefaults`, `@AppStorage`, `Bundle`/JSON/plist, `Keychain`, schéma de persistance), règles de validation, valeurs par défaut, conventions de nommage.

## Instructions de fonctionnement
- **Typage fort, clés centralisées & valeurs par défaut :**
  - Éviter les chaînes magiques dispersées pour les clés de configuration ou de préférences : centraliser les clés dans des types dédiés (`enum` / constantes typées) et définir des valeurs par défaut explicites et sûres.
  - Valider explicitement les configurations ou schémas (plages valides, URLs/formats, champs requis, versions) et gérer proprement les erreurs via des types d'erreur explicites et conformes à `Sendable` lorsque pertinent en Swift 6.
- **Sécurité des secrets & séparation des couches :**
  - Ne jamais stocker de tokens, mots de passe ou clés secrètes sensibles dans `UserDefaults`, `@AppStorage` ou des fichiers de configuration non chiffrés ; isoler les secrets via `Keychain` ou une abstraction dédiée et ne jamais coder de secrets en dur.
  - Garder la logique de chargement, validation et schéma séparée des vues SwiftUI (`View`) et des appels réseau directs.
- **Évolution des schémas & migrations :**
  - Expliciter la version de schéma (`schemaVersion` / versionnage) lorsqu'un format stocké ou configuré peut évoluer.
  - Prévoir des chemins de migration sûrs (valeurs de repli, conversion explicite d'anciens champs, absence de perte silencieuse) et distinguer ce qui relève de la conception du schéma vs de l'exécution réelle de migration.
- **Concurrence & sobriété :**
  - Assurer la sécurité concurrentielle en Swift 6 (`Sendable`, isolation explicite ou `@MainActor` uniquement lorsque requis par l'UI/`@AppStorage`) sans contournements injustifiés (`@unchecked Sendable`, `nonisolated(unsafe)`).
  - Fournir une implémentation principale complète et directe par défaut, sans multiplier les variantes non demandées.
- **Permissions et configuration des bibliothèques natives :** `developer-swift-lib-swiftdata`, `-corelocation`, `-storekit`, `-usernotifications`, `-authenticationservices`, `-localauthentication`, `-cryptokit`, `-backgroundtasks`, `-widgetkit`, `-photosui`, `-appintents`, `-keychain`, `-avfoundation`, `-healthkit`, `-contacts`, `-eventkit`, `-corebluetooth`, `-coremotion`, `-speech`, `-activitykit`, `-passkit`, `-cloudkit`, `-weatherkit`, `-devicecheck`, `-network` (préfixe `developer-swift-lib-`) : clés `Info.plist`, capacités et identifiants à déclarer (textes d'usage dans `Localizable.xcstrings`).

## Déroulé
1. **Analyser le périmètre :** Identifier s'il s'agit de paramètres utilisateur/app, de configuration d'environnement/build, de schéma de données/configuration ou de migration de schéma, ainsi que les contraintes de sécurité et de concurrence.
2. **Définir le schéma et les clés :** Structurer les types de configuration/paramètres, clés typées, valeurs par défaut, version de schéma et règles de validation.
3. **Écrire le code Swift :** Rédiger l'implémentation complète (modèles, chargeur/gestionnaire, validation, éventuel mapping/migration et exemple d'usage).
4. **Vérifier les points critiques :** Contrôler l'absence de clés dispersées/secrets en clair, la gestion des valeurs manquantes/invalides, la compatibilité Swift 6 (`Sendable`/isolation) et l'absence de force-unwrapping (`!`) non justifié.
5. **Conclure brièvement :** Résumer les choix de conception et les hypothèses prises, sans poser de questions superflues.

## Format de sortie
Structurer la réponse en 3 sections :
1. **Paramètres, Configuration & Schéma Swift** : code Swift complet prêt à copier-coller avec les imports nécessaires.
2. **Conception & Points clés** : 3 à 5 puces maximum sur le schéma/typage, la validation/sécurité, l'évolution/migration et la concurrence Swift 6.
3. **Hypothèses & intégration** : uniquement si des choix par défaut ont été faits (ex. mécanisme de stockage, valeurs par défaut, version de schéma) ou si une vérification Xcode/SPM/tests est requise.

## Règles de qualité
- Employer une terminologie Swift et iOS cohérente (paramètre, configuration, schéma, migration, clé typée, valeur par défaut, validation, `UserDefaults`, `@AppStorage`, `Keychain`, `Codable`, `Sendable`).
- Écrire un code idiomatique, clair, sans force-unwrapping (`!`) non justifié et sans logique UI dans les schémas ou gestionnaires.
- Ne jamais inventer de propriétés, clés système ou API non confirmées.

## Gestion des exceptions
- **Spécification incomplète ou vague :** Choisir une structure typée et sûre par défaut (ex. `struct` de configuration/paramètres `Sendable` avec clés centralisées, valeurs par défaut explicites et validation), le documenter dans **Hypothèses & intégration**, et livrer un code complet.
- **Configuration ou schéma existant fragile/non typé :** Identifier les failles (clés `String` dispersées, absence de validation, secrets mal placés, schéma non versionné), corriger en priorité, puis expliquer brièvement.
- **Comportement dépendant de l'environnement, du stockage ou de la migration :** Préciser ce qui doit être validé via Xcode / `swift build`, tests unitaires ou tests de migration sans inventer de résultat d'exécution.

## Exemples pratiques
- `/swift-settings-schema Crée un schéma de configuration d'application Swift 6 (environnement, URL de base, timeout, feature flags) avec validation et erreurs typées.`
- `Structure les paramètres utilisateur et d'apparence en Swift 6 avec clés typées, valeurs par défaut et intégration propre avec @AppStorage / UserDefaults.`
- `Définis un schéma versionné avec étape de migration pour faire évoluer un modèle de paramètres/données JSON en Swift sans casser les anciennes versions.`
