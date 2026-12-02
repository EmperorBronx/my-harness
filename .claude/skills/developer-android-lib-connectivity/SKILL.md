---
name: using-connectivity-in-android
description: Guides network state monitoring on Android with ConnectivityManager and NetworkCallback in Kotlin and Jetpack Compose—registerDefaultNetworkCallback, NetworkCapabilities (INTERNET, VALIDATED, NOT_METERED), callbackFlow exposure, offline banners and cache-first behavior. Use when a feature must react to online/offline, metered or validated networks, or adapt behavior to connectivity.
---

# Surveiller la connectivité Android (ConnectivityManager)

## Objectif principal
Exposer l'état réseau en `Flow` pour l'UI et les dépôts, sans sondage, avec les bons critères (réseau **validé**, non mesuré). Équivalent Swift : `Network` / `NWPathMonitor`.

## Déclencheurs
- Bandeau « hors ligne », bouton « réessayer », reprise automatique.
- Adapter les téléchargements aux réseaux non mesurés.
- Décider de l'envoi différé : voir `developer-android-lib-workmanager` (contraintes réseau) plutôt que d'écouter soi-même.

## Données d'entrée
- **Obligatoire :** comportement attendu hors ligne et au retour réseau.
- **Optionnel :** besoin de réseau spécifique (Wi-Fi, non mesuré), `minSdk`.

## Disponibilité
- API plateforme (`android.net`), aucune dépendance Gradle. La doc consultée indique que `NetworkCallback` ne nécessite aucune permission particulière ; déclarer `ACCESS_NETWORK_STATE` pour les lectures d'état reste usuel (**à vérifier**). `CHANGE_NETWORK_STATE` seulement pour `requestNetwork`/réseaux d'arrière-plan. `INTERNET` pour les requêtes elles-mêmes.
- Comportement : `onCapabilitiesChanged`/`onLinkPropertiesChanged` suivent immédiatement `onAvailable` sur Android 8.0+ (API 26).
- Aucune clé d'API.

## Instructions de fonctionnement
- **État instantané :** `getSystemService(ConnectivityManager::class.java)`, `activeNetwork`, `getNetworkCapabilities(network)`, `getLinkProperties(network)`. Utile ponctuellement, ne notifie pas les changements.
- **Réseau par défaut :** `registerDefaultNetworkCallback(callback)` avec `NetworkCallback` (`onAvailable`, `onLost`, `onCapabilitiesChanged`, `onLinkPropertiesChanged`). `onLost` = plus réseau par défaut, pas forcément déconnecté. Ne pas appeler les méthodes synchrones dans `onAvailable` (conditions de concurrence) : attendre `onCapabilitiesChanged`.
- **Autres réseaux :** `NetworkRequest.Builder().addCapability(...)` + `registerNetworkCallback` (cas avancé). Les défauts du builder incluent `NOT_RESTRICTED`, `TRUSTED`, `NOT_VPN`.
- **Capacités :** `NET_CAPABILITY_INTERNET` = configuré pour Internet (pas joignable) ; **`NET_CAPABILITY_VALIDATED`** = accès Internet vérifié (portail captif exclu) ; `NOT_METERED` pour la facturation ; `getLinkDownstreamBandwidthKbps()` pour le débit. Ne pas déduire « Wi-Fi = non mesuré / rapide » du transport.
- **Désinscription :** `unregisterNetworkCallback` à l'arrêt (limite du nombre de callbacks). Callbacks sur le thread de connectivité : variante avec `Handler` pour du travail long.
- **Flow :** envelopper dans `callbackFlow { … awaitClose { unregister } }`, `distinctUntilChanged()`, `stateIn(viewModelScope, WhileSubscribed(5_000), …)`.
- **Compose :** collecter avec `collectAsStateWithLifecycle()` ; afficher un bandeau non bloquant (`Snackbar`/bandeau) ; ne jamais bloquer l'écran, le contenu en cache reste lisible.
- **Pas de décision métier :** l'état réseau pilote l'UX (réessayer, différer), pas des règles métier ; l'échec réel d'une requête reste la vérité (un réseau « validé » peut échouer).
- **Accessibilité :** annoncer le changement d'état via `liveRegion` (`Modifier.semantics { liveRegion = LiveRegionMode.Polite }`) ; texte explicite, pas de couleur seule.

## Déroulé
1. Créer un `ConnectivityObserver` (interface + implémentation `callbackFlow`).
2. L'injecter dans les dépôts/`ViewModel` ; combiner avec le cache local.
3. Tester : mode avion, Wi-Fi sans Internet (portail captif), bascule Wi-Fi ↔ mobile, VPN.

## Format de sortie
Interface + implémentation Kotlin, extrait `ViewModel`/Compose, scénarios de test, décisions (critère `VALIDATED`, mesuré).

## Règles de qualité
- **Cache local d'abord :** afficher immédiatement les données locales (Room) puis rafraîchir quand le réseau est validé ; jamais d'écran vide hors ligne.
- Textes dans `strings.xml` ; aucune règle métier dupliquée côté client ; pas de secret ; ne jamais journaliser d'adresse IP/SSID.

## Gestion des exceptions
- **Callbacks trop nombreux :** limite système, toujours désinscrire.
- **Émulateur vs appareil :** l'émulateur permet de couper le réseau ; portails captifs/VPN à tester sur appareil.
- **Dépréciations :** les anciens `NetworkInfo`/`CONNECTIVITY_ACTION` ne sont pas traités ici (non consultés : à vérifier) ; utiliser `NetworkCallback`.
- **Alternatives :** `WorkManager` avec `Constraints` réseau.

## Exemples pratiques (non compilés)
```kotlin
fun ConnectivityManager.isOnline(): Flow<Boolean> = callbackFlow {
    val callback = object : ConnectivityManager.NetworkCallback() {
        override fun onCapabilitiesChanged(network: Network, caps: NetworkCapabilities) {
            trySend(caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED))
        }
        override fun onLost(network: Network) { trySend(false) }
    }
    registerDefaultNetworkCallback(callback)
    awaitClose { unregisterNetworkCallback(callback) }
}.distinctUntilChanged()
```
Vérification (état initial, compilation) à confier à `developer-android`.

## Sources (consultées le 2026-11-28)
- https://developer.android.com/develop/connectivity/network-ops/reading-network-state (callbacks, capacités, restrictions)
- Référence : API plateforme, Android 8.0+ pour l'ordre des callbacks.
