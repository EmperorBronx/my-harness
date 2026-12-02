---
name: decomposing-cross-functional-tasks
description: Decomposes complex product or engineering tasks into ordered, actionable subtasks routed to specialized UI/UX Design, Swift (iOS), Android (Kotlin), Web front-end (Node.js/TypeScript) and Node.js back-end development, and Web/Mobile QA testing skills. Use when breaking down multi-disciplinary features, planning cross-platform workflows, or orchestrating design, development, and testing tasks.
---

# Decomposing Cross-Functional Tasks

## Objectif principal
Décomposer une tâche complexe ou transversale en sous-tâches claires, ordonnées et indépendantes, en assignant à chacune la skill spécialisée appropriée parmi les domaines **Design**, **Développement Swift (iOS)**, **Développement Android (Kotlin)**, **Développement Web Front**, **Développement Backend Node.js**, **Base de données**, **Cybersécurité** et **Tests / Audits Web & Mobile**, avec ses entrées, livrables et dépendances.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De découper ou décomposer une tâche, une fonctionnalité ou un besoin produit en plusieurs sous-tâches techniques et design.
- D'organiser un travail impliquant plusieurs expertises (Design UI/UX, développement Swift/iOS, développement Android, développement Web front, développement backend Node.js, tests/audits Web et Mobile).
- De planifier l'ordre d'exécution et le routage vers les bonnes skills spécialisées à partir d'un brief, d'une user story ou d'une spécification.
- D'utiliser `/decompose-task` ou de demander « décompose cette tâche / découpe ce besoin en sous-tâches Swift, Android, Web, Design et Test... ».

## Données d'entrée
- **Obligatoire :** La description de la tâche globale, de la fonctionnalité ou du problème à décomposer.
- **Optionnel (à utiliser directement si fourni) :** Périmètre cible (iOS, Android, Web ou cross-plateforme), contraintes techniques (Swift 6, SwiftUI, Kotlin, Jetpack Compose, HTML/CSS, Node.js), maquettes ou spécifications existantes, environnements (`local`, `dev`, `staging`, `prod`), priorité ou livrables attendus.

## Instructions de fonctionnement
- **Catalogue de routage des skills disponibles :**
  - **Design (Mobile & Web) :**
    - `designing-iphone-ios-apps` : conception d'écrans, parcours et composants iOS/iPhone conformes aux Human Interface Guidelines.
    - `designing-android-apps` : conception d'interfaces et de flux Android conformes à Material Design 3.
    - `creating-html-web-design` : conception de designs, pages et composants web responsives et sémantiques en HTML/CSS.
    - `designing-mobile-information-architecture-and-flows` : architecture d'information, onboarding, recherche, formulaires et tunnels d'action mobiles.
    - `designing-mobile-touch-ergonomics` : zones du pouce, cibles tactiles, *Safe Areas*, orientation et clavier virtuel.
    - `designing-mobile-accessibility` : accessibilité mobile (contraste, texte dynamique, lecteurs d'écran).
    - `specifying-mobile-prototypes-and-dev-qa-handoff` : spécifications, prototypes et passation Dev/QA avec cas limites.
  - **Développement Swift (iOS / Swift 6) :**
    - `choosing-swift-architecture` : choix et structuration de l'architecture Swift (`MVVM`, `TCA`, `Clean Architecture`, modularisation `SPM`, etc.).
    - `building-swift6-ios-models` : conception de la couche modèle Swift 6 (`Sendable`, `Codable` DTO, `SwiftData`, invariants, mappers).
    - `building-swift6-network-layer` : implémentation de la couche réseau Swift 6 (`URLSession` `async/await`, gestion HTTP, erreurs typées).
    - `managing-swift-app-settings-and-schemas` : gestion des paramètres (`@AppStorage`, `UserDefaults`), configurations d'environnement et migrations de schémas.
    - `swiftui-ios-developer` : création, découpage, refactoring et optimisation de vues et écrans SwiftUI (états UI, `#Preview`, accessibilité).
    - `converting-html-design-to-swiftui` : conversion d'une maquette/fichier HTML en vue SwiftUI native.
    - `building-swiftui-animations` : création d'animations et transitions SwiftUI conformes aux guidelines mobiles et `Reduce Motion`.
    - `writing-swift-6-code` : écriture ou migration de code Swift 6 générique avec sécurité stricte de la concurrence.
    - `ensuring-swift-quality-performance-and-apple-ecosystem` : tests `SwiftTesting`/`XCTest`, diagnostic de performance, HIG/accessibilité, workflow Xcode et distribution.
    - `delivering-ios-apps-to-testflight-and-app-store` : signature, CI/CD, TestFlight, soumission App Store.
    - `selecting-swift-development-skills` : aiguillage fin si une sous-tâche Swift nécessite un arbitrage supplémentaire.
  - **Développement Android (Kotlin / Jetpack Compose) :**
    - `choosing-android-architecture` : choix et structuration de l'architecture Android (`MVVM`, `MVI`, `Clean Architecture`, multi-module Gradle, `Hilt`).
    - `building-android-models` : conception de la couche modèle Android (`data class` immuables, DTO `@Serializable`, `Room`/`DataStore`, mappers).
    - `building-android-network-layer` : implémentation de la couche réseau Android (`Retrofit`/`Ktor`, coroutines, erreurs typées).
    - `managing-android-app-settings-and-schemas` : gestion des paramètres (`DataStore`), flavors, secrets Keystore et migrations Room.
    - `building-jetpack-compose-screens` : création, découpage et refactoring d'écrans Jetpack Compose (état, `ViewModel`, `@Preview`, accessibilité).
    - `converting-html-design-to-jetpack-compose` : conversion d'une maquette/fichier HTML en composable Jetpack Compose.
    - `building-jetpack-compose-animations` : création d'animations et transitions Compose conformes à Material 3 et à la réduction d'animations.
    - `writing-idiomatic-kotlin-code` : écriture ou migration de code Kotlin avec coroutines, `StateFlow` et annulation structurée.
    - `ensuring-android-quality-performance-and-google-ecosystem` : tests JUnit/Compose UI Test, diagnostic *Android Profiler*, Material 3/TalkBack, Gradle et Google Play.
    - `delivering-android-apps-to-google-play` : signature, AAB, CI/CD, pistes Google Play, déploiement par étapes.
    - `selecting-android-development-skills` : aiguillage fin si une sous-tâche Android nécessite un arbitrage supplémentaire.
  - **Développement Web Front (agent `developer-nodejs-front`) :**
    - `creating-html-web-design` : maquettes et interfaces HTML/CSS sémantiques et responsives (design, agent `designer`).
    - `choosing-web-frontend-architecture` : choix du rendu (SPA/SSR/SSG), du framework, de l'état et de la structure front.
    - `building-web-frontend-ui` : composants, pages, formulaires, routage et accessibilité.
    - `writing-strict-typescript-for-web` : TypeScript strict, unions, asynchronisme, migration JS → TS.
    - `building-web-frontend-api-client` : client d'API typé, authentification, cache et pagination côté navigateur.
    - `managing-web-frontend-settings-and-config` : variables d'environnement, configuration typée, feature flags, stockage navigateur.
    - `building-web-animations` : transitions et animations web performantes avec `prefers-reduced-motion`.
    - `converting-html-design-to-web-components` : conversion d'une maquette HTML/CSS en composants.
    - `ensuring-web-frontend-quality-and-performance` : tests de composants et E2E, accessibilité, Core Web Vitals, build.
    - `delivering-web-frontend-releases` : CI/CD, hébergement, prévisualisations, cache/CDN, retour arrière.
    - `managing-local-cache-database` : base locale persistante servant de cache, commune au web (`IndexedDB`), à Android (`Room`) et à iOS (`SwiftData`) ; à rattacher aux sous-tâches Swift, Android et Web front qui affichent des données distantes.
  - **Développement Backend Node.js (agent `developer-nodejs-back`) :**
    - `architecting-nodejs-applications` : architecture backend Node.js (monolithe modulaire, couches, hexagonal, injection de dépendances).
    - `building-nodejs-mobile-api` : développement d'endpoints et de logique serveur Node.js pour API REST/JSON (clients mobiles et web).
    - `building-nodejs-data-layer` : accès aux données côté code (ORM, repositories, transactions), à partir du schéma de `developer-database`.
    - `ensuring-nodejs-backend-quality-and-operations` : tests d'API, sécurité, performance, observabilité, Docker et CI/CD.
    - `delivering-nodejs-backend-releases` : Docker, CI/CD, stratégie de déploiement, ordre migrations/application.
    - `selecting-nodejs-development-skills` : aiguillage fin entre skills Node.js back et front.
  - **Base de données (agent `developer-database`, à placer avant le backend dans l'ordre des tâches) :**
    - `modeling-database-schemas` : modèle de données, choix du SGBD, schéma et contraintes.
    - `writing-and-optimizing-sql` : requêtes, plans d'exécution, index, transactions.
    - `managing-database-migrations` : migrations sans interruption, backfill, seeds.
    - `operating-and-securing-databases` : sauvegardes, restauration, accès, réplication, supervision.
    - `delivering-database-changes` : exécution des migrations en CI/CD, promotion par environnement, retour arrière.
    - `selecting-database-development-skills` : aiguillage fin entre skills base de données.
    - `managing-mobile-and-server-environments` : environnements local/dev/staging/prod côté mobile et serveur (schémas, flavors, configuration, secrets).
  - **Cybersécurité (agent `security`, après l'implémentation et avant la livraison, quand `deciding-and-managing-security-audits` le juge nécessaire) :**
    - `modeling-security-threats` : modèle de menaces, surface d'attaque, plan d'audit.
    - `auditing-mobile-app-security` : audit des apps iOS et Android (OWASP MASVS).
    - `auditing-web-frontend-security` : audit du front web (XSS, CSP, sessions, secrets de bundle).
    - `auditing-api-and-backend-security` : audit des API et backends Node.js (OWASP API Top 10).
    - `auditing-supply-chain-and-secrets` : audit des dépendances, secrets, CI/CD et conteneurs.
    - `auditing-data-security-and-privacy` : audit des bases de données, données personnelles et RGPD.
    - `selecting-security-audit-skills` : choix des audits et consolidation des constats.
    - `deciding-and-managing-security-audits` : décision, cadrage et suivi d'un audit (pilotage).
  - **Tests & Audits Web et Mobile :**
    - `comparing-mobile-app-behavior-to-requirements` : vérification de conformité entre spécifications/critères d'acceptation et comportement observé.
    - `analyzing-mobile-app-defects` : diagnostic de crashs, blocages, régressions, problèmes d'état, de cycle de vie, de réseau ou de mémoire sur application mobile iOS/Android.
    - `auditing-mobile-app-ui-flaws` : audit des défauts visuels, de hiérarchie et d'ergonomie tactile sur mobile.
    - `auditing-mobile-app-ux` : audit des frictions de parcours, navigation et états utilisateur sur mobile.
    - `analyzing-web-app-defects` : diagnostic de bugs fonctionnels, erreurs JS/TS, échecs réseau ou régressions sur application web.
    - `auditing-web-app-ui-flaws` : audit des défauts visuels, responsive et accessibilité WCAG/contraste sur application web.
    - `auditing-web-app-ux` : audit des frictions de parcours, formulaires et navigation sur application web.
- **Règles de décomposition et d'ordonnancement :**
  - Ne solliciter **que** les domaines et skills réellement pertinents pour la tâche demandée (ne pas créer de sous-tâches artificielles si un domaine est hors périmètre).
  - Ordonner les sous-tâches selon le flux logique de production : **1. Cadrage & Design** → **2. Architecture, Modèles & Contrats API** → **3. Implémentation (Swift / Android / Web)** → **4. Audits UI/UX & Vérification / Tests**.
  - Identifier explicitement les tâches parallélisables (ex. développement SwiftUI, Jetpack Compose et Web une fois le design et le contrat API définis) et les dépendances bloquantes.
  - **Règles métiers et données côté serveur :** quand c'est possible, rattacher les règles métiers, les validations, les calculs et le stockage aux sous-tâches Base de données et Backend Node.js (placées avant les clients), et limiter les sous-tâches iOS, Android et Web front à l'affichage, à la saisie et à l'appel de l'API. Ne pas créer de sous-tâche client qui réimplémente une règle métier ; si une règle reste côté client (hors ligne, latence, confort de saisie), l'indiquer comme exception dans « Hypothèses & Hors périmètre » et maintenir la validation serveur.
  - **Cache local côté client :** quand c'est possible, prévoir dans les sous-tâches iOS, Android et Web front le stockage local des données et l'affichage du cache en attendant le résultat des requêtes (le serveur reste la source de vérité), avec invalidation et comportement en cas d'échec réseau ; rattacher cela aux skills réseau/client d'API et le reprendre dans les critères d'acceptation.
  - Pour les tests automatisés, rattacher la sous-tâche à `ensuring-swift-quality-performance-and-apple-ecosystem` ou `ensuring-android-quality-performance-and-google-ecosystem` selon la plateforme.
  - Ne jamais inventer de skill absente du catalogue ci-dessus.

## Déroulé
1. **Analyser la tâche globale :** Identifier l'objectif métier/technique, les plateformes concernées (iOS/Swift, Android/Kotlin, Web, API) et les contraintes explicites ou implicites.
2. **Identifier les domaines impliqués :** Filtrer les pôles nécessaires parmi Design, Développement Swift, Développement Android, Développement Web Front, Développement Backend Node.js, Base de données, Cybersécurité et Tests/Audits Web & Mobile.
3. **Découper en sous-tâches atomiques :** Créer des sous-tâches unitaires ayant chacune un objectif clair, une skill cible unique (ou principale), des données d'entrée et un livrable vérifiable.
4. **Ordonner et lier les dépendances :** Numéroter les étapes séquentielles, signaler les tâches exécutables en parallèle et indiquer les points de passage (handoffs) entre Design, Dev et QA.
5. **Conclure brièvement :** Fournir le premier prompt prêt à copier-coller pour démarrer immédiatement la première sous-tâche, sans poser de questions superflues.

## Format de sortie
Toujours structurer la réponse en 4 sections :
1. **Vue d'ensemble & Stratégie de découpage** : périmètre couvert, pôles mobilisés et logique d'ordonnancement (3 à 5 puces maximum).
2. **Plan de sous-tâches ordonné** : pour chaque sous-tâche (`T1`, `T2`, etc.), préciser :
   - **Domaine & Skill cible** : nom exact de la skill du catalogue.
   - **Objectif & Livrable** : ce qui doit être produit.
   - **Dépendances & Entrées requises** : prérequis (ex. « Aucune » ou « Dépend de T1 ») et éléments nécessaires.
   - **Prompt prêt à l'emploi** : commande courte pour lancer immédiatement cette sous-tâche.
3. **Parallélisation & Points de contrôle** : quelles tâches peuvent avancer en parallèle et quels jalons valider avant de passer aux tests/audits.
4. **Hypothèses & Hors périmètre** : uniquement si des choix par défaut ont été pris face à un brief incomplet (3 puces maximum).

## Règles de qualité
- Employer exclusivement les noms exacts des skills du catalogue (`designing-iphone-ios-apps`, `designing-android-apps`, `creating-html-web-design`, `designing-mobile-information-architecture-and-flows`, `designing-mobile-touch-ergonomics`, `designing-mobile-accessibility`, `specifying-mobile-prototypes-and-dev-qa-handoff`, `choosing-swift-architecture`, `building-swift6-ios-models`, `building-swift6-network-layer`, `managing-swift-app-settings-and-schemas`, `swiftui-ios-developer`, `converting-html-design-to-swiftui`, `building-swiftui-animations`, `writing-swift-6-code`, `ensuring-swift-quality-performance-and-apple-ecosystem`, `selecting-swift-development-skills`, `choosing-android-architecture`, `building-android-models`, `building-android-network-layer`, `managing-android-app-settings-and-schemas`, `building-jetpack-compose-screens`, `converting-html-design-to-jetpack-compose`, `building-jetpack-compose-animations`, `writing-idiomatic-kotlin-code`, `ensuring-android-quality-performance-and-google-ecosystem`, `selecting-android-development-skills`, `architecting-nodejs-applications`, `building-nodejs-mobile-api`, `building-nodejs-data-layer`, `ensuring-nodejs-backend-quality-and-operations`, `modeling-database-schemas`, `writing-and-optimizing-sql`, `managing-database-migrations`, `operating-and-securing-databases`, `selecting-database-development-skills`, `modeling-security-threats`, `auditing-mobile-app-security`, `auditing-web-frontend-security`, `auditing-api-and-backend-security`, `auditing-supply-chain-and-secrets`, `auditing-data-security-and-privacy`, `selecting-security-audit-skills`, `deciding-and-managing-security-audits`, `delivering-ios-apps-to-testflight-and-app-store`, `delivering-android-apps-to-google-play`, `delivering-web-frontend-releases`, `delivering-nodejs-backend-releases`, `delivering-database-changes`, `selecting-nodejs-development-skills`, `choosing-web-frontend-architecture`, `building-web-frontend-ui`, `writing-strict-typescript-for-web`, `building-web-frontend-api-client`, `managing-web-frontend-settings-and-config`, `building-web-animations`, `converting-html-design-to-web-components`, `ensuring-web-frontend-quality-and-performance`, `managing-mobile-and-server-environments`, `managing-local-cache-database`, `comparing-mobile-app-behavior-to-requirements`, `analyzing-mobile-app-defects`, `auditing-mobile-app-ui-flaws`, `auditing-mobile-app-ux`, `analyzing-web-app-defects`, `auditing-web-app-ui-flaws`, `auditing-web-app-ux`).
- Vérifier avant de rendre le plan qu'aucune règle métier n'est confiée à un client alors qu'elle peut vivre côté serveur, et rappeler cette contrainte dans le « Prompt prêt à l'emploi » des sous-tâches clientes concernées.
- Garantir que chaque sous-tâche est suffisamment petite pour être exécutée en une seule session avec la skill cible.
- Rester concis, structuré et directement actionnable.

## Gestion des exceptions
- **Tâche mono-domaine (ex. uniquement Swift, uniquement Android ou uniquement Web) :** Ne générer des sous-tâches que pour le domaine concerné et les tests associés, sans forcer les autres pôles.
- **Brief très vague ou ambitieux :** Formuler un découpage MVP réaliste en explicitant les hypothèses dans la section dédiée plutôt que de bloquer.
- **Besoin hors catalogue (ex. base de données avancée, infrastructure cloud) :** Signaler brièvement la limite du catalogue et rattacher la partie la plus proche (ex. contrat API via `building-nodejs-mobile-api`) en recommandant une validation dédiée.

## Exemples pratiques
- `/decompose-task Développer une fonctionnalité de réservation de créneaux disponible sur l'app iOS SwiftUI, l'app Android Jetpack Compose et le portail Web, avec maquettes, animations de confirmation et recette complète.`
- `Décompose la création d'un module de profil utilisateur (design HTML converti en SwiftUI et en Jetpack Compose, modèles Swift 6 et Android, API Node.js et audits UI/UX Web et Mobile).`
- `Découpe cette tâche : corriger un bug d'affichage et de synchronisation du panier entre le site web et les applications iPhone et Android.`
