---
name: using-network-in-swift
description: Guides the use of the native Network framework in Swift 6—NWPathMonitor connectivity monitoring (async sequence on iOS 17), NWPath status, isExpensive/isConstrained, interface types, offline banners, NWConnection/NWBrowser for local network, NetworkConnection (iOS 26) and local-network permission keys. Use when a feature reacts to online/offline or metered networks or opens low-level or local connections; HTTP calls stay on URLSession.
---

# Utiliser Network (NWPathMonitor, hors-ligne) en Swift 6

## Objectif principal
Fournir à `developer-swift` la surveillance de la connectivité et les connexions bas niveau du framework Network, en Swift 6 strict. Les requêtes HTTP vers l'API restent dans la couche réseau (`developer-swift-6-network`, `URLSession`) ; ici on **observe** l'état du réseau pour adapter l'UI (bandeau hors ligne, synchronisation différée) sans jamais en faire la source de vérité d'une règle métier.

## Déclencheurs
- Bandeau « hors ligne », désactivation d'actions réseau, reprise automatique au retour du réseau.
- Adaptation au réseau payant (`isExpensive`) ou en mode économie de données (`isConstrained`).
- Connexions TCP/UDP/TLS ou découverte locale (Bonjour) sans bibliothèque tierce.

## Données d'entrée
- **Obligatoire :** comportement attendu hors ligne (lecture du cache, file d'attente d'écritures).
- **Optionnel :** type d'interface visé, iOS minimal (défaut : 17).

## Disponibilité
- `import Network` ; `NWPathMonitor`, `NWPath`, `NWConnection`, `NWListener`, `NWProtocolTLS` : **iOS 12.0** ; `isConstrained` : **iOS 13.0** ; `NWBrowser` : iOS 13.0 ; `NWPathMonitor.Iterator` (séquence asynchrone) : **iOS 17.0** ; **`NetworkConnection` et `NetworkListener` : iOS 26.0** (confirmés).
- **Info.plist (réseau local uniquement) :** `NSLocalNetworkUsageDescription` et `NSBonjourServices` (iOS 14, confirmés) pour tout accès au réseau local/Bonjour ; la surveillance de chemin seule ne demande aucune permission.
- Aucune capacité Xcode. L'accès aux informations Wi-Fi demande l'entitlement `com.apple.developer.networking.wifi-info` (confirmé), hors périmètre ici.

## Instructions de fonctionnement
- **Surveillance :** `NWPathMonitor()` (toutes interfaces), `NWPathMonitor(requiredInterfaceType:)` ou `init(prohibitedInterfaceTypes:)` (confirmés). Démarrage `start(queue:)`, arrêt `cancel()`, état courant `currentPath`, rappel `pathUpdateHandler`.
- **Séquence asynchrone (iOS 17) :** `for await path in monitor` (conformité à `AsyncSequence` via `NWPathMonitor.Iterator`, confirmée existante ; forme d'usage exacte à vérifier).
- **`NWPath` :** `status` (`.satisfied`, `.unsatisfied`, `.requiresConnection`), `isExpensive`, `isConstrained`, `usesInterfaceType(_:)` (`.wifi`, `.cellular`, `.wiredEthernet`…), `supportsDNS` (confirmés ; valeurs d'énumération à vérifier).
- **`satisfied` ne garantit pas l'accès à Internet** (portail captif, serveur indisponible) : l'échec d'une vraie requête reste la vérité. Ne pas bloquer une requête parce que `status != .satisfied` ; l'utiliser pour informer et pour déclencher une nouvelle tentative au retour du réseau. `URLSessionConfiguration.waitsForConnectivity` : à vérifier dans la doc `URLSession`.
- **Connexions :** `NWConnection` (délégué par `stateUpdateHandler`, file de dispatch) ; `NWListener` ; `NWBrowser` (découverte Bonjour). Depuis iOS 26, `NetworkConnection`/`NetworkListener` proposent une API moderne `async` (détails non lus : à vérifier avant usage). Pour du WebSocket/HTTP préférer `URLSession`.
- **Swift 6 :** encapsuler dans un **`@Observable @MainActor final class ConnectivityMonitor`** exposant `isOnline`, `isExpensive`, `isConstrained` ; la `Task` de `for await` est stockée et annulée dans `deinit`/à la disparition. Les rappels `pathUpdateHandler` tournent sur la file fournie : rebasculer vers `@MainActor`. Sendabilité de `NWPath` : à vérifier ; extraire des booléens `Sendable`.
- **Intégration SwiftUI :** injecter le moniteur dans l'environnement (`.environment(monitor)`), afficher un bandeau non bloquant.
- **Accessibilité :** annoncer le changement d'état (`AccessibilityNotification.Announcement`, à vérifier) ; ne pas signaler seulement par la couleur ; message clair et actionnable (« Réessayer »).
- **Confidentialité :** ne pas journaliser les interfaces/SSID ; la permission réseau local ne doit être demandée que si nécessaire.

## Déroulé
1. Décider du comportement hors ligne : lire le cache local, mettre les écritures en file.
2. Créer le moniteur unique de l'app (un seul `NWPathMonitor`).
3. Afficher l'état, relancer les synchronisations au retour du réseau.
4. Tester : mode avion, réseau limité (Network Link Conditioner), mode économie de données.

## Format de sortie
Code Swift 6 (moniteur `@Observable`, bandeau SwiftUI) + comportement hors ligne documenté.

## Règles de qualité
- **Cache local affiché d'abord** pendant les requêtes et hors ligne (`developer-front-cache`) ; aucune donnée métier ne dépend de l'état réseau ; règles métier et vérités côté serveur.
- Pas de sondage réseau par minuterie ; pas de secret en dur ; pas de dépendance tierce de réachabilité.
- Textes dans `Localizable.xcstrings`. Swift 6 strict, aucune API inventée.

## Gestion des exceptions
- **Simulateur :** reflète la connexion du Mac ; tester le mode avion sur appareil.
- **Réseau local refusé :** invite unique ; si refusée, expliquer et renvoyer vers les Réglages.
- **Dépréciations :** aucune confirmée pour `NWPathMonitor` ; ne pas utiliser `SCNetworkReachability` pour du neuf (à vérifier).

## Exemples pratiques (non compilés)
```swift
import Network
import Observation

@MainActor @Observable
final class ConnectivityMonitor {
    private(set) var isOnline = true
    private(set) var isExpensive = false
    @ObservationIgnored private var task: Task<Void, Never>?

    func start() {
        guard task == nil else { return }
        task = Task { [weak self] in
            for await path in NWPathMonitor() {
                self?.isOnline = path.status == .satisfied
                self?.isExpensive = path.isExpensive
            }
        }
    }
    func stop() { task?.cancel(); task = nil }
}
```
Passage de `NWPath` entre isolations et itération directe sur `NWPathMonitor()` : à valider à la compilation.

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/network (+ `/nwpathmonitor`, `/nwpath`, `/nwpath/status-swift.property`, `/nwpath/isexpensive`, `/nwpath/isconstrained`, `/nwconnection`, `/nwlistener`, `/nwbrowser`, `/nwpathmonitor/iterator`, `/networkconnection`, `/networklistener`)
- https://developer.apple.com/documentation/bundleresources/information-property-list/nslocalnetworkusagedescription (+ `nsbonjourservices`)
- Référence : iOS 17 cible, doc iOS 26 ; Xcode non vérifié.
