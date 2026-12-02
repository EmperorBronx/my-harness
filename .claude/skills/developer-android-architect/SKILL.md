---
name: choosing-android-architecture
description: Helps select and combine Android application architectures—covering UI patterns (MVC, MVP, MVVM, MVI), unidirectional state (Redux-like, MVU, Circuit, Molecule), structural approaches (Clean Architecture, Hexagonal, Onion, Layered, DDD, Google's recommended app architecture), Jetpack Compose idioms (state hoisting, ViewModel + StateFlow, Compose-first), modularization (Gradle multi-module, feature modules, convention plugins, Modular Monolith), and complementary patterns (Navigation/Router, Repository, DI with Hilt/Koin, Service Locator). Use when choosing, comparing, or adapting an architecture for a Kotlin, Jetpack Compose, or XML Views Android app.
---

# Choosing Android Architecture

## Objectif principal
Aider à choisir une architecture Android pertinente, pragmatique et cohérente pour une application donnée à partir de l'ensemble du référentiel d'architectures et de patterns Android, en livrant un choix tranché, ses compromis et une combinaison réaliste de couches/patterns.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De choisir ou recommander une architecture pour une nouvelle application ou une refonte Android / Kotlin / Jetpack Compose / XML Views.
- De comparer ou trancher entre plusieurs architectures (ex. MVVM vs MVI, MVVM + Clean Architecture vs architecture recommandée par Google, Circuit vs ViewModel classique, Gradle multi-module vs module unique).
- De définir l'organisation modulaire et les patterns complémentaires (Navigation/Router, Repository, Dependency Injection, Service Locator).
- D'utiliser `/android-arch` ou de demander « quelle architecture Android choisir / aide-moi à choisir une architecture Android... ».

## Données d'entrée
- **Obligatoire :** Le contexte de l'application (périmètre fonctionnel, type d'UI Jetpack Compose/XML Views, taille d'équipe ou niveau de complexité/testabilité).
- **Optionnel (à utiliser directement si fourni) :** `minSdk` / `targetSdk` (ex. API 26+ / 35), version de Kotlin, contraintes de délais ou budget, exigences de tests/offline/temps réel, Kotlin Multiplatform (KMP) envisagé, préférences ou interdictions de librairies tierces.

## Instructions de fonctionnement
- **Catalogue couvert (à maîtriser et croiser sans oublier de famille) :**
  - *UI & présentation :* MVC (Model-View-Controller), MVP (Model-View-Presenter), MVVM (Model-View-ViewModel), MVI (Model-View-Intent).
  - *Flux unidirectionnel & état :* UDF (Unidirectional Data Flow), Redux-like, MVU / Elm-like, Circuit (Slack), Molecule.
  - *Structure & organisation du code :* Clean Architecture, Hexagonal (Ports & Adapters), Onion Architecture, Layered (UI / Domain / Data), architecture recommandée par Google (UI layer, couche Domain optionnelle, Data layer), Domain-Driven Design (DDD).
  - *Approches Jetpack Compose :* Compose-first avec *state hoisting*, `ViewModel` + `StateFlow` + `collectAsStateWithLifecycle`, `rememberSaveable`, `SavedStateHandle`, Navigation Compose.
  - *Organisation modulaire :* Gradle multi-module (`:app`, `:feature:*`, `:core:*`), Feature modules / Dynamic Feature Modules, convention plugins (`build-logic`), Modular Monolith.
  - *Patterns complémentaires :* Navigation / Router (Navigation Compose, Navigation 3, Voyager, Decompose), Repository, Dependency Injection (Hilt, Koin, Dagger, injection manuelle par constructeur), Service Locator.
- **Arbitrage pragmatique & combinaison :**
  - Éviter la sur-ingénierie (ex. Clean Architecture stricte avec use cases pour chaque appel, MVI lourd ou multi-module excessif sur une petite app ou une petite équipe) et signaler les dérives connues (ex. *God Activity/Fragment*, ViewModel fourre-tout, excès de *boilerplate*).
  - Combiner les axes lorsqu'ils sont complémentaires (ex. architecture de présentation/état + structure/couches + modularisation + DI/Repository/Navigation) plutôt que de les traiter comme mutuellement exclusifs.
  - Donner une recommandation principale claire et tranchée par défaut, accompagnée des compromis et d'une alternative si un paramètre clé change.

## Déroulé
1. **Cadrer les critères :** Identifier la stack UI (Jetpack Compose / XML Views), la complexité de l'état et de la navigation, les besoins de testabilité/concurrence (coroutines, Flow), la taille d'équipe et l'évolutivité.
2. **Écarter et retenir :** Filtrer les architectures inadaptées ou surdimensionnées et retenir la combinaison la plus cohérente parmi toutes les catégories du catalogue.
3. **Justifier et structurer :** Expliciter les forces, limites/compromis, l'arborescence ou découpage type et les patterns complémentaires pertinents.
4. **Vérifier la cohérence :** Contrôler qu'il n'y a pas de contradiction entre les choix (ex. couche Domain systématique sur un CRUD trivial ou Service Locator caché là où l'injection explicite est préférable).
5. **Conclure brièvement :** Résumer les points de vigilance et hypothèses retenues, sans poser de questions superflues.

## Format de sortie
Toujours structurer la réponse en 4 sections :
1. **Architecture recommandée** : choix principal tranché (et combinaison retenue sur présentation/état, structure, modularisation et patterns complémentaires) avec justification directe.
2. **Compromis & alternatives** : avantages/limites du choix retenu et dans quel cas basculer vers une alternative du catalogue (3 à 5 puces maximum).
3. **Organisation & patterns associés** : découpage type des responsabilités/modules et rôle des patterns complémentaires (Navigation/Router, Repository, DI, etc.).
4. **Hypothèses & points de vigilance** : uniquement si des hypothèses par défaut ont été prises ou si un risque de dérive/sur-ingénierie doit être surveillé.

## Règles de qualité
- Employer une terminologie Android/Kotlin et architecturale exacte et cohérente avec le catalogue fourni.
- Garder l'UI dépendante d'un état observable (`StateFlow` / UI state) plutôt que d'appels réseau ou base de données directs.
- Rester objectif, concret et orienté décision : ne pas réciter une encyclopédie sans relier chaque choix au besoin.
- Ne jamais inventer d'API, d'outils, de dépendances ou de contraintes non fournis par l'utilisateur.

## Gestion des exceptions
- **Contexte incomplet ou vague :** Retenir une architecture moderne et équilibrée par défaut (ex. MVVM avec `ViewModel` + `StateFlow` + Jetpack Compose, couplée à Repository et injection Hilt), le préciser dans **Hypothèses & points de vigilance**, et livrer une recommandation complète plutôt que de bloquer.
- **Demande contradictoire ou surdimensionnée :** Signaler clairement le conflit (ex. vouloir une petite app rapide mais imposer Clean Architecture stricte + MVI + multi-module), proposer un compromis pragmatique et expliquer ce qu'on gagne ou perd.
- **Évolution incertaine de la stack ou de l'équipe :** Recommander une structure modulaire progressive (ex. Modular Monolith / quelques modules Gradle `:core` et `:feature`) qui évite une migration coûteuse ultérieure.

## Exemples pratiques
- `/android-arch Quelle architecture choisir pour une app Jetpack Compose (API 26+) avec état complexe, navigation multi-flux, tests poussés et une équipe de 5 développeurs Android ?`
- `J'ai une petite application XML Views / Fragments à maintenir et faire évoluer : MVP, MVVM ou migration progressive vers Compose ?`
- `Comment combiner architecture d'état, Repository, injection Hilt et modularisation Gradle pour une grande application Compose ?`
