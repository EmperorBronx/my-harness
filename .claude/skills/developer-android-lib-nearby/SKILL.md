---
name: using-nearby-in-android
description: Guides Nearby Connections (play-services-nearby) on Android in Kotlin and Jetpack Compose—advertising, discovery, connection requests and payloads between nearby devices, strategies (P2P_CLUSTER, P2P_STAR, P2P_POINT_TO_POINT), and the Bluetooth, Wi-Fi and location permissions it requires. Use when a feature exchanges data directly between nearby phones without a server.
---

# Utiliser Nearby Connections (échange entre appareils proches)

## Objectif principal
Découvrir et échanger des données avec des appareils proches, hors serveur, avec consentement. Équivalent Swift : MultipeerConnectivity.

## Déclencheurs
- Partage local d'un fichier/message, mode multijoueur de proximité.
- Périphérique BLE spécifique : `developer-android-lib-bluetooth-le`.
- Partage via Sharesheet : `developer-android-lib-sharing`.

## Données d'entrée
- **Obligatoire :** type d'échange (message, fichier, flux), topologie (1-1, étoile, cluster).
- **Optionnel :** `minSdk`/`targetSdk`, taille des charges utiles.

## Disponibilité
- Gradle : `com.google.android.gms:play-services-nearby` (**18.3.0** cité par un tutoriel tiers : **à vérifier** sur la doc officielle).
- Permissions (guide officiel, via recherche) : `ACCESS_WIFI_STATE`, `CHANGE_WIFI_STATE` (`maxSdkVersion="31"`), `NEARBY_WIFI_DEVICES` (`minSdkVersion` 32 selon une copie du guide), `BLUETOOTH_ADVERTISE`, `BLUETOOTH_CONNECT`, `BLUETOOTH_SCAN`, `ACCESS_FINE_LOCATION` ; ces quatre dernières sont **dangereuses** : à demander à l'exécution. Sans toutes les permissions, l'API refuse de démarrer l'annonce/la découverte. Matrice exacte par version/stratégie : **à vérifier** sur https://developers.google.com/nearby/connections/android/get-started.
- Play Services requis. Aucune clé d'API.

## Instructions de fonctionnement
- **Client :** `Nearby.getConnectionsClient(context)` (**à vérifier**).
- **Stratégies :** `P2P_CLUSTER` (appareil qui initie et accepte, M-N), `P2P_STAR` (hôte central), `P2P_POINT_TO_POINT` (deux appareils) ; `AdvertisingOptions`/`DiscoveryOptions` avec la stratégie ; `startAdvertising(nomLocal, serviceId, callback, options)` ; la même stratégie des deux côtés (à vérifier).
- **Connexion :** demande → écran de confirmation (jeton d'authentification affiché des deux côtés) → acceptation explicite par l'utilisateur → échange de `Payload` ; arrêter annonce/découverte dès que possible (batterie).
- **Kotlin :** callbacks → `callbackFlow` ; état de connexion et charges utiles en `StateFlow` ; annuler à la sortie de l'écran.
- **Compose :** permissions en contexte (`RequestMultiplePermissions`), liste d'appareils/endpoint hissée dans le `ViewModel` ; arrêt via `DisposableEffect`.
- **Sécurité :** valider/borner toute charge utile reçue (non fiable) ; ne pas faire confiance au nom d'appareil ; chiffrement de bout en bout propre à l'app si le contenu est sensible ; `security-mobile-audit`.
- **Accessibilité :** textes de statut clairs, confirmation du jeton lisible/annoncée, alternative (partage classique).

## Déroulé
1. Définir stratégie et `serviceId` ; déclarer permissions par version.
2. Demander permissions ; annoncer/découvrir ; confirmer la connexion.
3. Échanger les charges utiles ; fermer proprement.
4. Tester sur ≥ 2 appareils réels de versions différentes.

## Format de sortie
Manifeste, couche `Flow` autour de `ConnectionsClient`, écran Compose, matrice de permissions.

## Règles de qualité
- **Cache local d'abord :** ce qui est reçu est enregistré localement (Room) et affiché ; resynchronisation avec le serveur lorsque le réseau revient (`developer-android-lib-workmanager`).
- Textes dans `strings.xml` ; droits/quotas/validation métier côté serveur à la resynchronisation (le pair n'est pas une autorité) ; aucun secret dans les charges utiles ; aucune API non listée.

## Gestion des exceptions
- **Permission refusée :** fonction désactivée avec explication.
- **Émulateur vs appareil :** Bluetooth/Wi-Fi Direct non fiables sur émulateur ; tester sur deux appareils.
- **Dépréciations :** non relevées (à vérifier).
- **Alternatives :** BLE (`developer-android-lib-bluetooth-le`), Sharesheet.

## Exemples pratiques
Aucun code : signatures non confirmées par une page consultée. À rédiger par `developer-android` d'après https://developers.google.com/nearby/connections/android/get-started.

## Sources (consultées le 2026-11-28)
- https://developers.google.com/nearby/connections/android/get-started (via résultats de recherche : permissions, refus d'API)
- Tutoriel tiers (kodeco) cité uniquement pour les stratégies et la version 18.3.0 : à recouper.
- Non consultées (à vérifier) : références `ConnectionsClient`, `Payload`, `Strategy`.
- Référence : Android 12 et 13 pour les permissions proximité.
