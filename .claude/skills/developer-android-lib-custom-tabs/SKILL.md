---
name: using-custom-tabs-in-android
description: Guides Custom Tabs and Auth Tab with androidx.browser in Kotlin and Jetpack Compose—CustomTabsIntent.launchUrl, fallback to the default browser, App Links behavior, CustomTabsSession, AuthTabIntent for web sign-in redirects. Use when a feature opens an external web page or a web-based sign-in inside a browser-backed tab; use WebView only for controlled in-app content.
---

# Utiliser Custom Tabs (androidx.browser) en Kotlin

## Objectif principal
Ouvrir une page web dans le navigateur de l'utilisateur avec l'apparence de l'app, partager ses cookies/session et profiter de la sécurité du navigateur. Équivalent Swift : SafariServices (`SFSafariViewController`).

## Déclencheurs
- Liens externes, CGU, aide, paiement web, connexion OAuth (Auth Tab).
- Contenu web contrôlé avec pont natif : `developer-android-lib-webview`.
- Connexion native aux comptes : `developer-android-lib-credentials`.

## Données d'entrée
- **Obligatoire :** URL (HTTPS), but (lecture, connexion).
- **Optionnel :** couleurs, redirection de retour (schéma ou hôte/chemin), navigateurs ciblés.

## Disponibilité
- Gradle : `androidx.browser:browser` — stable **1.10.0** (2026-03-25). L'exemple du guide cite 1.5.0 (obsolète).
- Aucune permission ni clé d'API. Entrées `<queries>`/visibilité de paquets : non confirmées par la page consultée (**à vérifier**).
- Auth Tab : API `AuthTabIntent` (`androidx.browser.auth`), citée en alpha dans le guide, dès `browser` 1.9.0 pour certaines constantes ; statut dans 1.10.0 **à vérifier**. Chrome 132+ (annonce), remplaçant direct des Custom Tabs d'authentification dès Chrome 137 (selon le guide).

## Instructions de fonctionnement
- **Lancer :** `CustomTabsIntent.Builder().build().launchUrl(context, uri)` ; plein écran par défaut. Si aucun navigateur compatible : ouverture dans le navigateur par défaut (intent `ACTION_VIEW`).
- **App Links :** par défaut un lien peut s'ouvrir dans l'app native associée ; fournir une `CustomTabsSession` force l'onglet. Vérifier qu'une app peut gérer le lien si l'on veut conserver le comportement natif.
- **Personnalisation :** `setColorScheme`, `setShowTitle` etc. relèvent du guide de personnalisation (non consulté : **à vérifier**) ; onglets partiels (partial), préchauffage (`CustomTabsClient`, `CustomTabsServiceConnection`) idem.
- **Auth Tab :** `AuthTabIntent.Builder().build()` puis `launch(launcher, uri, redirectScheme)` ou hôte + chemin pour un App Link HTTPS ; résultat par callback via Activity Result ; `CustomTabsClient#isAuthTabSupported()` pour tester ; sinon repli sur Custom Tab (résultat annulé à la fermeture). Étudier le guide `guide-auth-tab` avant intégration.
- **Compose :** appel direct depuis un `onClick` avec `LocalContext.current` ; l'URL vient du `ViewModel` (jamais construite avec des entrées non validées).
- **Sécurité :** HTTPS uniquement ; valider le domaine ; ne jamais passer de jeton dans l'URL ; la redirection de retour est une entrée non fiable (valider `state`/code côté serveur, PKCE) ; `security-mobile-audit` pour les deep links.
- **Accessibilité :** libellé d'action explicite (« Ouvrir dans le navigateur »), indiquer que le contenu s'ouvre hors de l'app.

## Déroulé
1. Choisir Custom Tab ou Auth Tab ; valider l'URL.
2. Lancer ; gérer le retour (App Link/schéma) dans `onNewIntent`/launcher.
3. Prévoir le repli sans navigateur compatible.
4. Tester : navigateur par défaut différent, absence de Chrome, retour d'authentification.

## Format de sortie
Fonction `openUrl`, éventuel launcher Auth Tab, manifeste de redirection, notes de sécurité.

## Règles de qualité
- **Cache local d'abord :** l'écran appelant reste fonctionnel avec ses données locales ; rafraîchir au retour depuis le serveur.
- Textes dans `strings.xml` ; décisions (autorisation, droits) côté serveur après authentification ; aucun secret ni jeton en dur ou dans l'URL.

## Gestion des exceptions
- **Aucun navigateur :** `ActivityNotFoundException` possible (**à vérifier**) → message et copie du lien.
- **Émulateur vs appareil :** navigateur de l'émulateur parfois absent/ancien ; valider sur appareil.
- **Dépréciations :** non relevées (à vérifier) ; Auth Tab remplace le schéma Custom Tab d'authentification.
- **Alternatives :** `WebView` (contrôlé), Credential Manager pour Google Sign-In.

## Exemples pratiques (non compilés)
```kotlin
fun openInCustomTab(context: Context, url: String) {
    val uri = url.toUri()
    require(uri.scheme == "https") { "HTTPS requis" }
    CustomTabsIntent.Builder().build().launchUrl(context, uri)
}
```
Vérification (import `toUri`, compilation) à confier à `developer-android`.

## Sources (consultées le 2026-11-28)
- https://developer.chrome.com/docs/android/custom-tabs/guide-get-started (dépendance, `launchUrl`, repli, App Links)
- https://developer.android.com/jetpack/androidx/releases/browser (1.10.0, 2026-03-25)
- https://developer.chrome.com/docs/android/custom-tabs/guide-auth-tab (Auth Tab, via résultats de recherche)
- Non consultées (à vérifier) : personnalisation, préchauffage, onglets partiels.
- Référence : androidx.browser 1.10.0.
