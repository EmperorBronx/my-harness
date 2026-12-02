---
name: using-navigation-compose-in-android
description: Guides the use of Navigation Compose (androidx.navigation:navigation-compose) with type-safe Kotlin Serialization routes—NavHost, composable<T>, navigate, toRoute, deep links, ViewModel arguments—and flags the Navigation 3 alternative. Use when a Jetpack Compose app needs screen navigation, arguments, deep links or back stack handling on Android (minSdk 26).
---

# Utiliser Navigation Compose en Kotlin

## Objectif principal
Fournir à `developer-android` les API de navigation confirmées par la documentation officielle pour un graphe Compose type-safe (routes `@Serializable`), la navigation par événements, les arguments, les liens profonds, et signaler Navigation 3.

## Déclencheurs
- Navigation entre écrans Compose, passage d'arguments, retour arrière, barre de navigation inférieure.
- Liens profonds (`https://...`) vers un écran, notification ou widget qui ouvre un écran précis.
- Choix entre Navigation Compose et Navigation 3.

## Données d'entrée
- **Obligatoire :** liste des écrans et des arguments.
- **Optionnel :** liens profonds, graphes imbriqués, besoin multi-panneaux/adaptatif (oriente vers Navigation 3).

## Disponibilité
- Version stable consultée : **`androidx.navigation:navigation-compose` 2.10.2** (23 septembre 2026). La page de version précise que la bibliothèque est en **mode maintenance** (correctifs critiques) et recommande Compose pour les nouvelles interfaces.
- `minSdk` : 2.10.0-rc01 a relevé le `minSdk` à 24 : compatible avec 26.
- **Navigation 3** (`androidx.navigation3:navigation3-runtime` et `navigation3-ui`) : stable **1.2.2** (18 novembre 2026), pré-version 1.3.0-alpha05. Modèle différent (pile de clés gérée par l'application, `NavDisplay`). Pour un nouveau projet, la décision Nav2 vs Nav3 appartient à `developer-android-architect` / l'utilisateur ; cette skill couvre Nav2 et résume Nav3 plus bas.
- Dépendances (extrait de la doc ; aligner la version de Kotlin du projet) :
  ```kotlin
  plugins { kotlin("plugin.serialization") version "<version Kotlin du projet>" }
  dependencies {
      implementation("androidx.navigation:navigation-compose:2.10.2")
      implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:<version>") // la doc cite 1.7.3
      androidTestImplementation("androidx.navigation:navigation-testing:2.10.2")
  }
  ```
  La doc cite le plugin en 2.0.21 et `kotlinx-serialization-json` 1.7.3 en exemple : utiliser les versions compatibles avec le catalogue du projet (**à vérifier**).
- Manifeste : rien pour la navigation seule. Pour les liens profonds, ajouter un `<intent-filter>` à l'activité (voir plus bas). Aucune permission, aucune clé.
- `compileSdk` : hypothèse = dernière version stable (à confirmer).

## Instructions de fonctionnement
- **Routes type-safe (Navigation 2.8.0+) :** `@Serializable object Home` (sans argument), `@Serializable data class Profile(val id: String)` (avec arguments).
- **Graphe :**
  ```kotlin
  NavHost(navController, startDestination = Home) {
      composable<Home> { HomeScreen(onNavigateToProfile = { id -> navController.navigate(Profile(id)) }) }
      composable<Profile> { entry -> val profile: Profile = entry.toRoute(); ProfileScreen(profile.id) }
  }
  ```
  (non compilé). `rememberNavController()` crée le contrôleur ; le `NavHost` et le `NavController` vivent au même niveau (ex. `MyAppNavHost`).
- **Événements, pas de `NavController` dans les écrans :** chaque écran expose des lambdas (`onNavigateToFriends: () -> Unit`) ; seul le `NavHost` appelle `navigate`. Ne jamais appeler `navigate()` dans le corps d'un composable (recomposition) : uniquement dans un callback ou un effet.
- **Arguments dans un `ViewModel` :** `savedStateHandle.toRoute<Profile>()` puis exposer un `StateFlow` à l'écran (`collectAsStateWithLifecycle` côté Compose, **à vérifier** pour la dépendance `lifecycle-runtime-compose`). Passer un identifiant minimal, pas un objet complet : charger les données depuis le cache local via l'ID.
- **Options :** `navigate(route) { popUpTo(...) { inclusive = ... }; launchSingleTop = true }` et `restoreState` pour les onglets : détails dans la page « Navigate with options » (https://developer.android.com/guide/navigation/use-graph/navoptions), **à vérifier** avant usage.
- **Liens profonds :** `composable<Profile>(deepLinks = listOf(navDeepLink<Profile>(basePath = "https://www.example.com/profile"))) { ... }` ; le graphe programmatique ne génère pas l'`intent-filter` : l'ajouter à la main dans `<activity>` (`<data android:scheme="https" android:host="www.example.com" />`, avec `VIEW`/`DEFAULT`/`BROWSABLE` et `autoVerify` pour App Links, **à vérifier**). Garder `launchMode` `standard` ; avec `singleTop`, appeler `navController.handleDeepLink(intent)` dans `onNewIntent`. Lien explicite depuis notification/widget : `TaskStackBuilder` + `addNextIntentWithParentStack`.
- **Retour prédictif :** Android 13+ ; l'implémenter dès maintenant (la 2.10 ajoute des surcharges `predictivePopEnterTransition`/`predictivePopExitTransition` de `NavHost`).
- **Navigation 3 (résumé) :** clés sérialisables, `val backStack = remember { mutableStateListOf<Any>(Home) }` (ou `rememberNavBackStack`, **à vérifier**), `backStack.add(Key)` / `removeLastOrNull()`, `NavDisplay(backStack, onBack, entryProvider = entryProvider { entry<Home> { ... } })`. Offre mises en page adaptatives (plusieurs destinations à l'écran) et contrôle total de la pile.
- **Accessibilité :** donner à chaque écran un titre localisé (barre supérieure ou en-tête) pour que TalkBack annonce le changement d'écran ; ordre de focus logique après `navigate` ; éléments de la barre de navigation avec libellé texte (pas d'icône seule) ; contenu défilable et tolérant à la police agrandie (test 200 %) ; cibles tactiles ≥ 48 dp. Gestion fine du focus TalkBack à la navigation : **à vérifier** (non couverte par les pages consultées).

## Déroulé
1. Lister écrans/arguments ; trancher Nav2 vs Nav3 avec l'architecte.
2. Définir les routes `@Serializable` (un fichier de routes par fonctionnalité).
3. Construire le `NavHost` ; écrans sans dépendance au `NavController`.
4. Ajouter liens profonds + `intent-filter` ; tester ouverture à froid et retour.
5. Tester (`navigation-testing`, `TestNavHostController`) via `developer-android-test`.

## Format de sortie
Routes, `NavHost`, événements des écrans, éventuel fragment de manifeste (liens profonds), dépendances à ajouter au catalogue, points à valider sur appareil.

## Règles de qualité
- **Cache local d'abord** : les écrans de destination affichent le cache local via l'ID reçu, puis rafraîchissent depuis le serveur (source de vérité).
- Textes (titres d'écran, libellés d'onglets, descriptions) dans `strings.xml`.
- Aucune règle métier dupliquée : l'accès conditionnel à un écran (droits, abonnement) est décidé par le serveur ; le client redirige selon l'état reçu (voir « Conditional Navigation » dans la doc).
- Un lien profond est une entrée non fiable : valider et ne jamais faire confiance aux arguments (revue `security-mobile-audit` : activités exportées, schémas personnalisés, App Links vérifiés). Ne pas mettre de jeton ou de donnée sensible dans une route.
- Pas de `NavController` passé aux composables enfants ; pas de `navigate()` pendant la composition.

## Gestion des exceptions
- **Dépréciation/évolution :** Navigation Compose 2 est en maintenance ; les routes `String` (`composable("profile")`) restent possibles mais la doc recommande le type-safe.
- **Robolectric/tests :** depuis 2.10.0, `handleDeepLink` ne traite que les liens reconnus ; les tests peuvent exiger `setPackage` (note de version).
- **Fragments/Vues :** dans une app mixte, la navigation type-safe Compose ne s'applique pas ; utiliser des identifiants entiers du graphe XML.
- **Argument manquant/mal typé :** `toRoute()` échoue si la route est incohérente ; tester les cas limites (valeur nulle, par défaut).

## Exemples pratiques
- « Écran liste → détail par `Detail(id)` avec ViewModel et cache local. »
- « Lien `https://.../profile/{id}` ouvrant directement l'écran profil. »

## Sources (consultées le 2026-11-28)
- https://developer.android.com/jetpack/androidx/releases/navigation (2.10.2, minSdk, maintenance)
- https://developer.android.com/guide/navigation (concepts, dépendances)
- https://developer.android.com/guide/navigation/design/type-safety
- https://developer.android.com/guide/navigation/use-graph/navigate
- https://developer.android.com/guide/navigation/design/deep-link
- https://developer.android.com/guide/navigation/navigation-3 et .../navigation-3/basics
- https://developer.android.com/jetpack/androidx/releases/navigation3 (1.2.2)
- Rédigée sur Navigation 2.10.2 / Navigation 3 1.2.2 ; exemples **non compilés**. Page « Compose navigation » (`develop/ui/compose/navigation`) renvoyée identique au guide général : bonnes pratiques tirées de `use-graph/navigate`.
