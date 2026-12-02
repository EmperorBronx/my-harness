---
name: choosing-swift-architecture
description: Helps select and combine Swift application architectures—covering UIKit/SwiftUI patterns (MVC, MVP, MVVM, MVVM-C, MVI, VIPER, Clean Swift), unidirectional state (Redux-like, TCA, MVU/Elm-like), structural approaches (Clean Architecture, Hexagonal, Onion, Layered, DDD), SwiftUI idioms (MV, MVVM with @Observable), modularization (SPM, Micro-features, Modular Monolith), and complementary patterns (Coordinator/Router, Repository, DI, Service Locator). Use when choosing, comparing, or adapting an architecture for a Swift, SwiftUI, or UIKit app.
---

# Choosing Swift Architecture

## Objectif principal
Aider à choisir une architecture Swift pertinente, pragmatique et cohérente pour une application donnée à partir de l'ensemble du référentiel d'architectures et de patterns Swift, en livrant un choix tranché, ses compromis et une combinaison réaliste de couches/patterns.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De choisir ou recommander une architecture pour une nouvelle application ou une refonte Swift / SwiftUI / UIKit.
- De comparer ou trancher entre plusieurs architectures (ex. MV vs MVVM `@Observable` vs TCA, MVVM-C vs VIPER vs Clean Swift, Clean Architecture vs DDD, Modularisation SPM vs Micro-features).
- De définir l'organisation modulaire et les patterns complémentaires (Coordinator/Router, Repository, Dependency Injection, Service Locator).
- D'utiliser `/swift-archi` ou de demander « quelle architecture Swift choisir / aide-moi à choisir une architecture Swift... ».

## Données d'entrée
- **Obligatoire :** Le contexte de l'application (périmètre fonctionnel, type d'UI SwiftUI/UIKit, taille d'équipe ou niveau de complexité/testabilité).
- **Optionnel (à utiliser directement si fourni) :** Version iOS / SDK cible (ex. iOS 17+ / 18+, Swift 6), contraintes de délais ou budget, exigences de tests/offline/temps réel, préférences ou interdictions de librairies tierces.

## Instructions de fonctionnement
- **Catalogue couvert (à maîtriser et croiser sans oublier de famille) :**
  - *UI & présentation :* MVC (Model-View-Controller), MVP (Model-View-Presenter), MVVM (Model-View-ViewModel), MVVM-C, MVI (Model-View-Intent), VIPER, Clean Swift (VIP).
  - *Flux unidirectionnel & état :* Redux-like, TCA (The Composable Architecture, Point-Free), MVU / Elm-like.
  - *Structure & organisation du code :* Clean Architecture, Hexagonal (Ports & Adapters), Onion Architecture, Layered (3 couches), Domain-Driven Design (DDD).
  - *Approches SwiftUI :* MV (sans ViewModel via `@State`, `@Observable`, `@Environment`, SwiftData `@Query`), MVVM avec `@Observable`.
  - *Organisation modulaire :* Modularisation SPM, Micro-features / Feature modules (Tuist / XcodeGen), Modular Monolith.
  - *Patterns complémentaires :* Coordinator / Router, Repository, Dependency Injection (initialiseur, `@Environment`, Factory, `swift-dependencies`), Service Locator.
- **Arbitrage pragmatique & combinaison :**
  - Éviter la sur-ingénierie (ex. VIPER, TCA lourd ou Clean Architecture rigide sur une petite app ou une petite équipe) et signaler les dérives connues (ex. *Massive View Controller*, excès de *boilerplate*).
  - Combiner les axes lorsqu'ils sont complémentaires (ex. architecture de présentation/état + structure/couches + modularisation + DI/Repository/Coordinator) plutôt que de les traiter comme mutuellement exclusifs.
  - Donner une recommandation principale claire et tranchée par défaut, accompagnée des compromis et d'une alternative si un paramètre clé change.

## Déroulé
1. **Cadrer les critères :** Identifier la stack UI (SwiftUI / UIKit), la complexité de l'état et de la navigation, les besoins de testabilité/concurrence, la taille d'équipe et l'évolutivité.
2. **Écarter et retenir :** Filtrer les architectures inadaptées ou surdimensionnées et retenir la combinaison la plus cohérente parmi toutes les catégories du catalogue.
3. **Justifier et structurer :** Expliciter les forces, limites/compromis, l'arborescence ou découpage type et les patterns complémentaires pertinents.
4. **Vérifier la cohérence :** Contrôler qu'il n'y a pas de contradiction entre les choix (ex. MV pur sur un domaine très complexe ou Service Locator caché là où l'injection explicite est préférable).
5. **Conclure brièvement :** Résumer les points de vigilance et hypothèses retenues, sans poser de questions superflues.

## Format de sortie
Toujours structurer la réponse en 4 sections :
1. **Architecture recommandée** : choix principal tranché (et combinaison retenue sur présentation/état, structure, modularisation et patterns complémentaires) avec justification directe.
2. **Compromis & alternatives** : avantages/limites du choix retenu et dans quel cas basculer vers une alternative du catalogue (3 à 5 puces maximum).
3. **Organisation & patterns associés** : découpage type des responsabilités/modules et rôle des patterns complémentaires (Coordinator/Router, Repository, DI, etc.).
4. **Hypothèses & points de vigilance** : uniquement si des hypothèses par défaut ont été prises ou si un risque de dérive/sur-ingénierie doit être surveillé.

## Règles de qualité
- Employer une terminologie Swift et architecturale exacte et cohérente avec le catalogue fourni.
- Rester objectif, concret et orienté décision : ne pas réciter une encyclopédie sans relier chaque choix au besoin.
- Ne jamais inventer d'API, d'outils ou de contraintes non fournis par l'utilisateur.

## Gestion des exceptions
- **Contexte incomplet ou vague :** Retenir une architecture moderne et équilibrée par défaut (ex. MVVM avec `@Observable` ou MV selon la complexité SwiftUI, couplée à Repository et injection par initialiseur/`@Environment`), le préciser dans **Hypothèses & points de vigilance**, et livrer une recommandation complète plutôt que de bloquer.
- **Demande contradictoire ou surdimensionnée :** Signaler clairement le conflit (ex. vouloir une petite app rapide mais imposer VIPER + Clean Architecture + Micro-features), proposer un compromis pragmatique et expliquer ce qu'on gagne ou perd.
- **Évolution incertaine de la stack ou de l'équipe :** Recommander une structure modulaire progressive (ex. Modular Monolith / SPM léger) qui évite une migration coûteuse ultérieure.

## Exemples pratiques
- `/swift-archi Quelle architecture choisir pour une app SwiftUI iOS 18 avec état complexe, navigation multi-flux, tests poussés et une équipe de 5 développeurs iOS ?`
- `J'ai une petite application UIKit à maintenir et faire évoluer : MVC, MVP, MVVM-C ou Clean Swift ?`
- `Comment combiner architecture d'état, Repository, Dependency Injection et modularisation SPM pour une grande application SwiftUI ?`
