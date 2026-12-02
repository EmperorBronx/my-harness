---
name: using-safariservices-in-swift
description: Guides the use of the native SafariServices framework in Swift 6 and SwiftUI—SFSafariViewController wrapped in UIViewControllerRepresentable, SFSafariViewController.Configuration, delegate, connection prewarming, SwiftUI Link and openURL, and the deprecation of SFAuthenticationSession. Use when a feature opens an external web page in an in-app browser on iOS 17+; embedded controlled content uses WebKit and sign-in uses AuthenticationServices.
---

# Utiliser SafariServices en Swift 6

## Objectif principal
Fournir à `developer-swift` l'ouverture de pages web externes dans un navigateur intégré sûr (`SFSafariViewController`), en Swift 6 strict. Ce navigateur partage les cookies et le remplissage automatique de Safari et n'est **pas** contrôlable par l'app (pas d'injection JS) : c'est ce qui le rend adapté aux pages externes.

## Déclencheurs
- Ouvrir CGU, politique de confidentialité, article, paiement externe autorisé.
- Choix entre `Link`/`openURL` (ouvre Safari), `SFSafariViewController` (dans l'app) et `WebView`/`WKWebView` (contenu maison).
- Connexion web : utiliser `ASWebAuthenticationSession` (skill `developer-swift-lib-authenticationservices`).

## Données d'entrée
- **Obligatoire :** URL (HTTP/HTTPS) et contexte d'ouverture.
- **Optionnel :** mode lecteur, style du bouton de fermeture, iOS minimal (défaut : 17).

## Disponibilité
- `import SafariServices` ; `SFSafariViewController` **iOS 9.0** ; `SFSafariViewController.Configuration` iOS 11.0 ; `dismissButtonStyle` iOS 11.0 ; `prewarmConnections(to:)` et `PrewarmingToken` iOS 15.0 (confirmés). **`SFAuthenticationSession` déprécié depuis iOS 12.0** (confirmé).
- SwiftUI : `Link` et `EnvironmentValues.openURL` iOS 14.0 ; `fullScreenCover(isPresented:onDismiss:content:)` iOS 14.0 (confirmés).
- Aucune permission, aucune clé `Info.plist`.

## Instructions de fonctionnement
- **Simple :** `Link("Conditions", destination: url)` ou `@Environment(\.openURL)` ouvre Safari (hors app).
- **Dans l'app :** `UIViewControllerRepresentable` retournant `SFSafariViewController(url:configuration:)` (init avec configuration : à vérifier) présenté par `.fullScreenCover`/`.sheet`. **Schéma `http`/`https` uniquement** (autre schéma : le contrôleur échoue, à vérifier) : valider l'URL avant.
- **Configuration :** `SFSafariViewController.Configuration` (mode lecteur, barre repliable : propriétés à vérifier).
- **Fermeture :** `SFSafariViewControllerDelegate` (`safariViewControllerDidFinish` : nom à vérifier) pour repasser l'état de présentation à `false`.
- **Pré-chargement :** `prewarmConnections(to:)` renvoie un `PrewarmingToken` à conserver tant que nécessaire (confirmé iOS 15).
- **Swift 6 :** `SFSafariViewController` est `@MainActor` (UI) ; le représentable et le coordinateur sont `@MainActor` ; la liaison `isPresented` est un `Binding<Bool>` mis à jour depuis le délégué principal.
- **Accessibilité :** libellé du déclencheur indiquant l'ouverture web (« ouvre dans le navigateur »), bouton Fermer natif accessible, Dynamic Type géré par la page.
- **Confidentialité :** `SFSafariViewController` partage l'état Safari (cookies) mais l'app **ne voit pas** l'URL parcourue ; ne jamais passer de jeton secret dans l'URL initiale ; préférer un lien à usage unique du serveur.

## Déroulé
1. Choisir : `Link` (hors app), `SFSafariViewController` (dans l'app), WebKit (contenu maison), AuthenticationServices (connexion).
2. Valider l'URL (HTTPS, domaine attendu).
3. Présenter via `fullScreenCover` avec le représentable ; gérer la fermeture.

## Format de sortie
Représentable SwiftUI + règle de validation d'URL.

## Règles de qualité
- L'URL (et les liens autorisés) viennent de la configuration/du serveur, pas codés en dur ; règles métier côté serveur.
- Contenu éditorial : afficher un résumé en cache local d'abord, ouvrir la page sur action explicite.
- Aucun secret dans l'URL. Textes dans `Localizable.xcstrings`. Swift 6 strict, aucune API inventée.

## Gestion des exceptions
- **URL invalide ou non HTTP(S) :** ne pas présenter, message.
- **Hors ligne :** la page affiche l'erreur navigateur ; prévenir avant d'ouvrir (`developer-swift-lib-network`).
- **Dépréciations :** `SFAuthenticationSession` (iOS 12) → `ASWebAuthenticationSession`.

## Exemples pratiques (non compilés)
```swift
import SwiftUI
import SafariServices

struct SafariView: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }
    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}

struct HelpLink: View {
    @State private var isPresented = false
    let url: URL
    var body: some View {
        Button("Lire les conditions") { isPresented = true }
            .fullScreenCover(isPresented: $isPresented) { SafariView(url: url).ignoresSafeArea() }
    }
}
```

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/safariservices (+ `/sfsafariviewcontroller`, `/sfsafariviewcontroller/configuration-swift.class`, `/sfsafariviewcontrollerdelegate`, `/sfsafariviewcontroller/dismissbuttonstyle-swift.property`, `/sfsafariviewcontroller/prewarmconnections(to:)`, `/sfsafariviewcontroller/prewarmingtoken`, `/sfauthenticationsession`)
- https://developer.apple.com/documentation/swiftui/link ; https://developer.apple.com/documentation/swiftui/environmentvalues/openurl
- Référence : iOS 17 cible, doc iOS 26 ; Xcode non vérifié.
