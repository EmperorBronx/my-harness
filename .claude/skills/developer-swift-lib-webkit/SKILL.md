---
name: using-webkit-in-swift
description: Guides the use of the native WebKit framework in Swift 6 and SwiftUI—the SwiftUI WebView and WebPage (iOS 26), WKWebView wrapped in UIViewRepresentable for iOS 17-25, WKNavigationDelegate navigation policy, JavaScript evaluation and message handlers, WKUserScript, website data stores, app-bound domains and security pitfalls. Use when a feature embeds web content in the app; use SafariServices for external pages and sign-in.
---

# Utiliser WebKit en Swift 6 (WebView SwiftUI, WKWebView)

## Objectif principal
Fournir à `developer-swift` l'intégration sûre de contenu web : `WebView`/`WebPage` natifs SwiftUI (iOS 26) et `WKWebView` pour les versions antérieures, en Swift 6 strict. Une `WebView` embarquée est une surface d'attaque : on privilégie `SFSafariViewController`/`ASWebAuthenticationSession` pour les pages externes et la connexion (voir `developer-swift-lib-safariservices`, `developer-swift-lib-authenticationservices`).

## Déclencheurs
- Afficher du HTML/une page de l'app (CGU, aide, contenu éditorial) dans l'interface.
- Pont JavaScript ↔ Swift, injection de script, contrôle de la navigation.
- Migrer un `UIViewRepresentable` autour de `WKWebView` vers `WebView` SwiftUI.

## Données d'entrée
- **Obligatoire :** origine du contenu (domaine de confiance, HTML local, URL externe) et besoin d'interaction JS.
- **Optionnel :** iOS minimal (défaut : 17 → `WKWebView` ; 26 → `WebView`).

## Disponibilité
- `import WebKit` ; framework référencé **iOS 16.0** dans la doc (page racine) ; **`WebView` (SwiftUI) et `WebPage` : iOS 26.0** (confirmé) ; `WKWebView`, `WKWebViewConfiguration`, `WKUserScript`, `WKPreferences` : iOS 8.0 ; `WKContentWorld` iOS 14 ; `callAsyncJavaScript(_:arguments:in:contentWorld:)` iOS 15 ; `isInspectable` **iOS 16.4** ; `limitsNavigationsToAppBoundDomains` iOS 14 (confirmés).
- **Info.plist :** aucune permission pour afficher du web. Caméra/micro/localisation demandés par la page déclenchent les invites système de l'app (clés `NS…UsageDescription` correspondantes). Domaines liés à l'app : clé `WKAppBoundDomains` (à vérifier). ATS : le contenu non chiffré est bloqué par défaut ; ne pas affaiblir ATS sans validation sécurité.
- Pas de capacité Xcode.

## Instructions de fonctionnement
- **iOS 26 – `WebView` :** `WebView(url:)` pour un affichage simple ; `WebView(page)` avec un **`WebPage`** (`@Observable`) pour contrôler le parcours : `title`, `url`, `isLoading`, `estimatedProgress`, `load(_:)` (URL, `URLRequest`, `load(html:baseURL:)`), `reload(fromOrigin:)`, `stopLoading()`, `backForwardList`, `navigations` (séquence d'événements), `callJavaScript(_:arguments:in:contentWorld:)`, `isInspectable`, `NavigationDeciding` pour autoriser/refuser des navigations, `URLSchemeHandler` pour des schémas personnalisés (confirmés). Un `WebPage` ne se lie qu'à **une** `WebView` à la fois (confirmé). Modificateurs : `webViewBackForwardNavigationGestures(_:)`, `webViewLinkPreviews(_:)`, `webViewScrollPosition(_:)`, `webViewContentBackground(_:)`…
- **iOS 17–25 – `WKWebView` :** l'envelopper dans `UIViewRepresentable`. Contrôle de navigation par `WKNavigationDelegate` (`decidePolicyFor navigationAction` : autoriser seulement les domaines attendus, ouvrir le reste dans Safari). Chargement : `load(_:)`, `loadHTMLString(_:baseURL:)` (confirmé).
- **JavaScript :** exécuter avec `evaluateJavaScript` ou `callAsyncJavaScript(_:arguments:in:contentWorld:)` (passer les arguments en paramètres, **jamais** par concaténation de chaînes) ; isoler dans un `WKContentWorld` dédié. Messages JS → Swift : `WKScriptMessageHandler` / `WKScriptMessageHandlerWithReply` ; valider et typer chaque message comme une entrée non fiable.
- **Données de site :** `WKWebsiteDataStore.default()` (persistant) ou `.nonPersistent()` (navigation privée) ; vider à la déconnexion. Pas de partage automatique des cookies avec `URLSession` : transmettre explicitement si nécessaire.
- **Débogage :** `isInspectable = true` uniquement en `DEBUG` (iOS 16.4+, confirmé).
- **Swift 6 :** `WKWebView`, `WKWebViewConfiguration` et les délégués sont `@MainActor` : tout le code WebKit vit sur le thread principal. Rendre le coordinateur `@MainActor`, ses méthodes de délégué `nonisolated` si le protocole l'exige puis `MainActor.assumeIsolated`/`Task { @MainActor }` (signature de délégué isolé : à vérifier à la compilation). Les valeurs retournées par JS (`Any`) doivent être converties en types `Sendable` avant de quitter le principal.
- **Accessibilité :** la page web est accessible si son HTML l'est ; fournir un titre de vue, un bouton de fermeture, respecter Dynamic Type (`<meta viewport>` et CSS relatif), thème sombre (`webViewContentBackground`).
- **Confidentialité/sécurité :** n'afficher que du contenu de confiance en HTTPS ; ne jamais injecter de jeton dans l'URL ; ne pas exposer d'API native sensible au JS sans liste blanche ; `hasOnlySecureContent` et `serverTrust` pour inspecter (confirmés sur `WebPage`).

## Déroulé
1. Choisir : page externe → SafariServices ; contenu maison → WebKit.
2. iOS 26 : `WebView` + `WebPage` ; sinon `WKWebView` enveloppé.
3. Définir la liste blanche de domaines et la politique de navigation.
4. Brancher le pont JS minimal, tester Dynamic Type, mode sombre, hors ligne.

## Format de sortie
Code Swift 6 (vue SwiftUI + éventuel coordinateur) + liste blanche de domaines + messages JS autorisés.

## Règles de qualité
- Règles métier et autorisations côté serveur ; le JS de la page n'est jamais une autorité côté client.
- Hors ligne ou chargement : afficher un écran/cache local (HTML mis en cache) d'abord, puis la page ; gérer `didFail`.
- **Aucun secret en dur** dans le HTML/JS embarqué, ni jeton dans les URLs ; domaines de confiance configurés, pas codés dans la vue.
- Textes natifs dans `Localizable.xcstrings`. Swift 6 strict, aucune API inventée. Revue `security-mobile-audit` (WebViews, schémas, ponts JS).

## Gestion des exceptions
- **Échec de chargement/TLS invalide :** message explicite, option Réessayer ; ne jamais accepter un certificat invalide.
- **Navigation vers un domaine inconnu :** bloquer ou ouvrir dans Safari.
- **Processus web terminé (mémoire) :** recharger (`webViewWebContentProcessDidTerminate`, nom à vérifier).
- **Simulateur :** comportement média/caméra limité ; valider sur appareil.

## Exemples pratiques (non compilés)
```swift
import SwiftUI
import WebKit

// iOS 26+
struct HelpView: View {
    @State private var page = WebPage()

    var body: some View {
        NavigationStack {
            WebView(page)
                .navigationTitle(page.title)
                .overlay { if page.isLoading { ProgressView() } }
        }
        .task { page.load(URL(string: "https://example.com/help")!) }
    }
}
```
Pour iOS 17–25 : `UIViewRepresentable` autour de `WKWebView` avec un `WKNavigationDelegate` filtrant les domaines ; type de retour de `page.load(_:)` et usage de `page.title` comme `String` : à valider à la compilation.

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/webkit (+ `/webview-swift.struct`, `/webpage`, `/wkwebview`, `/wkwebviewconfiguration`, `/wknavigationdelegate`, `/wkscriptmessagehandler`, `/wkwebsitedatastore`, `/wkuserscript`, `/wkcontentworld`, `/wkwebview/callasyncjavascript(_:arguments:in:contentworld:)`, `/wkwebview/isinspectable`, `/wkwebviewconfiguration/limitsnavigationstoappbounddomains`)
- Non lus : clé `WKAppBoundDomains`, guides de sécurité WebKit. Référence : iOS 17 cible, doc iOS 26 ; Xcode non vérifié.
