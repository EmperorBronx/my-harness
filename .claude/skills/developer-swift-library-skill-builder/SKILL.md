---
name: building-swift-library-skills
description: Creates a reusable skill for a native Apple/Swift framework by reading its official documentation, then propagates the new skill to the repository's agents, routing skills and docs. Use when a feature needs a native library (MapKit, StoreKit, WidgetKit, AVFoundation, Charts, etc.) that has no dedicated skill yet, or when an existing library skill must be refreshed.
---

# Building Swift Library Skills

## Objectif principal
Transformer la documentation officielle d'un framework natif Apple en une skill `developer-swift-lib-<nom>` actionnable par `developer-swift`, puis référencer cette skill partout où les agents et skills du dépôt en ont besoin.

## Déclencheurs
Activer cette skill lorsque :
- Une fonctionnalité demande un framework natif (ex. `MapKit`, `CoreLocation`, `StoreKit`, `WidgetKit`, `AVFoundation`, `Charts`, `UserNotifications`, `HealthKit`) pour lequel aucune skill `developer-swift-lib-*` n'existe.
- Une skill de bibliothèque existante est obsolète (nouvelle version d'iOS/Xcode, API dépréciée).
- Le manager ou `developer-swift` demande d'« ajouter / mettre à jour une skill pour la bibliothèque X ».

## Données d'entrée
- **Obligatoire :** le framework (ou la fonctionnalité à couvrir, pour en déduire le framework).
- **Optionnel :** version minimale d'iOS/Swift visée, cas d'usage précis, contraintes du projet.

## Instructions de fonctionnement
- **Convention de nommage :** dossier `.claude/skills/developer-swift-lib-<framework-en-kebab-case>/SKILL.md` (ex. `developer-swift-lib-mapkit`) ; champ `name` en forme gérondive anglaise (ex. `using-mapkit-in-swift`), `description` en anglais à la troisième personne avec « Use when… », corps en français, comme les autres skills du dépôt.
- **Sources :** documentation Apple en priorité, puis notes de version et sessions WWDC, puis outils de documentation MCP ; sources tierces seulement en complément. Consigner URL et date de consultation.
- **Gabarit du corps de la skill créée :**
  1. `# Titre`, **Objectif principal**, **Déclencheurs**, **Données d'entrée**.
  2. **Disponibilité** : framework, version minimale d'iOS/macOS/etc., import, éventuelle capacité Xcode (*Signing & Capabilities*), clés `Info.plist` et permissions à déclarer (textes d'usage localisables).
  3. **Instructions de fonctionnement** : types et API essentiels (confirmés par la doc), usage idiomatique en **Swift 6** (isolation `@MainActor`, `Sendable`, `async/await`), intégration SwiftUI, gestion d'erreurs, accessibilité, confidentialité.
  4. **Déroulé**, **Format de sortie**, **Règles de qualité** (cache local d'abord pour les données distantes, textes dans `Localizable.xcstrings`, aucune règle métier dupliquée côté client, aucune API inventée), **Gestion des exceptions** (API dépréciées, simulateur vs appareil, permission refusée), **Exemples pratiques**.
  5. **Sources** : liste des URL consultées, date, version d'OS/Xcode de référence.
- **Pas de doublon :** si une skill couvre déjà le framework, la mettre à jour.
- **Sobriété :** une skill = un framework (ou une famille indissociable). Garder le contenu concis, orienté usage.

## Déroulé
1. Vérifier l'absence de skill existante (Glob `.claude/skills/developer-swift-lib-*`) et **classer le framework par type** : `security`, `data`, `media`, `intelligence`, `device`, `system` ou `commerce-health` (voir la table de routage de `developer-swift-manager`) ; l'agent responsable est `developer-swift-libs-<type>`, dont la liste de skills et la table de routage sont à compléter. Aucun type adapté : le signaler au manager.
2. Lire la documentation officielle, relever API, disponibilité, permissions, pièges.
3. Rédiger `SKILL.md` selon le gabarit ; marquer « à vérifier » tout point non confirmé.
4. **Propager** selon la checklist ci-dessous.
5. Relire, contrôler les liens et noms (Glob), signaler au manager que le graphe est à mettre à jour (le manager décide, via l'agent `graphify`).

## Checklist de propagation
Pour chaque fichier, ajouter une seule ligne dans le format existant :
- `.claude/agents/developer-swift.md` : ligne dans le tableau « Skills à charger » (besoin, skill, fichier).
- `.claude/skills/developer-swift-manager/SKILL.md` : entrée dans le référentiel (nom `name` de la skill et usage) et dans les règles de qualité (liste des noms exacts).
- `.claude/agents/manager.md` : aucun changement par bibliothèque (les 7 agents `developer-swift-libs-<type>` y sont déjà déclarés) ; ne modifier que si le routage change.
- `docs/skills.md` : ligne dans le tableau des skills Swift (lien, `name`, commande, description).
- `docs/agents.md` : compléter la colonne des skills de `developer-swift` seulement si le motif `developer-swift-lib-*` n'y figure pas encore.
- **Selon le périmètre de la bibliothèque** (à décider, à justifier dans le compte rendu) : `security-mobile-audit` (permissions, données sensibles, réseau), `developer-swift-test` (API testable ou mockable), `developer-swift-params` (permissions, feature flags, configuration), `developer-front-cache` (persistance), `tester-mobile-*` ou `designer-ios-design` (conventions HIG propres au framework), `developer-swift-ui-ios` (composants SwiftUI).

## Format de sortie
1. **Skill créée ou mise à jour** : chemin, framework, version minimale, sources.
2. **Fichiers propagés** : liste des fichiers modifiés avec la ligne ajoutée.
3. **Limites** : points « à vérifier », exemples non compilés, API dépréciées.

## Règles de qualité
- Aucune API, signature, version ou clé `Info.plist` non confirmée par une source consultée.
- Mises à jour minimales des fichiers existants, formats respectés, français correct.
- Ne jamais ajouter de dépendance tierce : hors périmètre, à signaler au manager.

## Gestion des exceptions
- **Documentation inaccessible ou rendue en JavaScript :** utiliser un outil de documentation MCP ou une source alternative officielle ; sinon créer la skill avec les seuls éléments confirmés et marquer le reste « à vérifier ».
- **Framework non natif :** ne pas créer la skill, le signaler au manager.
- **Framework couvrant plusieurs plateformes :** documenter iOS d'abord, mentionner les différences macOS/watchOS/visionOS seulement si confirmées.

## Exemples pratiques
- `Crée la skill pour MapKit (cartes SwiftUI, annotations, recherche de lieux) et mets à jour les agents.`
- `Mets à jour la skill developer-swift-lib-storekit après la sortie d'iOS 27.`
