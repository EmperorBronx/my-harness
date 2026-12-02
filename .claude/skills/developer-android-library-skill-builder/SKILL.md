---
name: building-android-library-skills
description: Creates a reusable skill for an official Android/Jetpack/Google library by reading its official documentation, then propagates the new skill to the repository's agents, routing skills and docs. Use when a feature needs an Android library (Maps Compose, Play Services Location, Play Billing, Glance, Media3, CameraX, WorkManager, Health Connect, etc.) that has no dedicated skill yet, or when an existing library skill must be refreshed.
---

# Building Android Library Skills

## Objectif principal
Transformer la documentation officielle d'une bibliothèque Android (AndroidX/Jetpack, SDK Android, Google Play Services) en une skill `developer-android-lib-<nom>` actionnable par `developer-android`, puis la référencer partout où les agents et skills du dépôt en ont besoin.

## Déclencheurs
Activer cette skill lorsque :
- Une fonctionnalité demande une bibliothèque (ex. `Maps Compose`, `Play Services Location`, `Play Billing`, `Glance`, `Media3`, `CameraX`, `WorkManager`, `Health Connect`, `Credential Manager`) pour laquelle aucune skill `developer-android-lib-*` n'existe.
- Une skill de bibliothèque existante est obsolète (nouvelle version d'Android/AndroidX, API dépréciée).
- Le manager ou `developer-android` demande d'« ajouter / mettre à jour une skill pour la bibliothèque X ».

## Données d'entrée
- **Obligatoire :** la bibliothèque (ou la fonctionnalité à couvrir, pour en déduire la bibliothèque).
- **Optionnel :** `minSdk`/`compileSdk` visés, version de Kotlin/Compose, cas d'usage précis, contraintes du projet.

## Instructions de fonctionnement
- **Périmètre :** bibliothèques officielles Google/Android (AndroidX, Jetpack, SDK, Play Services). Une dépendance tierce (Retrofit, Coil, Mapbox, etc.) est hors périmètre : la signaler au manager, la décision revient à l'utilisateur.
- **Convention de nommage :** dossier `.claude/skills/developer-android-lib-<bibliotheque-en-kebab-case>/SKILL.md` (ex. `developer-android-lib-maps-compose`) ; champ `name` en forme gérondive anglaise (ex. `using-maps-compose-in-android`), `description` en anglais à la troisième personne avec « Use when… », corps en français, comme les autres skills du dépôt.
- **Sources :** developer.android.com et documentation de référence en priorité, puis notes de version AndroidX, Google Maven et exemples officiels, puis outils de documentation MCP (Context7) ; sources tierces seulement en complément. Consigner URL et date de consultation.
- **Gabarit du corps de la skill créée :**
  1. `# Titre`, **Objectif principal**, **Déclencheurs**, **Données d'entrée**.
  2. **Disponibilité** : coordonnées Gradle (groupe:artefact), version stable consultée, `minSdk`, déclaration dans le catalogue `libs.versions.toml`, permissions et entrées `AndroidManifest.xml`, clés d'API ou configuration requises (sans jamais écrire de secret).
  3. **Instructions de fonctionnement** : API essentielles (confirmées par la doc), usage idiomatique en Kotlin (coroutines, `Flow`, `suspend`), intégration Jetpack Compose (état hissé, effets, cycle de vie), gestion d'erreurs, accessibilité (TalkBack), confidentialité et permissions à l'exécution.
  4. **Déroulé**, **Format de sortie**, **Règles de qualité** (cache local d'abord pour les données distantes, textes dans `strings.xml`, aucune règle métier dupliquée côté client, aucune API inventée), **Gestion des exceptions** (API dépréciées, émulateur vs appareil, absence de Play Services, permission refusée), **Exemples pratiques**.
  5. **Sources** : liste des URL consultées, date, version d'Android/AndroidX de référence.
- **Pas de doublon :** si une skill couvre déjà la bibliothèque, la mettre à jour.
- **Sobriété :** une skill = une bibliothèque (ou une famille indissociable). Contenu concis, orienté usage.

## Déroulé
1. Vérifier l'absence de skill existante (Glob `.claude/skills/developer-android-lib-*`).
2. **Classer la bibliothèque par type** (voir « Classification par type » dans la checklist) : l'agent `developer-android-libs-<type>` correspondant en est responsable.
3. Lire la documentation officielle, relever API, version, permissions, pièges.
4. Rédiger `SKILL.md` selon le gabarit ; marquer « à vérifier » tout point non confirmé.
5. **Propager** selon la checklist ci-dessous.
6. Relire, contrôler les liens et noms (Glob), signaler au manager que le graphe est à mettre à jour (le manager décide, via l'agent `graphify`).

## Checklist de propagation
Pour chaque fichier, ajouter une seule ligne dans le format existant :
- `.claude/agents/developer-android.md` : ligne dans le tableau « Skills à charger » (besoin, skill, fichier).
- `.claude/skills/developer-android-manager/SKILL.md` : entrée dans le référentiel (nom `name` de la skill et usage) et dans les règles de qualité (liste des noms exacts).
- `.claude/agents/manager.md` : aucun changement par bibliothèque (les agents `developer-android-libs-<type>` y sont déjà déclarés) ; ne modifier que si le routage change.
- **Classification par type** : rattacher la bibliothèque à un seul agent responsable : `developer-android-libs-security` (biometric, credentials, keystore, play-integrity), `-data` (room, datastore, backup-blockstore, workmanager), `-media` (media3, camerax, photo-picker, pdf), `-intelligence` (ml-kit, litert-genai), `-device` (localisation, maps, capteurs, Bluetooth, nearby, connectivité, haptique, arcore, device-providers), `-system` (glance, live-updates, notifications, shortcuts, sharing, custom-tabs, webview, navigation-compose), `-commerce-health` (play-billing, google-wallet, health-connect). Ajouter la skill au tableau « Skills à charger » de cet agent et à la ligne de routage de `developer-android-manager` ; si aucun type ne convient, le signaler au manager.
- `docs/skills.md` : ligne dans le tableau des skills Android (lien, `name`, commande, description).
- `docs/agents.md` : compléter la colonne des skills de `developer-android` seulement si le motif `developer-android-lib-*` n'y figure pas encore.
- **Selon le périmètre de la bibliothèque** (à décider, à justifier dans le compte rendu) : `security-mobile-audit` (permissions, données sensibles, réseau), `developer-android-test` (API testable ou mockable), `developer-android-params` (permissions, feature flags, configuration), `developer-front-cache` (persistance), `tester-mobile-*` ou `designer-android-design` (conventions Material 3 propres à la bibliothèque), `developer-android-jetpack-compose` (composants Compose).

## Format de sortie
1. **Skill créée ou mise à jour** : chemin, bibliothèque, version et `minSdk`, sources.
2. **Fichiers propagés** : liste des fichiers modifiés avec la ligne ajoutée.
3. **Limites** : points « à vérifier », exemples non compilés, API dépréciées.

## Règles de qualité
- Aucune API, signature, version, coordonnée Gradle ou permission non confirmée par une source consultée.
- Mises à jour minimales des fichiers existants, formats respectés, français correct.
- Ne jamais ajouter de dépendance tierce : hors périmètre, à signaler au manager.

## Gestion des exceptions
- **Documentation inaccessible ou rendue en JavaScript :** utiliser un outil de documentation MCP ou une source alternative officielle ; sinon créer la skill avec les seuls éléments confirmés et marquer le reste « à vérifier ».
- **Bibliothèque tierce :** ne pas créer la skill, le signaler au manager.
- **Bibliothèque dépendant des Google Play Services :** documenter l'alternative AOSP ou le comportement sans Play Services si confirmé.

## Exemples pratiques
- `Crée la skill pour Maps Compose (carte, marqueurs, caméra) et mets à jour les agents.`
- `Mets à jour la skill developer-android-lib-play-billing après la sortie de la nouvelle version de Play Billing.`
