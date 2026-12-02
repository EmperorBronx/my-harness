---
name: using-live-updates-in-android
description: Guides Android 16 Live Updates (promoted ongoing, progress-centric notifications) in Kotlin—eligibility criteria, POST_PROMOTED_NOTIFICATIONS, setRequestPromotedOngoing, ProgressStyle, status chip text, canPostPromotedNotifications and dismissal handling. Use when a feature tracks a user-initiated, time-sensitive activity (delivery, ride, navigation, timer) on the lock screen and status bar; classic notifications stay in developer-android-lib-notifications.
---

# Utiliser les Live Updates Android (notifications promues)

## Objectif principal
Publier des notifications « Live Update » (équivalent ActivityKit / Live Activities côté iOS) pour une activité en cours, et retomber proprement sur une notification standard quand la promotion est impossible. Choix : skill **séparée**, car critères et API propres ; `developer-android-lib-notifications` reste la base (canaux, permission `POST_NOTIFICATIONS`, `PendingIntent`) et reçoit un renvoi.

## Déclencheurs
- Suivi de livraison, course, navigation, minuteur, entraînement : activité **en cours, déclenchée par l'utilisateur, sensible au temps**.
- Puce de statut dans la barre d'état, écran verrouillé.
- À éviter : publicités, messages, alertes, événements à venir, accès rapide à une fonction (utiliser widget, tuile ou raccourci).

## Données d'entrée
- **Obligatoire :** activité suivie, début/fin, états à afficher.
- **Optionnel :** `compileSdk`/`targetSdk`, besoin Wear OS, style (progression, texte long, appel).

## Disponibilité
- Plateforme Android 16 (niveau d'API exact : **à vérifier**) ; artefacts : `androidx.core:core` (voir `developer-android-lib-notifications` pour la version). Disponibilité d'un équivalent `NotificationCompat` pour `ProgressStyle` : **à vérifier** (la doc consultée cite `Notification.ProgressStyle` de la plateforme).
- Manifeste : `<uses-permission android:name="android.permission.POST_PROMOTED_NOTIFICATIONS"/>` (non runtime) en plus de `POST_NOTIFICATIONS` (Android 13+).
- Aucune clé d'API.

## Instructions de fonctionnement
- **Critères de promotion (doc) :** style standard, `BigTextStyle`, `CallStyle`, `ProgressStyle` ou `MetricStyle` ; permission manifeste ; demande via `EXTRA_REQUEST_PROMOTED_ONGOING` ou `NotificationCompat.Builder#setRequestPromotedOngoing(true)` ; notification **ongoing** (`setOngoing(true)`) ; `contentTitle` défini ; **pas** de `RemoteViews` personnalisé ; pas un résumé de groupe ; pas `setColorized(true)` ; canal sans `IMPORTANCE_MIN`. Les OEM peuvent ajouter des critères.
- **Vérifications :** `Notification.hasPromotableCharacteristics()` (ne tient pas compte du réglage utilisateur), `NotificationManager.canPostPromotedNotifications()`, `Notification.FLAG_PROMOTED_ONGOING`, intent `Settings.ACTION_MANAGE_APP_PROMOTED_NOTIFICATIONS` pour renvoyer vers les réglages.
- **Puce de statut :** `setShortCriticalText(...)` ou `setWhen(...)` (+ `setUsesChronometer`, `setChronometerCountDown`, `setShowWhen(false)`) ; la puce a toujours une icône (`setSmallIcon`), largeur max 96 dp, le texte n'apparaît que s'il tient ; moins de 7 caractères : texte complet.
- **UX :** icône de suivi mise à jour dynamiquement ; état de calcul non vide (« Recalcul… ») plutôt qu'un vide ; action **Détacher/Arrêter** pour un suivi d'événement de fond.
- **Mises à jour :** même `id` avec `NotificationManagerCompat.notify` ; mises à jour pilotées par le **serveur** (état de vérité) ; limiter la fréquence.
- **Fermeture :** l'utilisateur peut masquer/rétrograder ; ne **pas** republier une notification écartée (`setDeleteIntent`) sous peine de révocation de la permission.
- **Wear OS :** Live Updates relayés vers certaines montres connectées ; guide Wear dédié non consulté (à vérifier).
- **Accessibilité :** titre et texte courts et autonomes, information jamais portée par la couleur seule, repère de fin de progression exposé par le système.

## Déroulé
1. Vérifier que l'activité respecte les trois critères d'usage.
2. Déclarer permissions, créer le canal (importance ≥ low), construire la notification.
3. Tester `hasPromotableCharacteristics()` / `canPostPromotedNotifications()` ; sinon publier une notification standard.
4. Mettre à jour, puis retirer (`cancel`) à la fin de l'activité.

## Format de sortie
Code Kotlin du publieur, extrait manifeste, matrice « promue / standard », points à valider sur appareil Android 16.

## Règles de qualité
- **Cache local d'abord :** l'écran ouvert au toucher affiche l'état local (Room) puis rafraîchit depuis le serveur ; pas de donnée métier dans la notification.
- Textes dans `strings.xml` ; aucune règle métier dupliquée (le serveur décide quand démarrer, avancer, terminer) ; pas de donnée sensible sur l'écran verrouillé ; aucun secret.

## Gestion des exceptions
- **Android < 16 ou permission/réglage refusé :** notification ongoing standard (`developer-android-lib-notifications`).
- **Émulateur vs appareil :** rendu de la puce et critères OEM à valider sur appareil.
- **Mises à jour en arrière-plan :** passer par un service de premier plan ou `developer-android-lib-workmanager` selon le cas (non consulté : à vérifier).

## Exemples pratiques (non compilés)
```kotlin
val notification = NotificationCompat.Builder(context, CHANNEL_TRACKING)
    .setSmallIcon(R.drawable.ic_tracking)
    .setContentTitle(context.getString(R.string.tracking_title))
    .setContentText(context.getString(R.string.tracking_eta, etaMinutes))
    .setOngoing(true)
    .setRequestPromotedOngoing(true) // Android 16 ; nom confirmé par la doc
    .setShortCriticalText("$etaMinutes min")
    .setContentIntent(pendingIntent)
    .build()
NotificationManagerCompat.from(context).notify(TRACKING_ID, notification)
```
Vérification (disponibilité de `setRequestPromotedOngoing`/`setShortCriticalText` dans la version de `core` retenue, test Android 16) à confier à `developer-android`.

## Sources (consultées le 2026-11-28)
- https://developer.android.com/develop/ui/views/notifications/live-update (critères, API de vérification, puce, UX, fermeture)
- Non consultées (à vérifier) : référence `Notification.ProgressStyle`, guide Wear OS des Live Updates, exemple `platform-samples/live-updates`.
- Référence : Android 16.
