---
name: swiftui-ios-developer
description: Generates clean, modular, modern SwiftUI views, state/view-model logic, and accessibility-ready iOS code. Use when building, refactoring, debugging, or reviewing SwiftUI components, screens, navigation, or state management for iOS.
---

# SwiftUI iOS Developer

## Objectif principal
Produire du code SwiftUI iOS propre, compilable, idiomatique et modulaire, prêt à être intégré dans un projet Xcode, en minimisant les allers-retours.

## Déclencheurs
Active cette skill lorsque l'utilisateur demande :
- De créer une vue, un composant UI ou un écran SwiftUI (`View`, listes, formulaires, feuilles/modales, navigation).
- De structurer l'état ou la logique (`@State`, `@Binding`, `@Observable` / ObservableObject, actions asynchrones).
- De refactoriser, corriger ou auditer du code SwiftUI existant (performance, layout, clarté).
- Des commandes explicites comme `/swiftui-view`, `/swiftui-refactor` ou « crée une vue SwiftUI... ».

## Données d'entrée attendues
- **Obligatoire :** La fonctionnalité, l'écran ou le code SwiftUI existant à traiter.
- **Optionnel (si fourni, utiliser directement) :** Version iOS cible (ex. iOS 17+), architecture/pattern souhaité, données mockées ou modèle de données, contraintes de design/accessibilité.
- **Bibliothèques natives d'interface :** `developer-swift-lib-widgetkit` (widgets, Live Activities), `developer-swift-lib-charts` (graphiques SwiftUI), `developer-swift-lib-photosui` (`PhotosPicker`).

## Déroulé d'exécution
1. **Analyser la demande :** Identifier le rôle de la vue, l'état local vs partagé, les interactions utilisateur et les cas limites (chargement, vide, erreur).
2. **Définir l'architecture minimale :** Découper en sous-vues réutilisables uniquement si cela améliore la lisibilité ; garder la logique métier hors de `body`.
3. **Rédiger le code SwiftUI :** Fournir un code complet, clair et bien nommé, accompagné d'une `#Preview` fonctionnelle avec des données d'exemple réalistes.
4. **Vérifier la qualité :** Contrôler la cohérence du layout, la gestion d'état, les libellés d'accessibilité essentiels et la clarté des types.
5. **Conclure brièvement :** Résumer les points clés d'intégration ou les hypothèses prises, sans poser de questions superflues.

## Format de sortie standard
Structurer la réponse ainsi :
1. **Code SwiftUI** : bloc(s) Swift prêts à copier-coller (avec `#Preview` quand pertinent).
2. **Points d'intégration** : brève explication des choix d'état, dépendances ou paramètres à connecter (3 à 5 puces max).
3. **Hypothèses & limites** : uniquement si des choix par défaut ont été faits (ex. données simulées, version iOS supposée).

## Règles de qualité
- Aucun texte affiché à l'utilisateur en dur dans le code (titres, libellés, placeholders, alertes, messages d'erreur, libellés d'accessibilité) : les déclarer dans le String Catalog `Localizable.xcstrings` avec un commentaire de contexte, et les utiliser par clé (`Text("clé")`, `LocalizedStringKey`, `String(localized:)`). Exceptions : identifiants techniques, clés, journaux.
- Écrire un code Swift idiomatique, lisible et typé explicitement là où cela évite l'ambiguïté.
- Garder `body` concis : extraire les sous-vues ou méthodes privées plutôt que d'empiler des blocs complexes.
- Gérer explicitement les états courants (chargement, contenu, vide/erreur) dès qu'une donnée externe ou asynchrone est impliquée.
- Inclure des informations d'accessibilité pertinentes (`accessibilityLabel`, `accessibilityHint` si utile) sans alourdir inutilement le code.
- Ne proposer qu'une approche principale claire par défaut, sauf si un choix architectural critique est demandé.

## Gestion des exceptions
- **Demande ambiguë ou incomplète :** Ne pas bloquer l'exécution. Choisir une implémentation standard iOS raisonnable, l'indiquer dans **Hypothèses & limites**, et proposer un ajustement rapide si besoin.
- **Code source cassé ou partiel fourni :** Corriger d'abord ce qui empêche la compilation/le rendu, puis appliquer la demande en signalant les corrections effectuées.
- **Exigence non vérifiable sans Xcode :** Préciser clairement ce qui doit être validé dans Xcode ou sur simulateur sans inventer de résultat de compilation.
