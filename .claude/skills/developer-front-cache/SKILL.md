---
name: managing-local-cache-database
description: Designs, implements, and refactors a persistent local database used as the cache of a client app on Web (IndexedDB with Dexie or a persisted query cache), Android (Room, Flow) and iOS (SwiftData or Core Data) - cache-first display then network refresh, schema versioning and migrations, invalidation, eviction, offline behavior, secure storage and logout purge. Use when adding or fixing local storage, offline support, data persistence across launches, or stale-while-revalidate behavior on a web, Android or iOS client.
---

# Managing Local Cache Database

## Objectif principal
Mettre en place, sur un client Web, Android ou iOS, une base de données locale persistante qui sert de cache à l'application : l'interface affiche d'abord les données locales, puis les remplace par le résultat des requêtes ; les données survivent au redémarrage de l'application. Le serveur reste la source de vérité.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- D'ajouter un cache local persistant, un mode hors ligne ou l'affichage immédiat des données au lancement.
- De créer ou corriger une base locale : `IndexedDB` / `Dexie` (web), `Room` (Android), `SwiftData` / `Core Data` (iOS).
- De gérer l'invalidation, la péremption, la taille, la migration de schéma local ou la purge à la déconnexion.
- D'utiliser `/front-cache` ou de demander « cache local / base locale / persistance des données / offline / stale-while-revalidate ».

## Données d'entrée
- **Obligatoire :** La plateforme (Web, Android, iOS ou les trois) et les données à mettre en cache (ressources, endpoints concernés).
- **Optionnel (à utiliser directement si fourni) :** Contrat d'API (identifiants, `updatedAt`, `ETag`, pagination), durée de validité souhaitée, volume attendu, données sensibles éventuelles, besoin d'écriture hors ligne, bibliothèques déjà présentes dans le projet.

## Instructions de fonctionnement
- **Principe commun aux trois plateformes :**
  - La base locale est la **source de vérité de l'interface** : l'UI observe la base (`Flow`, `@Query`, observable, `liveQuery`) et ne lit jamais directement la réponse réseau.
  - Parcours : lecture du cache → affichage immédiat → requête réseau en arrière-plan → écriture du résultat en base → l'UI se met à jour toute seule.
  - En cas d'échec réseau, conserver l'affichage du cache, signaler l'erreur sans vider l'écran et proposer de réessayer ; distinguer « jamais chargé » (état vide ou erreur) de « données en cache » (affichage + indicateur de fraîcheur).
  - Le serveur reste la source de vérité : les règles métiers ne sont pas dupliquées dans le cache, qui ne fait que stocker et afficher.
- **Modèle de stockage :**
  - Stocker des entités locales séparées des DTO réseau (mappers explicites) ; une clé primaire stable (identifiant serveur).
  - Ajouter des métadonnées : date de récupération (`fetchedAt`), version ou `ETag` si l'API le fournit, et une version de schéma.
  - Écrire en transaction (remplacement d'une liste = suppression des éléments disparus + insertion/mise à jour, en une seule transaction).
- **Invalidation, taille et migrations :**
  - Définir une durée de validité par type de donnée ; au-delà, afficher quand même le cache et rafraîchir (sauf donnée qui ne doit jamais être périmée).
  - Prévoir une purge ou éviction (ancienneté, nombre maximal d'éléments) pour borner la taille.
  - Versionner le schéma local et fournir une migration ; à défaut de migration possible, reconstruire le cache depuis le serveur (jamais de perte de donnée non synchronisée sans le signaler).
  - Vider le cache à la déconnexion ou au changement de compte.
- **Sécurité des données :**
  - Ne pas mettre en cache de donnée sensible sans protection : iOS (protection des données du système, Keychain pour les secrets), Android (chiffrement via SQLCipher ou équivalent, `EncryptedSharedPreferences`/Keystore pour les secrets), web (aucune donnée sensible ni jeton dans `IndexedDB`/`localStorage`, lisibles par tout script de la page).
  - Jamais de secret, jeton ou donnée personnelle dans les journaux.
- **Par plateforme (approche par défaut, à adapter aux bibliothèques déjà présentes) :**
  - **Android :** `Room` (entités, DAO retournant des `Flow`, `@Transaction`, migrations `Migration`/auto-migration, schémas exportés) ; un `Repository` qui expose le `Flow` de la base et déclenche le rafraîchissement ; coroutines avec dispatchers injectés, `CancellationException` toujours relancée ; `WorkManager` pour une synchronisation différée si nécessaire.
  - **iOS :** `SwiftData` (`@Model`, `ModelContainer` configuré pour la persistance sur disque, `@Query`, `ModelActor` pour les écritures en arrière-plan) ou `Core Data` si la cible est ancienne ; Swift 6 : pas de `ModelContext` partagé entre acteurs, écritures dans un `ModelActor`, modèles non `Sendable` jamais transmis tels quels ; migration par `VersionedSchema` et `SchemaMigrationPlan`.
  - **Web :** `IndexedDB` via `Dexie` (tables typées, `liveQuery`, `version().stores()` pour les migrations) ou cache de requêtes persisté (TanStack Query avec persister `IndexedDB`) ; TypeScript strict, données validées à l'entrée du cache ; gérer l'indisponibilité du stockage (navigation privée, quota dépassé) en dégradant vers un cache mémoire ; plusieurs onglets : éviter les écritures concurrentes contradictoires (transactions, `BroadcastChannel` si besoin).
- **Écriture hors ligne (uniquement si demandée) :** file d'attente de mutations persistée, rejouée dans l'ordre à la reconnexion, idempotente, avec gestion explicite des conflits décidée avec le serveur ; ne pas l'introduire par défaut.
- **Testabilité :** isoler l'accès à la base derrière une interface (`Repository`) ; tests avec base en mémoire (`Room.inMemoryDatabaseBuilder`, `ModelConfiguration(isStoredInMemoryOnly:)`, `fake-indexeddb`) ; couvrir le chemin cache puis réseau, l'échec réseau, la migration et la purge.
- **Bibliothèques natives liées :** `developer-swift-lib-swiftdata` (SwiftData, `ModelActor`, migrations), `developer-swift-lib-backgroundtasks` (rafraîchissement du cache en arrière-plan), `developer-swift-lib-widgetkit` et `developer-swift-lib-appintents` (données partagées avec widgets/intents), `developer-swift-lib-photosui` (médias sélectionnés), `developer-swift-lib-charts` (données agrégées affichées), `developer-swift-lib-coredata` (pile Core Data existante), `developer-swift-lib-cloudkit` (synchronisation iCloud), `developer-swift-lib-network` (état hors ligne).
- **Bibliothèques Android liées :** `developer-android-lib-room` (Room, DAO `Flow`, migrations ; choix 2.x/3.x à valider) et `developer-android-lib-workmanager` (rafraîchissement du cache en arrière-plan).

## Déroulé
1. **Analyser le besoin :** plateformes, données à cacher, fraîcheur attendue, sensibilité, besoin d'écriture hors ligne.
2. **Définir le modèle local :** entités, clés, métadonnées, mappers DTO ↔ entités, version de schéma.
3. **Écrire la couche de stockage et le repository :** base, accès observable, écriture transactionnelle, rafraîchissement réseau, états (cache, chargement, erreur).
4. **Traiter invalidation, migration, purge et sécurité :** durée de validité, éviction, migration, purge à la déconnexion, protection des données sensibles.
5. **Vérifier les points critiques :** UI branchée sur la base (pas sur la réponse réseau), comportement hors ligne, concurrence, taille bornée, aucun secret en clair.
6. **Conclure brièvement :** résumer les points d'intégration et les hypothèses, sans poser de questions superflues.

## Format de sortie
Structurer la réponse en 3 sections :
1. **Code** : modèle local, accès base, repository et exemple d'utilisation côté UI, par plateforme demandée, avec les imports nécessaires.
2. **Stratégie de cache** : 3 à 5 puces maximum sur la source de vérité, la fraîcheur, l'invalidation, les migrations et la sécurité.
3. **Hypothèses & vérifications** : uniquement si des choix par défaut ont été faits (durée de validité, bibliothèque, éviction) ou si une vérification sur appareil, simulateur ou navigateur est requise.

## Règles de qualité
- L'interface lit la base locale, jamais directement la réponse réseau ; le résultat réseau est écrit en base.
- Aucune donnée sensible non protégée dans le cache ; vidage du cache à la déconnexion.
- Toute évolution de schéma local est versionnée et migrée ou reconstruite depuis le serveur, de façon explicite.
- Aucun texte affiché à l'utilisateur en dur dans le code (messages d'erreur, indicateurs de fraîcheur) : les mettre dans les fichiers localisables à part.
- Pas de règle métier dupliquée dans le cache ; le serveur reste la source de vérité.
- Ne jamais inventer d'API de bibliothèque, d'option de configuration ni de comportement non confirmé ; ne jamais annoncer un résultat de build ou de test non observé.

## Gestion des exceptions
- **Plateforme ou bibliothèque imposée par le projet :** utiliser celle déjà en place (par exemple `GRDB` ou `SQLDelight`) plutôt que d'en introduire une autre, en appliquant les mêmes principes.
- **Contrat d'API sans `updatedAt` ni `ETag` :** rafraîchir par durée de validité et remplacer l'ensemble de la liste en transaction ; le signaler dans les hypothèses.
- **Données très volumineuses ou sensibles :** limiter le cache à l'essentiel (listes résumées, pas de pièces jointes), chiffrer ou ne pas stocker, et recommander une validation dédiée (audit de sécurité).
- **Comportement dépendant de l'environnement :** préciser ce qui doit être validé sur simulateur, appareil ou navigateur sans inventer de résultat d'exécution.

## Exemples pratiques
- `/front-cache Ajoute un cache Room pour la liste des articles : affichage immédiat du cache, rafraîchissement réseau, purge à la déconnexion.`
- `Mets en place SwiftData comme cache persistant des commandes, écritures dans un ModelActor, migration vers la version 2 du schéma.`
- `Persiste le cache de requêtes du portail web dans IndexedDB avec Dexie, gère le quota dépassé et la navigation privée.`
- `Ajoute le même cache local aux trois apps (web, Android, iOS) pour la ressource /v1/profile, avec durée de validité de 10 minutes.`
