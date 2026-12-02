---
name: using-widgetkit-in-swift
description: Guides the use of the native WidgetKit framework (with ActivityKit for Live Activities) in Swift 6 and SwiftUI—widget extension, StaticConfiguration and AppIntentConfiguration, timeline providers and reload budget, WidgetCenter, container background, Live Activities and Dynamic Island. Use when a feature adds a Home Screen/Lock Screen widget, a configurable widget or a Live Activity on iOS 17+.
---

# Utiliser WidgetKit (et ActivityKit) en Swift 6

## Objectif principal
Fournir à `developer-swift` les API WidgetKit/ActivityKit confirmées par la documentation Apple pour créer une extension de widget, fournir ses timelines, la configurer par App Intent et, si besoin, piloter une Live Activity, en Swift 6 strict.

## Déclencheurs
- Widget d'écran d'accueil, d'écran verrouillé (familles `accessory*`), widget configurable, rafraîchissement d'un widget depuis l'app.
- Live Activity / Dynamic Island (suivi d'une commande, d'un événement en cours).
- Contrôles du Centre de contrôle (`ControlWidgetButton`, iOS 18) : mentionnés seulement, à approfondir.

## Données d'entrée
- **Obligatoire :** type de contenu à afficher, tailles (`WidgetFamily`), source des données.
- **Optionnel :** iOS minimal (défaut : 17), configuration utilisateur, besoin de Live Activity, mises à jour par notification push.

## Justification du périmètre
ActivityKit est inclus dans cette skill : une Live Activity se déclare dans la même extension de widget (`ActivityConfiguration` est un type WidgetKit) et partage son UI SwiftUI et son cycle ; la doc ActivityKit recommande de les implémenter ensemble. Seul le démarrage/mise à jour/fin (`Activity`) relève d'ActivityKit.

## Disponibilité
- `import WidgetKit` (+ `import SwiftUI`, `import AppIntents` pour la configuration, `import ActivityKit` pour les Live Activities).
- iOS : `Widget`, `StaticConfiguration`, `TimelineProvider`, `Timeline`, `TimelineEntry`, `WidgetCenter`, `WidgetFamily` : **14.0**. `AppIntentConfiguration`, `AppIntentTimelineProvider`, `WidgetConfigurationIntent` : **17.0** (confirmé). `containerBackground(for:alignment:content:)` : **17.0**. `WidgetRenderingMode` : 16.0. `ActivityAttributes`/`Activity`/`ActivityConfiguration`/`DynamicIsland` : **16.1** ; `ActivityContent` : 16.2. `ControlWidgetButton`/`ControlConfigurationIntent` : 18.0. `RelevanceConfiguration` : watchOS 26 seulement. Aucun écart par rapport à l'hypothèse iOS 17 pour les widgets ; les Live Activities restent disponibles en iOS 17.
- Capacité/cible Xcode : cible *Widget Extension* (File > New > Target > Application Extension). Pour la galerie de widgets, l'app doit avoir été lancée au moins une fois (doc). Décocher *Include Live Activity* / *Include Configuration App Intent* si non voulus.
- `Info.plist` : `NSSupportsLiveActivities` (Boolean `YES`, « Supports Live Activities ») dans l'`Info.plist` de l'app pour les Live Activities (confirmé). Notifications push ActivityKit : capacités/entitlements à **vérifier** (non lus). Partage de données app/extension : capacité *App Groups* (identifiant `group.…`) sur l'app et l'extension, voir « Cache partagé et états » ; nom exact de la capacité dans Xcode : à vérifier.

## Instructions de fonctionnement
- **Widget :** `struct MonWidget: Widget { var body: some WidgetConfiguration { StaticConfiguration(kind:provider:content:) ... } }` avec `@main` (une seule) ou `WidgetBundle` pour plusieurs. Modificateurs : `.configurationDisplayName(_:)`, `.description(_:)`, `.supportedFamilies([...])`. `kind` est la clé utilisée pour recharger.
- **Familles :** `systemSmall`, `systemMedium`, `systemLarge`, `systemExtraLarge`, `accessoryCircular`, `accessoryRectangular`, `accessoryInline` (`accessoryCorner` : watchOS). Lire `@Environment(\.widgetFamily)` pour adapter la vue ; `\.widgetRenderingMode` (`fullColor`, `accented`, `vibrant`).
- **Fond :** `.containerBackground(for: .widget) { ... }` (iOS 17) ; `widgetURL(_:)` pour le lien profond vers l'app.
- **Timeline :** `TimelineProvider` (`placeholder(in:)`, `getSnapshot(in:completion:)`, `getTimeline(in:completion:)`) ou, pour un widget configurable, `AppIntentTimelineProvider` avec `placeholder(in:)`, `snapshot(for:in:) async`, `timeline(for:in:) async -> Timeline<Entry>`. `Timeline(entries:policy:)` avec `.atEnd`, `.after(_:)`, `.never`. Un `TimelineEntry` expose `date` (et `relevance`).
- **Configuration :** `AppIntentConfiguration(kind:intent:provider:content:)` avec un type `WidgetConfigurationIntent` (voir `developer-swift-lib-appintents`).
- **Rechargement depuis l'app :** `WidgetCenter.shared.reloadTimelines(ofKind:)`, `reloadAllTimelines()`, `getCurrentConfigurations(_:)` ; ne recharger que si un widget concerné existe.
- **Budget (doc) :** les rechargements sont budgétés par widget sur 24 h (typiquement 40 à 70 pour un widget très consulté) ; entrées espacées d'au moins ~5 min ; ne comptent pas : app au premier plan, exécution d'un App Intent par le widget, changement de locale/Dynamic Type. Ne pas recharger sur changement d'apparence/locale. Dates dynamiques (`Text(date, style:)`) pour les compteurs sans rechargement (détail : à vérifier).
- **Réseau :** le widget peut charger des données via `URLSession` avant de renvoyer la timeline ; limiter la charge serveur si beaucoup d'appareils utilisent `.after(_:)` à la même date (doc).
- **Live Activity :** `ActivityAttributes` (données statiques + `ContentState` dynamique, `Codable`), `ActivityConfiguration(for:content:dynamicIsland:)`, `DynamicIsland(expanded:compactLeading:compactTrailing:minimal:)`. Démarrage : `Activity.request(attributes:content:pushType:)` avec `ActivityContent(state:staleDate:relevanceScore:)`, depuis l'app au premier plan ; `update(_:)`, `end(_:dismissalPolicy:)` (`.default`, `.immediate`, `.after(_:)`). Vérifier `ActivityAuthorizationInfo().areActivitiesEnabled` et gérer `ActivityAuthorizationError`. Limites (doc) : 8 h actives puis jusqu'à 4 h sur l'écran verrouillé, données statiques + dynamiques ≤ 4 Ko, pas d'accès réseau ni localisation dans la Live Activity, images de taille ≤ à la présentation. Démarrage en arrière-plan : intent conforme à `LiveActivityIntent` (iOS 17).
- **Swift 6 :** `Widget`, `WidgetBundle`, `StaticConfiguration` et `AppIntentConfiguration` sont `@MainActor` (confirmé). Entrées de timeline et `ContentState` : structs de valeurs `Sendable`/`Hashable`, sans référence à des classes de l'app ; l'extension est un processus séparé : ne pas dépendre de singletons de l'app. Préférer les variantes `async` d'`AppIntentTimelineProvider`. `TimelineEntry` n'est pas confirmé `Sendable` (à vérifier).
- **Accessibilité :** widgets en `accessibilityLabel`/`accessibilityValue` combinés (`accessibilityElement(children: .combine)`), polices système pour Dynamic Type (les widgets changent de taille de texte sans budget), contraste en modes `accented`/`vibrant`, ne pas coder l'état par la seule couleur, texte alternatif pour les images.
- **Confidentialité :** un widget est visible écran verrouillé : ne pas y afficher de donnée sensible sans option (`redacted`/« données sensibles » : à vérifier) ; aucun secret en clair dans l'extension ; jeton d'authentification lu depuis le Keychain partagé (groupe d'accès : à vérifier).

## Cache partagé et états (ajout 2026-11-28)
- **Cache partagé :** l'app prépare les données et les range dans un conteneur de groupe partagé ; le widget lit ce cache (doc `TimelineProvider` : « Use a shared group container », données tenues à jour par l'app via le traitement en arrière-plan, `reloadTimelines` seulement quand l'information affichée change). Accès : `FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:)` (iOS 7.0) ; en iOS l'identifiant commence par `group.` et la méthode renvoie `nil` si l'identifiant est invalide (tester le `nil`) ; le répertoire est supprimé quand toutes les apps du groupe sont désinstallées ; seul `Library/Caches` est créé automatiquement ; coordonner la structure entre app et extension. `UserDefaults(suiteName:)` partage aussi des préférences dans un groupe (doc Keychain/App Groups) : réserver aux petits réglages, pas aux données métier.
- **SwiftData :** voir `developer-swift-lib-swiftdata`. Le partage d'un store SwiftData avec une extension via un App Group n'est **pas confirmé** par cette skill ni par les pages lues ici : à vérifier (emplacement du store, accès concurrent app/extension) ; à défaut, partager un fichier/une base simple dans le conteneur de groupe, ou un instantané `Codable` produit par l'app.
- **Source de vérité :** le serveur ; le cache n'est qu'une copie d'affichage. Aucune règle métier dans l'extension : elle affiche les valeurs déjà calculées par le serveur/l'app.
- **Secrets :** ni secret ni jeton en clair dans le conteneur partagé (fichiers, `UserDefaults`). Si l'extension doit appeler l'API, jeton dans le Keychain partagé : la doc confirme qu'une app membre d'un App Group peut partager des éléments Keychain (depuis iOS 8) et qu'un groupe d'accès Keychain se déclare par la capacité *Keychain Sharing* ; l'App Group ne peut jamais être le groupe par défaut ; choix du groupe, attribut d'accessibilité et lecture en arrière-plan écran verrouillé : à vérifier. Préférer afficher uniquement le cache sans jeton dans l'extension.
- **États à gérer dans le code :**
  - *Placeholder* (`placeholder(in:)`) : représentation générique sans contenu spécifique, rendue aussi pendant un chargement en arrière-plan ou pour des données sensibles (doc). Peut être rendue avec `.redacted(reason: .placeholder)` (`RedactionReasons`, iOS 14.0).
  - *Snapshot* (`getSnapshot` / `snapshot(for:in:)`) : si `context.isPreview` est vrai (galerie), répondre vite avec des données d'exemple, sans réseau (doc).
  - *Périmé / hors ligne* : afficher la dernière entrée en cache avec indication de fraîcheur, sans effacer le contenu ; ne pas boucler les rechargements ; pour la fraîcheur, entrée avec date (`TimelineEntry.date`) comparée à l'affichage ; seuil d'obsolescence : décision produit, à faire fournir par le serveur/la spec.
  - *Non connecté* : vue dédiée (invite à ouvrir l'app via `widgetURL`) ; quand l'utilisateur se déconnecte, vider le cache partagé et appeler `WidgetCenter.shared.reloadAllTimelines()` (la doc donne cet exemple pour la déconnexion).
  - *Contenu sensible* : marquer les vues avec `privacySensitive(_:)` (iOS 15.0) ; si l'utilisateur masque les données sensibles (Réglages > Face ID et code > accès lorsque verrouillé, Toujours activé), WidgetKit rend un placeholder ou les masquages configurés ; personnaliser via `redactionReasons` dans l'environnement, et `unredacted()` pour exclure une vue du masquage. Alternative si tout le widget est sensible : capacité *Data Protection* sur l'extension avec l'entitlement `com.apple.developer.default-data-protection` (valeurs `NSFileProtectionComplete`, `NSFileProtectionCompleteUnlessOpen`, `NSFileProtectionCompleteUntilFirstUserAuthentication`, `NSFileProtectionNone`) ; niveau à choisir avec la sécurité : à vérifier.
- **Conception :** pour décider de l'opportunité d'un widget, tailles, hiérarchie, fraîcheur et états visuels, voir la skill `designer-mobile-widgets`.

```swift
// Non compilé : extrait d'un provider (état non connecté / sensible)
struct AccountEntry: TimelineEntry {
    let date: Date
    let state: State
    enum State: Sendable { case signedOut, offline(lastTitle: String), ready(title: String) }
}

struct AccountView: View {
    let entry: AccountEntry
    var body: some View {
        switch entry.state {
        case .signedOut: Text("Ouvrez l'app pour vous connecter") // Localizable.xcstrings
        case .offline(let t), .ready(let t): Text(t).privacySensitive()
        }
    }
}

func containerURL() -> URL? {
    FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.example.app") // nil si invalide
}
```
Ce code : non compilé ; identifiant de groupe fictif, pas de logique métier, conformité `Sendable` de l'entrée : à vérifier.

## Déroulé
1. Confirmer iOS minimal, familles, besoin de configuration et de Live Activity.
2. Créer la cible Widget Extension ; déclarer `NSSupportsLiveActivities` si Live Activity ; partager modèles et cache entre app et extension (via cible commune/groupe : à vérifier).
3. Modéliser entrée/état en structs `Sendable` ; la timeline lit **le cache local d'abord**, puis le serveur si nécessaire (le serveur reste la source de vérité).
4. Implémenter provider, vue, `containerBackground`, `widgetURL`, états placeholder/vide/erreur/déconnecté.
5. Recharger depuis l'app avec `WidgetCenter` aux seuls moments utiles ; tester en preview de timeline et sur appareil.

## Format de sortie
Code SwiftUI/Swift 6 (extension + points d'appel côté app) + liste des cibles/clés `Info.plist`/capacités à ajouter + points à valider dans Xcode.

## Règles de qualité
- **Cache local d'abord** (voir `developer-front-cache`) ; l'extension n'est pas toujours active, jamais d'appel réseau bloquant dans la vue.
- Tous les textes (nom, description de galerie, vues, libellés) dans `Localizable.xcstrings` (cible de l'extension comprise).
- Aucune règle métier dupliquée côté client (calculs, tarifs, éligibilité : serveur) ; le widget affiche.
- Aucun secret en clair dans l'extension ; Swift 6 strict ; pas de dépendance tierce.

## Gestion des exceptions
- **Pas de données / hors ligne :** afficher la dernière entrée en cache avec indication de fraîcheur ; politique `.after(_:)` raisonnable.
- **Budget épuisé :** ne pas contourner par des rechargements en boucle.
- **Live Activities désactivées par l'utilisateur ou limite atteinte :** gérer l'erreur de `request`, ne pas planter ; terminer toujours l'activité à la fin de la tâche.
- **Simulateur vs appareil :** comportement du budget, des Live Activities et des push à valider sur appareil.
- **Dépréciations :** variantes à `completion` de `TimelineProvider` restent valides mais préférer `AppIntentTimelineProvider` async ; anciens widgets `IntentConfiguration` (SiriKit) non traités (à vérifier).

## Exemples pratiques (non compilés)
```swift
import WidgetKit
import SwiftUI
import AppIntents

struct StatusEntry: TimelineEntry {
    let date: Date
    let title: String
}

struct SelectionIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource { "Choisir" }
}

struct StatusProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> StatusEntry { StatusEntry(date: .now, title: "—") }
    func snapshot(for configuration: SelectionIntent, in context: Context) async -> StatusEntry {
        StatusEntry(date: .now, title: "—")
    }
    func timeline(for configuration: SelectionIntent, in context: Context) async -> Timeline<StatusEntry> {
        let entry = StatusEntry(date: .now, title: "…") // lire le cache local d'abord
        return Timeline(entries: [entry], policy: .after(.now.addingTimeInterval(15 * 60)))
    }
}

struct StatusWidget: Widget {
    let kind = "app.status"
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: SelectionIntent.self, provider: StatusProvider()) { entry in
            Text(entry.title)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Statut")
        .description("Affiche le statut.")
        .supportedFamilies([.systemSmall, .accessoryRectangular])
    }
}
```
Ce code : non compilé ; `.fill.tertiary`, `Context` implicite et conformité `Sendable` : à vérifier dans Xcode.

## Sources (consultées le 2026-11-28, via l'API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/widgetkit (`timelineprovider`, `appintenttimelineprovider`, `timeline`, `timelineentry`, `timelinereloadpolicy`, `widgetcenter`, `widgetfamily`, `staticconfiguration`, `appintentconfiguration`, `widgetrenderingmode`, `activityconfiguration`, `dynamicisland`, `controlwidgetbutton`, `relevanceconfiguration`)
- https://developer.apple.com/documentation/widgetkit/creating-a-widget-extension ; `/keeping-a-widget-up-to-date`
- https://developer.apple.com/documentation/swiftui/widget ; `/widgetbundle` ; `/view/containerbackground(for:alignment:content:)` ; `/view/widgeturl(_:)` ; `/environmentvalues/widgetfamily`
- https://developer.apple.com/documentation/appintents/widgetconfigurationintent ; `/liveactivityintent`
- https://developer.apple.com/documentation/activitykit (`activity`, `activityattributes`, `activitycontent`, `activityauthorizationinfo`, `displaying-live-data-with-live-activities`)
- Ajout (consulté le 2026-11-28, API JSON) : https://developer.apple.com/documentation/widgetkit/creating-a-widget-extension (placeholder, snapshot, données sensibles, Data Protection) ; `/timelineprovider` (conteneur de groupe partagé) ; `/keeping-a-widget-up-to-date` (déconnexion, rechargement) ; https://developer.apple.com/documentation/swiftui/view/privacysensitive(_:) ; `/redactionreasons` ; https://developer.apple.com/documentation/foundation/filemanager/containerurl(forsecurityapplicationgroupidentifier:) ; https://developer.apple.com/documentation/security/sharing-access-to-keychain-items-among-a-collection-of-apps
- Sessions WWDC et pages HTML (rendues en JavaScript) non consultées. Référence : doc affichant des API iOS 26/27 ; Xcode non vérifié.
