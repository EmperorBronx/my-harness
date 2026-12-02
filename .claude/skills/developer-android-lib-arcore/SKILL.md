---
name: using-arcore-in-android
description: Guides augmented reality on Android with ARCore (com.google.ar:core) and ARCore for Jetpack XR (androidx.xr.arcore) in Kotlin—availability checks, Google Play Services for AR, camera permission, mobile runtime limitations and rendering choices. Use when a feature places virtual content in the real world, tracks planes or anchors, or needs motion tracking on phones.
---

# Utiliser ARCore (réalité augmentée) sur Android

## Objectif principal
Intégrer la RA sur téléphone avec les API officielles, en vérifiant disponibilité et compatibilité appareil. Équivalent Swift : ARKit / RealityKit.

## Déclencheurs
- Placement d'objets 3D, plans, ancres, suivi de mouvement.
- Aperçu produit en RA.
- Simple affichage 3D sans suivi : pas d'équivalent officiel dédié (voir tableau Swift → Android du rapport).

## Données d'entrée
- **Obligatoire :** scénario RA, appareils cibles (liste ARCore), moteur de rendu.
- **Optionnel :** `minSdk`, besoin de persistance d'ancres, Jetpack XR.

## Disponibilité
- **ARCore SDK :** `com.google.ar:core` (**1.51.0** cité dans le guide Jetpack XR mobile). Nécessite le service **Google Play Services for AR** et un appareil certifié ARCore.
- **ARCore for Jetpack XR :** `androidx.xr.arcore:arcore` (page de versions : « 1.0.0 stable » annoncé, extrait de dépendance 1.1.0-alpha01 ; pré-version mobile `arcore-play-services:1.0.0-alpha15`) : **versions à confirmer** avant adoption. Sur mobile, ne sont **pas** pris en charge : ancres persistantes locales, suivi du visage, suivi des yeux. `androidx.xr.arcore:arcore-guava` pour Java.
- Manifeste : `CAMERA` (runtime) ; `<uses-feature android:name="android.hardware.camera.ar" android:required="true|false"/>` et métadonnée `com.google.ar.core` (`required`/`optional`) — **usage courant, non confirmé par une page consultée : à vérifier**.
- Aucune clé d'API (sauf Cloud Anchors, hors périmètre ici).

## Instructions de fonctionnement
- **Disponibilité :** vérifier appareil et installation de Play Services for AR (`ArCoreApk`) avant d'ouvrir une session ; détails (`checkAvailability`, `requestInstall`) **à vérifier** dans la référence ; non trouvés lors de la recherche.
- **Session :** créer, configurer (plans, mode de lumière), reprendre/pause avec le cycle de vie, fermer ; mises à jour de frame sur le thread de rendu.
- **Rendu :** OpenGL/Filament ou Compose XR (non consulté) ; l'aperçu caméra est fourni par la session.
- **Permission caméra :** en contexte, avec explication ; refus : écran alternatif sans RA.
- **Performance/sécurité :** consommation élevée, chaleur ; avertir l'utilisateur (environnement, espace libre).
- **Accessibilité :** fournir une alternative non RA (visualiseur 3D simple/photos) ; descriptions textuelles du contenu placé ; ne pas imposer de gestes complexes.

## Déroulé
1. Vérifier appareils/Play Services for AR ; choisir ARCore SDK ou Jetpack XR.
2. Demander la caméra ; créer la session ; gérer le cycle de vie.
3. Placer le contenu ; gérer perte de suivi.
4. Tester sur appareils réels (l'émulateur offre une RA limitée, **à vérifier**).

## Format de sortie
Dépendances, manifeste, vérification d'appareil, boucle de session, alternative non RA.

## Règles de qualité
- **Cache local d'abord :** les modèles 3D/ressources distantes sont mis en cache disque et affichés pendant le rafraîchissement ; versionnés par le serveur.
- Textes dans `strings.xml` ; prix/disponibilité d'un objet RA décidés par le serveur ; aucun secret ; aucune API non listée.

## Gestion des exceptions
- **Appareil non supporté / Play Services for AR absent :** message + alternative.
- **Suivi perdu :** invite à bouger l'appareil.
- **Émulateur vs appareil :** valider sur appareil réel.
- **Dépréciations :** non relevées (à vérifier) ; l'API Jetpack XR est en évolution.
- **Alternatives :** visionneuse 3D dans l'app, `WebView`/Scene Viewer par intent (non consulté : à vérifier).

## Exemples pratiques
Aucun code fourni : les signatures ARCore/Jetpack XR n'ont pas pu être confirmées lors de cette rédaction. À produire par `developer-android` à partir de https://developers.google.com/ar et https://developer.android.com/develop/xr/jetpack-xr-sdk/arcore/mobile.

## Sources (consultées le 2026-11-28)
- https://developer.android.com/jetpack/androidx/releases/xr-arcore et https://developer.android.com/develop/xr/jetpack-xr-sdk/arcore/mobile (via résultats de recherche : versions, limites mobiles)
- Non consultées (à vérifier) : https://developers.google.com/ar (SDK `com.google.ar:core`), API de session, manifeste.
- Référence : ARCore 1.51.0, Jetpack XR ARCore.
