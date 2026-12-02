---
name: using-glance-in-android
description: Guides the use of Jetpack Glance (androidx.glance, glance-appwidget, glance-material3) to build Android app widgets with a Compose-style API—GlanceAppWidget, GlanceAppWidgetReceiver, SizeMode, GlanceTheme, actions, state and updates with WorkManager. Use when a feature needs a home-screen widget, a widget refresh strategy or widget click actions on Android (minSdk 26).
---

# Utiliser Jetpack Glance (widgets d'application) en Kotlin

## Objectif principal
Fournir à `developer-android` les API Glance confirmées par la documentation officielle pour créer un widget d'écran d'accueil avec une API de type Compose, gérer sa taille, ses actions et ses mises à jour, sans dupliquer de logique métier côté client.

## Déclencheurs
- Widget d'écran d'accueil (liste, résumé, raccourcis), widget redimensionnable, aperçu dans le sélecteur de widgets.
- Actions au clic (ouvrir un écran, exécuter un callback, envoyer un broadcast).
- Rafraîchissement d'un widget depuis l'application, un `CoroutineWorker` ou `WorkManager`.

## Données d'entrée
- **Obligatoire :** contenu du widget et données source (cache local, dépôt).
- **Optionnel :** tailles cibles, besoin de configuration à l'ajout (activité de configuration), thème Material 3 dynamique, cadence de mise à jour.

## Disponibilité
- Version stable consultée : **`androidx.glance` 1.2.0** (26 août 2026). Pré-version : 1.3.0-alpha02 (ne pas l'utiliser en production sans décision explicite).
- Artefacts (même version) : `androidx.glance:glance`, `androidx.glance:glance-appwidget`, `androidx.glance:glance-material3` (interop Material 3 ; `glance-material` pour Material 2). `glance-wear-tiles` est déprécié (remplacé par `androidx.glance.wear`) : hors périmètre.
- `minSdk` : le `minSdk` par défaut de Glance est passé de 21 à 23 (1.2.0-beta01) : compatible avec `minSdk` 26 du projet. Le plugin `org.jetbrains.kotlin.plugin.compose` et `buildFeatures { compose = true }` sont requis ; la doc indique Java 11 (`sourceCompatibility`/`targetCompatibility`).
- `compileSdk` : **hypothèse** = dernière version stable du SDK. La note de version 1.3.0-alpha01 indique que Compose passe à `compileSdk` 37 et exige AGP 9.2.0 minimum ; à vérifier avant de monter vers la pré-version.
- Catalogue `libs.versions.toml` (à ajouter par `developer-android`, ce skill ne touche pas Gradle) :
  ```toml
  [versions]
  glance = "1.2.0"
  [libraries]
  androidx-glance-appwidget = { group = "androidx.glance", name = "glance-appwidget", version.ref = "glance" }
  androidx-glance-material3 = { group = "androidx.glance", name = "glance-material3", version.ref = "glance" }
  ```
- Manifeste : un `<receiver>` pour la sous-classe de `GlanceAppWidgetReceiver`, avec `intent-filter` `android.appwidget.action.APPWIDGET_UPDATE` et `<meta-data android:name="android.appwidget.provider" android:resource="@xml/my_app_widget_info" />`. La doc montre `android:exported="true"` dans un exemple et `"false"` dans un autre : choisir `false` sauf besoin prouvé, **à vérifier** (revue `security-mobile-audit`).
- Aucune permission d'exécution propre à Glance. Aucune clé d'API.
- XML `res/xml/my_app_widget_info.xml` (`<appwidget-provider>`) : `android:initialLayout="@layout/glance_default_loading_layout"` (layout de chargement fourni par la bibliothèque, obligatoire), `minWidth`/`minHeight`, `targetCellWidth`/`targetCellHeight` (Android 12+), `resizeMode`, `updatePeriodMillis`, `description` (`@string/...`), `previewLayout`/`previewImage`, `configure`, `widgetCategory="home_screen"`.

## Instructions de fonctionnement
- **Composables Glance ≠ Compose UI** : Glance utilise ses propres composables (`androidx.glance.layout.Box/Row/Column`, `androidx.glance.text.Text`, `Button`, `Image`, `LazyColumn`, `Spacer`) et `GlanceModifier`. Ne pas mélanger avec `androidx.compose.*` UI. Le résultat est traduit en `RemoteViews` : limites d'`AppWidget`.
- **Définition :**
  ```kotlin
  class MyAppWidget : GlanceAppWidget() {
      override suspend fun provideGlance(context: Context, id: GlanceId) {
          // Charger les données ici (withContext(Dispatchers.IO) pour le long)
          provideContent { GlanceTheme { MyContent() } }
      }
  }
  class MyAppWidgetReceiver : GlanceAppWidgetReceiver() {
      override val glanceAppWidget: GlanceAppWidget = MyAppWidget()
  }
  ```
  (non compilé). `provideGlance` s'exécute sur le thread principal : basculer avec `withContext` pour les opérations longues. `GlanceTheme` vient de `glance-material3` (couleurs dynamiques) : signature exacte **à vérifier** sur la référence.
- **Receiver :** si `onUpdate` est surchargé, appeler `super.onUpdate` ; dans `onReceive`, appeler `super.onReceive` et ne jamais appeler `goAsync`. Ne pas faire de travail long dans les callbacks (limite de 10 s) : déléguer à `WorkManager`.
- **Taille :** `override val sizeMode = SizeMode.Single` (défaut), `SizeMode.Responsive(setOf(DpSize(...)))` (recommandé : `provideContent` est appelé une fois par taille) ou `SizeMode.Exact` (recomposition à chaque redimensionnement, plus coûteux). Lire `LocalSize.current`.
- **Listes :** `LazyColumn { items(list, itemId = { it.id.hashCode().toLong() }) { ... } }` ; fournir `itemId` stabilise la position de défilement (Android 12+). Traduction en `ListView` : limites de `RemoteViews`.
- **Actions :** `GlanceModifier.clickable(...)` ou `onClick` ; `actionStartActivity<MyActivity>(actionParametersOf(key to "valeur"))`, `actionRunCallback<RefreshAction>()` avec `class RefreshAction : ActionCallback { override suspend fun onAction(context, glanceId, parameters) }`, `actionSendBroadcast`, `actionStartService`. Les lambdas sont autorisées (1.2.0) mais s'exécutent dans un worker : ne pas démarrer d'activité depuis une lambda (Android 12+), utiliser `actionStartActivity`.
- **État et mise à jour :** le widget est passif et sans état en mémoire (processus distinct). Lire les données applicatives depuis un dépôt (Flow collecté via `collectAsState` dans la composition, ou chargées dans `provideGlance`). État propre au widget : `updateAppWidgetState` (Preferences par défaut), puis **toujours** `MyAppWidget().update(context, glanceId)` ou `updateAll(context)` après, sinon rien n'est recomposé. Récupérer les identifiants avec `GlanceAppWidgetManager(context).getGlanceIds(...)`.
- **Fréquence :** `updatePeriodMillis` (au plus toutes les 30 min d'après la doc, éviter plus d'une fois par heure recommandé), `WorkManager` pour 15 min minimum ; jamais toutes les minutes en arrière-plan. Épingler un widget : `GlanceAppWidgetManager.requestPinGlanceAppWidget` (signature **à vérifier**).
- **Images :** limite mémoire sérialisée `6 * largeur * hauteur` octets (exception `IllegalArgumentException` sur Android 17+) ; décoder les bitmaps réduits **avant** `provideContent` et les partager entre tailles ; `ImageProvider` de `androidx.glance` (bitmap/ressource) vs `androidx.glance.appwidget` (URI).
- **Aperçu :** `GlanceAppWidget.providePreview` + `GlanceAppWidgetManager.setWidgetPreview` (aperçus générés, Android 15+ d'après la doc) ; `previewLayout`/`previewImage` pour les versions antérieures.
- **Accessibilité :** fournir `contentDescription` localisé sur chaque `Image` et bouton-icône ; texte en `sp` via `TextStyle(fontSize = ...)`, prévoir un contenu qui tolère l'agrandissement de la police (tronquer proprement, privilégier `SizeMode.Responsive`) ; zones tactiles suffisantes ; ne pas coder l'information par la couleur seule. Le modificateur de sémantique de `GlanceModifier` existe (note de version alpha04) : **à vérifier** pour les titres/rôles TalkBack. Valider sur appareil avec TalkBack et police 200 %.
- **Tests :** `runGlanceAppWidgetUnitTest` (1.1.0+) permet de tester les composables sans inflater les vues ; passer par `developer-android-test`.

## Cache local, états et limites (ajout 2026-11-28)
- **Lien avec le cache local :** le widget affiche d'abord les données déjà en cache : Room (`developer-android-lib-room`) et/ou DataStore (`developer-android-lib-datastore`) via un dépôt exposant un `Flow` (la doc montre un dépôt lu avec `collectAsState` dans la composition), ou l'état Glance pour l'état propre au widget. Le serveur reste la source de vérité ; la synchro et le rafraîchissement périodique passent par `developer-android-lib-workmanager` (un `CoroutineWorker` qui synchronise puis appelle `MyAppWidget().updateAll(context)`, schéma confirmé par la doc). Aucune règle métier dans le widget ; aucun secret/jeton en clair (ni dans l'état Glance, ni dans les paramètres d'action). Conception visuelle : voir la skill `designer-mobile-widgets`.
- **États à gérer** (la doc indique que l'application gère les états « idle, loading, error » reflétés dans le widget ; exemple `when` sur `State.Loading/Error/Completed`) :
  | État | Comportement attendu |
  |---|---|
  | Chargement | Contenu de chargement (squelette ou texte `strings.xml`) tant que le `Flow` n'a rien émis ; `initialLayout` pour le premier affichage. |
  | Vide | Message explicite et, si utile, action vers l'app (`actionStartActivity`). |
  | Hors ligne / périmé | Afficher les données en cache avec leur date de dernière synchro ; ne pas bloquer ni vider le widget ; bouton de rafraîchissement (`actionRunCallback`). |
  | Non connecté | Aucune donnée utilisateur ; invite à ouvrir l'app (`actionStartActivity`). L'état de session vient de l'app, pas du widget. |
  | Contenu sensible | Non traité par les pages Glance consultées : **à vérifier** (comportement sur écran verrouillé selon appareil/version). Par défaut, masquer ou résumer les données sensibles et exiger l'ouverture de l'app (revue `security-mobile-audit`). |
- **Limites : confirmé par la doc / à vérifier**
  - Polices personnalisées : **confirmé** (`build-ui`, « Handle text ») : `fontFamily` accepte les polices système, les polices personnalisées de l'app ne sont pas supportées ; `fontSize`, `fontWeight`, `fontFamily` disponibles depuis Glance 1.1.0.
  - `updatePeriodMillis` : **confirmé** (`glance-app-widget`, « When to update widgets ») : mise à jour au plus toutes les 30 minutes ; `WorkManager` pour des mises à jour plus fréquentes (ex. 15 min) ; éviter la minute. La valeur exacte appliquée par le système et les économies d'énergie : **à vérifier** sur appareil.
  - Accessibilité : **confirmé** (référence `androidx.glance.semantics`) : `GlanceModifier.semantics { contentDescription = "..." }` (depuis 1.0.0, artefact `androidx.glance:glance`) ; `testTag` depuis 1.1.0 ; `Image(provider, contentDescription = ...)` accepte directement une description (un exemple officiel la passe en `null`/vide pour du contenu décoratif déjà couvert par le conteneur). Rôles/titres TalkBack, ordre de lecture et rendu avec police agrandie : **à vérifier** (aucun guide d'accessibilité Glance dédié trouvé ; l'ancienne URL `glance/accessibility` est en 404).
  - Pages 404 : `glance/glance-app-widget-state` remplacée par la section « Manage GlanceAppWidget state » de `glance/glance-app-widget` (état applicatif vs état Glance, widget « stateless and passive ») ; aucune page de remplacement dédiée à `glance/accessibility` trouvée.
- **Exemple** (non compilé) :
  ```kotlin
  @Composable
  private fun WidgetContent(state: WidgetUiState) {
      when (state) {
          WidgetUiState.Loading -> Text(LocalContext.current.getString(R.string.widget_loading))
          WidgetUiState.SignedOut -> Button(
              text = LocalContext.current.getString(R.string.widget_sign_in),
              onClick = actionStartActivity<MainActivity>()
          )
          is WidgetUiState.Content -> Column(
              modifier = GlanceModifier.semantics {
                  contentDescription = state.summaryDescription
              }
          ) { /* éléments déjà calculés par le serveur + date de synchro (périmé) */ }
      }
  }
  ```
  `WidgetUiState`, `MainActivity` et les ressources sont des noms illustratifs ; imports (`androidx.glance.semantics.semantics`, `contentDescription`) à confirmer à la compilation par `developer-android`.

## Déroulé
1. Confirmer `minSdk` 26, tailles, données et fréquence ; vérifier l'absence d'une skill existante.
2. Déclarer receiver, XML `appwidget-provider` et textes (`strings.xml`).
3. Écrire `GlanceAppWidget`, thème, mise en page responsive et actions.
4. Brancher le dépôt local (Flow) et la mise à jour (`update`/`updateAll` après chaque changement, Worker pour le périodique).
5. Vérifier sur émulateur/appareil (ajout, redimensionnement, TalkBack, police agrandie, mode sombre) ; confier la compilation à `developer-android`.

## Format de sortie
Code Kotlin (receiver, widget, callbacks), XML `appwidget-provider`, fragment de manifeste, entrées `strings.xml`, lignes de catalogue Gradle à ajouter, points à valider sur appareil.

## Règles de qualité
- **Cache local d'abord** : le widget lit la base/cache local (voir `developer-front-cache`), jamais le réseau directement dans `provideGlance` ; le serveur reste la source de vérité et le Worker rafraîchit le cache puis appelle `updateAll`.
- Tous les textes (contenu, descriptions, `description` du provider) dans `strings.xml`.
- Aucune règle métier dupliquée côté client : le widget affiche des valeurs déjà calculées par le serveur.
- Aucun secret ni clé d'API en clair ; ne pas afficher de donnée sensible sur l'écran d'accueil sans décision explicite (le widget est visible sans déverrouiller l'app).
- Aucune API non listée ici sans vérification dans la référence.

## Gestion des exceptions
- **Widget non rafraîchi :** `updateAppWidgetState` sans `update`/`updateAll` ; vérifier le Worker et les contraintes d'économie d'énergie.
- **`IllegalArgumentException` mémoire (Android 17+) :** réduire/partager les bitmaps, éviter `SizeMode.Exact` avec images lourdes.
- **Dépréciations :** `GlanceAppWidget.Content` supprimé au profit de `provideGlance` ; `currentCompositeKeyHash` déprécié au profit de `currentCompositeKeyHashCode` ; `actionStartBroadcastReceiver` renommé `actionSendBroadcast` ; `glance-wear-tiles` déprécié (utiliser `androidx.glance.wear`, alpha).
- **Émulateur vs appareil :** comportement des lanceurs variable (tailles, aperçus) : valider sur appareil réel.

## Exemples pratiques
- « Widget listant les 5 prochains rendez-vous issus du cache local, rafraîchi par un Worker toutes les 30 min, clic ouvrant le détail. »
- « Bouton de rafraîchissement dans le widget via `actionRunCallback` qui déclenche la synchro puis `updateAll`. »

## Sources (consultées le 2026-11-28)
- https://developer.android.com/jetpack/androidx/releases/glance (version 1.2.0, minSdk, dépréciations)
- https://developer.android.com/develop/ui/compose/glance/create-app-widget
- https://developer.android.com/develop/ui/compose/glance/build-ui
- https://developer.android.com/develop/ui/compose/glance/user-interaction
- https://developer.android.com/develop/ui/compose/glance/glance-app-widget
- https://developer.android.com/jetpack/androidx/versions (minSdk par défaut AndroidX)
- https://developer.android.com/reference/kotlin/androidx/glance/semantics/package-summary (semantics, contentDescription, testTag ; consultée le 2026-11-28)
- https://developer.android.com/develop/ui/compose/glance/build-ui#handle-text (polices ; consultée le 2026-11-28)
- https://developer.android.com/develop/ui/compose/glance/glance-app-widget (état, mise à jour, `updatePeriodMillis`, Worker ; consultée le 2026-11-28)
- Rédigée sur AndroidX Glance 1.2.0 ; exemples **non compilés**.
