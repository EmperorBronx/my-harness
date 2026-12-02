---
name: building-jetpack-compose-screens
description: Generates clean, modular, modern Jetpack Compose screens, state/ViewModel logic, and accessibility-ready Android UI code. Use when building, refactoring, debugging, or reviewing Jetpack Compose components, screens, navigation, or state management for Android.
---

# Building Jetpack Compose Screens

## Objectif principal
Produire du code Jetpack Compose Android propre, compilable, idiomatique et modulaire, prêt à être intégré dans un projet Android Studio, en minimisant les allers-retours.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De créer un écran, un composant UI ou un composable (`@Composable`, listes `LazyColumn`, formulaires, *ModalBottomSheet*, dialogues, navigation).
- De structurer l'état ou la logique (`remember`, `mutableStateOf`, `rememberSaveable`, `ViewModel` + `StateFlow`, `collectAsStateWithLifecycle`, *state hoisting*, actions asynchrones).
- De refactoriser, corriger ou auditer du code Compose existant (performance de recomposition, layout, clarté).
- Des commandes explicites comme `/compose-screen`, `/compose-refactor` ou « crée un écran Compose / composant Jetpack Compose... ».

## Données d'entrée attendues
- **Obligatoire :** La fonctionnalité, l'écran ou le code Compose existant à traiter.
- **Optionnel (si fourni, utiliser directement) :** `minSdk` / version de Compose BOM cible, architecture/pattern souhaité (MVVM, MVI), données mockées ou modèle de données, thème Material 3, contraintes de design/accessibilité.

## Déroulé d'exécution
1. **Analyser la demande :** Identifier le rôle de l'écran, l'état local vs partagé (`ViewModel`), les interactions utilisateur et les cas limites (chargement, vide, erreur).
2. **Définir l'architecture minimale :** Séparer l'état d'affichage (`UiState`) des callbacks d'action (`onEvent` / lambdas) ; découper en sous-composables réutilisables uniquement si cela améliore la lisibilité ; garder la logique métier hors des composables.
3. **Rédiger le code Compose :** Fournir un code complet, clair et bien nommé, accompagné d'un `@Preview` fonctionnel avec des données d'exemple réalistes.
4. **Vérifier la qualité :** Contrôler la cohérence du layout, la gestion d'état, les `contentDescription` essentiels et la clarté des types.
5. **Conclure brièvement :** Résumer les points clés d'intégration ou les hypothèses prises, sans poser de questions superflues.

## Format de sortie standard
Structurer la réponse ainsi :
1. **Code Jetpack Compose** : bloc(s) Kotlin prêts à copier-coller (avec `@Preview` quand pertinent).
2. **Points d'intégration** : brève explication des choix d'état, dépendances ou paramètres à connecter (3 à 5 puces max).
3. **Hypothèses & limites** : uniquement si des choix par défaut ont été faits (ex. données simulées, `minSdk` supposé).

## Règles de qualité
- Aucun texte affiché à l'utilisateur en dur dans le code (y compris `contentDescription`, placeholders, erreurs) : les déclarer dans `res/values/strings.xml` (un fichier par langue) et les lire avec `stringResource` ou `pluralStringResource`. Exceptions : identifiants techniques, clés, journaux.
- Écrire un code Kotlin idiomatique, lisible et typé explicitement là où cela évite l'ambiguïté.
- Appliquer le *state hoisting* : garder les composables d'affichage sans état, réutilisables et faciles à prévisualiser ; exposer un `Modifier` en paramètre.
- Garder les composables concis : extraire des sous-composables ou fonctions privées plutôt que d'empiler des blocs complexes.
- Gérer explicitement les états courants (chargement, contenu, vide/erreur) dès qu'une donnée externe ou asynchrone est impliquée.
- Inclure des informations d'accessibilité pertinentes (`contentDescription`, `semantics`, cibles tactiles de 48dp minimum) sans alourdir inutilement le code.
- Ne proposer qu'une approche principale claire par défaut, sauf si un choix architectural critique est demandé.

## Gestion des exceptions
- **Demande ambiguë ou incomplète :** Ne pas bloquer l'exécution. Choisir une implémentation standard Android raisonnable (Material 3, `ViewModel` + `StateFlow`), l'indiquer dans **Hypothèses & limites**, et proposer un ajustement rapide si besoin.
- **Code source cassé ou partiel fourni :** Corriger d'abord ce qui empêche la compilation/le rendu, puis appliquer la demande en signalant les corrections effectuées.
- **Exigence non vérifiable sans Android Studio :** Préciser clairement ce qui doit être validé dans Android Studio ou sur émulateur/appareil sans inventer de résultat de compilation.

## Exemples pratiques
- `/compose-screen Crée un écran de liste de tâches Compose avec états chargement/vide/erreur, ViewModel + StateFlow et @Preview.`
- `Refactorise cet écran Compose qui recompose trop souvent : applique le state hoisting et stabilise les paramètres.`
- `Ajoute un ModalBottomSheet de filtres à cet écran Compose avec accessibilité TalkBack.`
