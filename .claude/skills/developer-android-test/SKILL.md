---
name: ensuring-android-quality-performance-and-google-ecosystem
description: Guides Android developers on unit and integration testing (JUnit, coroutines test, Compose UI Test, Espresso), defect and performance diagnostics (Android Profiler, memory leaks, recomposition, ANR), Material Design 3 and accessibility (TalkBack, Font Scaling, reduced motion), and Gradle build, signing, and Google Play distribution workflows. Use when writing tests, debugging defects or performance bottlenecks, auditing Material 3/accessibility, or handling Gradle builds, signing, and Play Console/internal testing distribution.
---

# Ensuring Android Quality, Performance & Google Ecosystem

## Objectif principal
Garantir la qualité, la fluidité et la conformité à l'écosystème Google d'une application ou d'un module Android en couvrant les tests unitaires et d'intégration (JUnit, `kotlinx-coroutines-test`, Compose UI Test, Espresso), le diagnostic des défauts et performances, *Material Design 3* et l'accessibilité (*TalkBack*, *Font Scaling*, réduction d'animations), ainsi que le workflow Gradle et de distribution Google Play.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- D'écrire, structurer ou corriger des tests unitaires ou d'intégration Android (JUnit, MockK, Turbine, `runTest`, Compose UI Test, Espresso).
- De diagnostiquer un défaut, un bug, une fuite mémoire (LeakCanary), un *ANR*, une lenteur UI/scroll, une recomposition excessive ou un problème de performance sur une app/bibliothèque Android.
- De vérifier ou corriger le respect de *Material Design 3* ou l'accessibilité (*TalkBack*, *Font Scaling*, contrastes, cibles tactiles, réduction d'animations).
- De structurer, dépanner ou sécuriser le workflow Gradle (`build.gradle.kts`, `buildTypes`, flavors, version catalogs, tests en CI, signature/keystore, App Bundle `.aab`, R8/ProGuard) et la distribution (*Google Play Console*, pistes interne/fermée/ouverte/production).
- D'utiliser `/android-qa-release` ou de demander « tests Android / diagnostic performance Compose / accessibilité TalkBack / build Gradle et distribution Google Play... ».

## Données d'entrée
- **Obligatoire :** Le contexte technique, le code/log/écran/configuration concerné ou l'objectif qualité/performance/distribution à traiter.
- **Optionnel (à utiliser directement si fourni) :** `minSdk` / `targetSdk`, versions Kotlin/Compose/Gradle (AGP), framework de test (JUnit 4/5, Espresso, Compose UI Test), stack UI (Jetpack Compose / XML Views), traces/logs/métriques (Logcat, Profiler, *Macrobenchmark*), canal de distribution (piste interne, fermée, production).

## Instructions de fonctionnement
- **Tests unitaires et d'intégration (JUnit / Compose UI Test / Espresso) :**
  - Privilégier des tests unitaires locaux (JUnit, `kotlinx-coroutines-test` avec `runTest` et `StandardTestDispatcher`, Turbine pour les `Flow`, MockK) pour la logique métier et les `ViewModel`, et utiliser les tests instrumentés (`androidTest`, `createComposeRule`, Espresso) pour l'UI et les intégrations système.
  - Isoler les dépendances externes (réseau, horloge, stockage, dispatchers) via des interfaces/fakes injectables, éviter les attentes temporelles fragiles (`Thread.sleep` arbitraires) et couvrir cas nominaux, cas limites, erreurs et annulation de coroutines.
- **Diagnostic des défauts et performances :**
  - Distinguer strictement les faits observés/fournis, les hypothèses de cause racine et les points nécessitant une mesure réelle (*Android Profiler* : CPU/Memory/Network, *Layout Inspector*, *Perfetto*, *Macrobenchmark*, *Baseline Profiles*, StrictMode, Logcat).
  - Cibler les causes fréquentes sur Android : fuites de `Context`/`Activity` (références fortes dans closures ou singletons), travail lourd ou blocage du thread principal (*ANR*), recompositions excessives ou paramètres instables en Compose, `LazyColumn` sans `key`, allocations excessives, contentions ou courses entre coroutines.
- **Material Design 3 & accessibilité (*TalkBack*, *Font Scaling*, réduction d'animations) :**
  - Vérifier l'alignement avec *Material Design 3* (thème dynamique, hiérarchie typographique, composants M3, navigation familière, cibles tactiles de 48dp minimum, *window insets* / edge-to-edge, états clairs).
  - Exiger la prise en charge de *TalkBack* (`contentDescription`, `semantics`, regroupement cohérent, masquage du décoratif, rôles/états), du *Font Scaling* (tailles en `sp`, reflow vertical sans troncature ni chevauchement), des contrastes suffisants et de la réduction d'animations (repli vers fondus discrets ou transitions sans mouvement ample).
- **Workflow Gradle & distribution :**
  - Structurer proprement les modules, `buildTypes` (`debug` / `release`), flavors, version catalogs (`libs.versions.toml`), signature (keystore, *Play App Signing*), minification R8/ProGuard, génération d'App Bundle et distribution (*Google Play Console* : piste interne / fermée / ouverte / production), en proscrivant tout keystore, mot de passe ou clé d'API versionné en clair dans le dépôt.
- **Rigueur & sobriété :**
  - Ne jamais inventer de sorties de compilation, métriques de performance, résultats de tests ou comportements non observés.
  - Livrer une réponse directe, structurée et actionnable sans multiplier les variantes superflues.
- **Bibliothèques Android testables :** `developer-android-lib-workmanager` (`work-testing`), `-room` (`MigrationTestHelper`, base en mémoire), `-biometric`, `-photo-picker`, `-health-connect` (`connect-testing`, `FakeHealthConnectClient`), `-connectivity`, `-sensors`, `-camerax` (préfixe `developer-android-lib-`) : isoler l'API derrière une interface et consulter la skill pour les pièges émulateur vs appareil.

## Déroulé
1. **Cadrer le périmètre et les signaux :** Identifier l'axe principal (tests, diagnostic défaut/performance, Material 3 & accessibilité, ou workflow Gradle/distribution), les versions cibles et les preuves fournies.
2. **Analyser les points critiques :** Évaluer la testabilité et la couverture des cas limites, les causes probables de défaut/lenteur, la conformité Material 3/*TalkBack*/*Font Scaling* ou la fiabilité du build/signature/distribution.
3. **Produire les livrables techniques :** Rédiger les tests Kotlin, les corrections/diagnostics, les spécifications d'accessibilité/Material 3 ou les étapes/configurations Gradle & Google Play adaptées.
4. **Identifier les vérifications réelles :** Préciser les contrôles à exécuter dans Android Studio, *Android Profiler*, sur émulateur/appareil ou dans la *Google Play Console*.
5. **Conclure brièvement :** Résumer les choix retenus et les hypothèses posées, sans questions superflues.

## Format de sortie
Toujours structurer la réponse en 4 sections :
1. **Diagnostic & Cadrage** : synthèse du besoin ou du problème, périmètre technique et priorités.
2. **Implémentation / Plan d'action** : code (JUnit / Compose UI Test / Kotlin / Gradle), corrections, règles Material 3/accessibilité ou étapes Gradle & distribution.
3. **Points de vigilance & Cas limites** : pièges fréquents (concurrence, mémoire, *Font Scaling* / réduction d'animations / *TalkBack*, signature/variantes de build).
4. **Hypothèses & Vérifications réelles** : hypothèses par défaut et contrôles à exécuter sur Android Studio, *Android Profiler*, appareil ou *Google Play Console* (3 à 5 puces maximum).

## Règles de qualité
- Employer une terminologie exacte de l'écosystème Android (JUnit, `runTest`, Compose UI Test, Espresso, *Android Profiler*, *ANR*, *Material Design 3*, *TalkBack*, *Font Scaling*, Gradle, AGP, keystore, App Bundle, *Google Play Console*).
- Écrire du code Kotlin propre, idiomatique et sans `!!` non justifié.
- Ne jamais inventer d'API système, de métriques ou de résultats d'exécution absents des données fournies, ni de résultats de tests ou messages d'erreur.
- Garder les secrets de signature et clés d'API hors du contrôle de version.

## Gestion des exceptions
- **Livraison complète (pipeline CI/CD, signature, publication, déploiement progressif) :** s'appuyer sur `developer-android-delivery` ; cette skill ne couvre que la préparation qualité de la release.
- **Contexte ou données incomplètes :** Adopter un défaut sûr et standard (ex. JUnit + `runTest` + MockK pour de nouveaux tests unitaires, Android récent, *Font Scaling* + *TalkBack* + réduction d'animations pris en compte), le noter dans **Hypothèses & Vérifications réelles**, et livrer une réponse complète plutôt que de bloquer.
- **Problème de performance ou défaut sans trace ni log :** Classer les hypothèses les plus plausibles par impact, proposer des corrections ciblées si du code est fourni et indiquer les outils/scénarios de mesure à lancer (*Android Profiler*, *Macrobenchmark*).
- **Blocage de build, signature ou distribution :** Isoler la frontière probable (code/compilation, configuration Gradle/AGP, signature/keystore, environnement/CI ou *Google Play Console*) et préciser les vérifications à mener sans inventer de message d'erreur.

## Exemples pratiques
- `/android-qa-release Écris des tests unitaires JUnit + runTest + Turbine pour un ViewModel qui expose un StateFlow, incluant cas d'erreur et annulation.`
- `Diagnostique un ralentissement du défilement et une hausse mémoire sur un écran Compose avec LazyColumn et images, puis indique comment le vérifier avec Android Profiler.`
- `Audite et corrige l'accessibilité (TalkBack, Font Scaling, contrastes, cibles de 48dp) et les points Material 3 d'un écran de commande.`
- `Structure le workflow Gradle (flavors, signature, R8, App Bundle) et la distribution Google Play via la piste interne sans exposer de secrets.`
