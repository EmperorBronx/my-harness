---
name: using-webview-in-android
description: Guides the use of WebView and androidx.webkit in Kotlin and Jetpack Compose—loading pages, JavaScript and addJavascriptInterface risks, WebViewClient navigation control, WebMessageListener bridge, WebViewAssetLoader, saveState/restoreState, memory and destroy, WebViewFeature checks. Use when a feature embeds web content in the app; prefer Custom Tabs for external pages and sign-in.
---

# Utiliser WebView et androidx.webkit en Kotlin et Compose

## Objectif principal
Intégrer du contenu web de façon sûre : navigation contrôlée, pont JavaScript minimal, état sauvegardé, mémoire libérée. Équivalent Swift : WebKit (`WKWebView`).

## Déclencheurs
- Contenu web **maîtrisé** affiché dans l'app (CGU, aide, page serveur dédiée).
- Pont JS ↔ natif.
- Pages tierces ou connexion : utiliser `developer-android-lib-custom-tabs` (navigateur de l'utilisateur, pas de pont).

## Données d'entrée
- **Obligatoire :** origine(s) des pages chargées (domaines de confiance).
- **Optionnel :** besoin de JavaScript, de pont, de contenu hors ligne, `minSdk`.

## Disponibilité
- Plateforme : `android.webkit.WebView`. Jetpack : `androidx.webkit:webkit` — stable **1.18.0** (2026-10-21), alpha 1.19.0-alpha02 ; `minSdk` **24** depuis 1.16.0. À déclarer dans `libs.versions.toml` ; la doc de guide cite encore 1.8.0 en exemple (obsolète).
- Manifeste : `<uses-permission android:name="android.permission.INTERNET"/>`. `setPaymentRequestEnabled` (1.14.0) exige une entrée `<queries>` (usage rare).
- Aucune clé d'API.

## Instructions de fonctionnement
- **Chargement :** `loadUrl` fonctionne ; la doc recommande `WebViewCompat.navigate` (androidx.webkit) pour remplacement d'historique, suivi du cycle de vie et en-têtes persistés (`WebViewFeature.isFeatureSupported(...)` avant usage des fonctions récentes). `loadData`/`loadDataWithBaseURL` avec encodage ; ne pas appeler `loadUrl`/`navigate` depuis `shouldOverrideUrlLoading` (retourner `false`).
- **JavaScript :** désactivé par défaut ; `settings.javaScriptEnabled = true` seulement pour du contenu de confiance.
- **Pont JS :** `addJavascriptInterface` + `@JavascriptInterface` **uniquement** si tout le HTML/JS est le vôtre ; sinon dangereux. Alternative moderne et plus sûre : `WebMessageListener`/JSBridge androidx.webkit (guide `native-api-access-jsbridge` non consulté : à vérifier). Validez toute donnée reçue du JS côté serveur.
- **Navigation :** `WebViewClient.shouldOverrideUrlLoading` ; domaine de confiance → `false`, sinon ouvrir via intent/Custom Tab. Schémas personnalisés : URLs bien formées (`example-app:action`). Bloquer popups : `setSupportMultipleWindows(true)` sans surcharger `onCreateWindow`.
- **Historique/état :** `canGoBack()`/`goBack()` via `OnBackPressedCallback` (Compose : `BackHandler(enabled = canGoBack)`) ; `saveState(bundle)`/`restoreState` en limitant la taille (`TransactionTooLargeException`).
- **Compose :** pas de composable WebView officiel confirmé dans les sources consultées ; utiliser `AndroidView(factory = { WebView(it) }, update = …)` avec `remember` de l'instance, état (URL, progression, `canGoBack`) hissé dans le `ViewModel`. Détruire : retirer du parent puis `destroy()` (`onRelease`).
- **Contenu local :** `WebViewAssetLoader` (androidx.webkit) pour servir des assets sous `https://` (API détaillée non consultée : à vérifier). Éviter l'accès aux fichiers `file://`.
- **Mémoire :** instances coûteuses (processus Chromium) ; réutiliser, `destroy()` obligatoire pour éviter fuites/OOM.
- **Accessibilité :** TalkBack lit le contenu web ; titre de page exposé, `contentDescription` sur le conteneur, tailles de texte système respectées (`textZoom` à vérifier), pas de piège au focus clavier.

## Déroulé
1. Lister domaines de confiance ; décider pont ou non.
2. Configurer `WebView` (JS, client, back) ; encapsuler dans un composable.
3. Gérer chargement/erreur/hors ligne (écran d'erreur natif).
4. Tester : rotation, processus tué, lien externe, hors ligne.

## Format de sortie
Composable + `ViewModel`, configuration `WebView`, liste blanche de domaines, risques acceptés.

## Règles de qualité
- **Cache local d'abord :** pour les données natives, afficher le cache puis rafraîchir ; pour une page web, afficher un état de chargement/erreur natif, pas de page blanche.
- Textes natifs (erreurs, titres) dans `strings.xml` ; les règles métier restent côté serveur (la page web n'est pas une source de décision pour le client) ; jamais de jeton/secret dans l'URL, le JS ou les assets ; consulter `security-mobile-audit` (WebViews, JS bridge, exports).

## Gestion des exceptions
- **Mise à jour du WebView système :** comportements variables selon la version du moteur ; tester avec `WebViewFeature`.
- **Émulateur vs appareil :** versions de WebView différentes ; valider sur appareil réel.
- **Dépréciations :** `shouldOverrideUrlLoading(WebView, String)` remplacé par la variante `WebResourceRequest` (la doc consultée montre les deux ; **à vérifier**). `setBackForwardCacheSettings` supprimé en 1.16.0.
- **Alternatives :** Custom Tabs ; écran natif pour du contenu structuré.

## Exemples pratiques (non compilés)
```kotlin
@Composable
fun TrustedWebView(url: String, onCanGoBack: (Boolean) -> Unit, modifier: Modifier = Modifier) {
    AndroidView(
        modifier = modifier,
        factory = { ctx ->
            WebView(ctx).apply {
                settings.javaScriptEnabled = false // activer seulement si nécessaire
                webViewClient = object : WebViewClient() {
                    override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest) =
                        request.url.host != "example.com" // false = on charge ; true = on bloque/délègue
                    override fun doUpdateVisitedHistory(view: WebView, u: String?, isReload: Boolean) =
                        onCanGoBack(view.canGoBack())
                }
                loadUrl(url)
            }
        },
        onRelease = { it.destroy() },
    )
}
```
Vérification (compilation, gestion du retour, lien externe) à confier à `developer-android`.

## Sources (consultées le 2026-11-28)
- https://developer.android.com/develop/ui/views/layout/webapps/webview (chargement, JS, pont, navigation, mémoire)
- https://developer.android.com/jetpack/androidx/releases/webkit (1.18.0, minSdk 24, API notables ; fin de page, dont `WebViewAssetLoader`, non lue)
- Référence : androidx.webkit 1.18.0.
