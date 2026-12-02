---
name: using-multipeerconnectivity-in-swift
description: Guides the use of the native Multipeer Connectivity framework in Swift 6—MCPeerID, MCSession, MCNearbyServiceAdvertiser and Browser, MCBrowserViewController, encryption preference, local network permission keys and the isolation of delegate callbacks. Use when a feature exchanges data directly between nearby Apple devices without a server on iOS 17+.
---

# Utiliser Multipeer Connectivity en Swift 6

## Objectif principal
Fournir à `developer-swift` l'échange pair à pair entre appareils Apple proches (Wi-Fi, Bluetooth), en Swift 6 strict. Pour les connexions réseau bas niveau ou la découverte Bonjour sur mesure, voir `developer-swift-lib-network` ; pour des accessoires BLE, `developer-swift-lib-corebluetooth`.

## Déclencheurs
- Partage de petits objets entre appareils proches (jeu local, transfert de fichier, collaboration hors ligne).
- Découverte de pairs avec invitation/acceptation.

## Données d'entrée
- **Obligatoire :** type de service (nom Bonjour), nature des données, nombre de pairs.
- **Optionnel :** chiffrement requis, iOS minimal (défaut : 17).

## Disponibilité
- `import MultipeerConnectivity` ; framework **iOS 7.0** (non marqué déprécié dans la page consultée) : `MCSession`, `MCPeerID`, `MCNearbyServiceAdvertiser`, `MCNearbyServiceBrowser`, `MCBrowserViewController` (confirmés).
- **Info.plist :** `NSLocalNetworkUsageDescription` et `NSBonjourServices` (valeurs `_<service>._tcp` et `_<service>._udp` : forme à vérifier) — clés confirmées, iOS 14. Apple recommande des alternatives modernes (Network framework) pour certains cas : à vérifier.

## Instructions de fonctionnement
- **Identité :** `MCPeerID(displayName:)` (nom affiché ; ne pas y mettre de donnée personnelle sensible).
- **Session :** `MCSession(peer:securityIdentity:encryptionPreference:)` avec **chiffrement requis** (`.required`, valeur à vérifier) ; délégué `MCSessionDelegate` (changement d'état, réception de `Data`, flux, ressources).
- **Annonce/découverte :** `MCNearbyServiceAdvertiser(peer:discoveryInfo:serviceType:)` + délégué d'invitation ; `MCNearbyServiceBrowser(peer:serviceType:)` ; UI prête : `MCBrowserViewController` (UIKit, à envelopper). `serviceType` : 1 à 15 caractères (minuscules, chiffres, tirets : à vérifier).
- **Échange :** `session.send(_:toPeers:with:)` (`.reliable`/`.unreliable` : à vérifier) ; ne jamais faire confiance au contenu reçu (valider le format, la taille).
- **Swift 6 :** les délégués sont appelés sur des files arbitraires : méthodes `nonisolated`, copier les valeurs (`Data`, `String`) puis `Task { @MainActor … }` ; ou encapsuler dans un acteur et exposer un `AsyncStream<PeerEvent>`. `MCSession` n'est pas confirmé `Sendable`.
- **Accessibilité :** liste des pairs en texte lisible, états de connexion annoncés, ne pas s'appuyer sur la couleur seule.
- **Confidentialité :** l'invite réseau local révèle la présence à proximité : l'activer sur action explicite ; n'accepter que des invitations confirmées par l'utilisateur ; ne pas journaliser identifiants/pairs.

## Déroulé
1. Définir `serviceType` et clés `Info.plist`.
2. Créer pair, session chiffrée, annonceur/explorateur.
3. Valider chaque invitation et chaque message.
4. Tester sur deux appareils réels (le simulateur est peu fiable pour le P2P).

## Format de sortie
Service Swift 6 (acteur + `AsyncStream`) + protocole de messages typé (`Codable`) + clés `Info.plist`.

## Règles de qualité
- Aucune règle d'autorisation métier côté pair : les droits restent décidés par le serveur (resynchroniser dès le retour du réseau) ; jamais d'autorité locale sur des données qui comptent.
- Données reçues stockées en cache local, marquées « non synchronisées ».
- **Aucun secret en dur** (pas de clé partagée codée) ; échange de secrets via un canal authentifié. Textes dans `Localizable.xcstrings`. Swift 6 strict, aucune API inventée.

## Gestion des exceptions
- **Permission réseau local refusée :** expliquer, lien Réglages.
- **Pair perdu :** `MCSession` passe en non connecté ; reconnecter ou informer.
- **Simulateur :** non fiable ; appareils réels.
- **Dépréciations :** non marqué déprécié dans la doc consultée ; vérifier les notes de version pour une éventuelle recommandation de remplacement.

## Exemples pratiques (non compilés)
```swift
import MultipeerConnectivity

final class PeerSession: NSObject, MCSessionDelegate, @unchecked Sendable {
    let peerID = MCPeerID(displayName: "Mon appareil")
    private(set) lazy var session = MCSession(peer: peerID, securityIdentity: nil,
                                              encryptionPreference: .required)
    override init() { super.init(); session.delegate = self }

    func session(_ session: MCSession, peer peerID: MCPeerID, didChange state: MCSessionState) {}
    func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {}
    func session(_ session: MCSession, didReceive stream: InputStream, withName streamName: String, fromPeer peerID: MCPeerID) {}
    func session(_ session: MCSession, didStartReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, with progress: Progress) {}
    func session(_ session: MCSession, didFinishReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, at localURL: URL?, withError error: Error?) {}
}
```
`@unchecked Sendable` doit être justifié par une synchronisation réelle : à valider à la compilation et en revue.

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/multipeerconnectivity (+ `/mcsession`, `/mcpeerid`, `/mcnearbyserviceadvertiser`, `/mcnearbyservicebrowser`, `/mcbrowserviewcontroller`)
- https://developer.apple.com/documentation/bundleresources/information-property-list/nslocalnetworkusagedescription (+ `nsbonjourservices`)
- Référence : iOS 17 cible, doc iOS 26 ; Xcode non vérifié.
