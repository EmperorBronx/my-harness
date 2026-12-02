---
name: using-appintents-in-swift
description: Guides the use of the native App Intents framework in Swift 6—AppIntent, @Parameter, AppEntity, EntityQuery, AppEnum, AppShortcutsProvider and phrases, IntentResult and dialogs, WidgetConfigurationIntent, foreground/background modes and dependencies. Use when a feature exposes actions to Siri, Shortcuts, Spotlight, widgets or controls on iOS 17+.
---

# Utiliser App Intents en Swift 6

## Objectif principal
Fournir à `developer-swift` les API App Intents confirmées par la documentation Apple pour exposer des actions et des entités de l'app au système (Siri, Raccourcis, Spotlight, widgets, contrôles), en Swift 6 strict.

## Déclencheurs
- Action déclenchable par Siri/Raccourcis/Spotlight, App Shortcuts avec phrases.
- Entités de l'app (objets recherchables par le système), énumérations de paramètres.
- Configuration d'un widget (`WidgetConfigurationIntent`), bouton interactif de widget, contrôle.

## Données d'entrée
- **Obligatoire :** action à exposer, données requises (paramètres), résultat attendu.
- **Optionnel :** iOS minimal (défaut : 17), exécution premier plan/arrière-plan, entités à indexer, phrases Siri.

## Disponibilité
- `import AppIntents`. `AppIntent`, `AppEntity`, `AppEnum`, `EntityQuery`, `EntityStringQuery`, `AppShortcutsProvider`, `AppShortcut`, `IntentDialog`, `IntentResult`, `OpenIntent`, `AppDependencyManager`, `IntentAuthenticationPolicy` : **iOS 16.0** (confirmé). `WidgetConfigurationIntent` et `LiveActivityIntent` : **iOS 17.0**. `IndexedEntity`, `OpenURLIntent` : **iOS 18.0**. `ControlConfigurationIntent` : iOS 18.0. `IntentModes` et `supportedModes` : **iOS 26.0** (écart : au-dessus de l'hypothèse iOS 17 ; protéger par `#available` ou utiliser `openAppWhenRun`, déprécié, selon la doc). `SnippetIntent` : iOS 26.0.
- Capacité Xcode et clé `Info.plist` : **aucune** citée dans les pages consultées. Intents dans une extension ou une bibliothèque : partage de code entre cibles (package App Intents) : **à vérifier**. Les textes (titres, phrases) sont localisés (catalogue de chaînes ; format exact pour les phrases d'App Shortcuts : à vérifier).

## Instructions de fonctionnement
- **Intent :** `struct X: AppIntent { static var title: LocalizedStringResource { ... }; static var description = IntentDescription("..."); @Parameter(title: ...) var p: String; func perform() async throws -> some IntentResult }` (`perform() async throws -> Self.PerformResult`, confirmé). `parameterSummary` (`static var ... : some ParameterSummary`) pour Raccourcis. `AppIntent` est `Sendable` (confirmé).
- **Résultats :** `.result()`, `.result(dialog:)`, `.result(value:)` (`ReturnsValue`), `.result(dialog:view:)` (snippet), `.result(opensIntent:)`. `IntentDialog(full:supporting:)` : le système peut ne pas afficher dialogue/snippet (doc) : la logique ne doit pas en dépendre.
- **Entités :** `AppEntity` (`Identifiable`, `ID: Sendable`, `defaultQuery`, représentation d'affichage via `DisplayRepresentable`) ; `EntityQuery` : `entities(for identifiers:) async throws -> [Entity]` et `suggestedEntities() async throws`. `EntityStringQuery` : `entities(matching:)`. Énumération statique : `AppEnum` (`RawValue: LosslessStringConvertible`).
- **App Shortcuts :** `AppShortcutsProvider` avec `static var appShortcuts: [AppShortcut]` (`@AppShortcutsBuilder`), `AppShortcut(intent:phrases:shortTitle:systemImageName:)`. Règles précises des phrases (inclure le nom de l'app via `\(.applicationName)`) : **à vérifier**.
- **Exécution :** concevoir pour l'arrière-plan ; premier plan via `supportedModes` (iOS 26) ; `LongRunningIntent`, `CancellableIntent`, `UndoableIntent` existent (cités par la doc, signatures non lues). `OpenIntent` (`target`) pour ouvrir un élément ; `OpenURLIntent` (iOS 18) pour un lien universel.
- **Dépendances :** `@Dependency` + `AppDependencyManager.shared.add(key:dependency:)` à l'initialisation de l'app, pour exposer cache/dépôt aux intents.
- **Sécurité :** `authenticationPolicy` : `.alwaysAllowed`, `.requiresAuthentication`, `.requiresLocalDeviceAuthentication` (confirmé) : exiger l'authentification pour toute action sensible/écran verrouillé.
- **Widgets :** `WidgetConfigurationIntent` pour `AppIntentConfiguration` (voir `developer-swift-lib-widgetkit`) ; un intent exécuté par un widget n'est pas compté dans le budget de rechargement (doc WidgetKit).
- **Swift 6 :** les intents sont des structs `Sendable` : stocker uniquement des valeurs `Sendable` ; accéder aux données via une dépendance isolée par acteur (`actor`/`@MainActor`) ; `perform()` peut s'exécuter dans un autre processus (extension) : ne pas supposer l'état de l'UI, ni un singleton initialisé ; annotation d'isolation de `perform()` : à vérifier. `AppEntity` doit être `Sendable` (son ID l'est).
- **Accessibilité :** titres et dialogues clairs, courts, localisés (lus par Siri) ; ne pas dépendre d'un snippet visuel seul ; libellés VoiceOver dans les vues snippet ; Dynamic Type dans ces vues.
- **Confidentialité :** n'exposer au système que les entités nécessaires (`IndexedEntity` alimente Spotlight : pas de donnée sensible sans besoin) ; ne pas journaliser les paramètres ; Apple peut extraire des données anonymisées d'App Shortcuts (phrases, titres) pour l'entraînement (doc) : pas de donnée personnelle dans ces textes.

## Déroulé
1. Lister les actions utiles et leurs paramètres ; décider arrière-plan ou premier plan.
2. Modéliser entités (`Sendable`) et requêtes lisant **le cache local d'abord**.
3. Implémenter `perform()` en déléguant au code métier existant (l'intent reste un mince adaptateur) ; erreurs typées localisées.
4. Déclarer `AppShortcutsProvider` et phrases localisées ; politique d'authentification.
5. Tester logique (unitaires, dépendances injectables) ; valider dans Raccourcis/Siri sur appareil.

## Format de sortie
Code Swift 6 (intents, entités, requêtes, provider) + chaînes à ajouter dans `Localizable.xcstrings` + points à valider dans Xcode.

## Règles de qualité
- **Cache local d'abord** pour les entités et résultats issus du serveur (voir `developer-front-cache`) ; le serveur reste la source de vérité et applique les règles.
- Textes dans `Localizable.xcstrings`.
- Aucune règle métier dupliquée côté client : l'intent appelle les mêmes services que l'app (validation, droits : serveur).
- Aucun secret en clair ; Swift 6 strict ; pas de dépendance tierce.

## Gestion des exceptions
- **Utilisateur non connecté / session expirée :** erreur localisée et, si besoin, ouverture de l'app (`OpenIntent`) ; `authenticationPolicy` adaptée.
- **Hors ligne :** utiliser le cache ou mettre l'action en file ; message clair.
- **Entité introuvable (supprimée) :** `entities(for:)` ne renvoie que les entités existantes ; gérer le cas dans `perform()`.
- **Dépréciations :** `openAppWhenRun`, `requestConfirmation(result:confirmationActionName:showPrompt:)` et `requestConfirmation(output:...)` (rubrique « Deprecated » de `AppIntent`) ; remplaçant pour l'ouverture au premier plan : `supportedModes` (iOS 26).
- **Simulateur vs appareil :** Siri et Spotlight à valider sur appareil.

## Exemples pratiques (non compilés)
```swift
import AppIntents

struct MarkAsRead: AppIntent {
    static var title: LocalizedStringResource { "Marquer comme lu" }
    static var description = IntentDescription("Marque un élément comme lu.")

    @Parameter(title: "Identifiant")
    var itemID: String

    @Dependency
    private var repository: ItemRepository // à enregistrer via AppDependencyManager

    func perform() async throws -> some IntentResult & ProvidesDialog {
        try await repository.markAsRead(id: itemID) // le serveur valide
        return .result(dialog: "C'est fait.")
    }

    static var parameterSummary: some ParameterSummary {
        Summary("Marquer \(\.$itemID) comme lu")
    }
}

struct AppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: MarkAsRead(),
            phrases: ["Marquer comme lu dans \(.applicationName)"],
            shortTitle: "Marquer comme lu",
            systemImageName: "checkmark"
        )
    }
}
```
Non compilé ; `ItemRepository` fictif ; `.result(dialog:)` avec un littéral, `AppShortcut` sans paramètre et isolation de `repository` : à vérifier dans Xcode.

## Sources (consultées le 2026-11-28, via l'API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/appintents/appintent ; `/appentity` ; `/entityquery` ; `/entitystringquery` ; `/appenum` ; `/appshortcutsprovider` ; `/appshortcut` ; `/appshortcutphrase` ; `/intentresult` ; `/intentdialog` ; `/openintent` ; `/openurlintent` ; `/indexedentity` ; `/intentmodes` ; `/intentauthenticationpolicy` ; `/appdependencymanager` ; `/widgetconfigurationintent` ; `/liveactivityintent` ; `/controlconfigurationintent` ; `/snippetintent`
- https://developer.apple.com/documentation/appintents/creating-your-first-app-intent ; `/app-intents`
- Pages HTML (JavaScript) et sessions WWDC (10169, 10170 citées par la doc) non consultées. Xcode non vérifié.
