---
name: using-notifications-in-android
description: Guides the use of local notifications on Android with NotificationCompat and NotificationManagerCompat in Kotlin and Jetpack Compose—notification channels, the POST_NOTIFICATIONS runtime permission (Android 13+), PendingIntent with immutability flags, back stack and deep links from a notification, actions, updates and lock-screen visibility. Use when a feature posts notifications, requests notification permission or opens a screen from a notification; Firebase Cloud Messaging is only flagged as a dependency for the user to decide.
---

# Utiliser les notifications Android (NotificationCompat) en Kotlin

## Objectif principal
Fournir à `developer-android` les API confirmées par la documentation officielle pour créer des canaux, demander la permission `POST_NOTIFICATIONS`, publier des notifications locales, ouvrir un écran précis (deep link) au toucher, et gérer les refus, sans adopter silencieusement de service push tiers.

## Déclencheurs
- Notification locale (rappel, fin de tâche, état de synchronisation) ou mise à jour d'une notification existante.
- Demande de permission de notification sur Android 13+ (API 33).
- Toucher sur une notification qui ouvre un écran de l'app (deep link, pile de retour).
- Besoin de notifications push distantes : **signaler la dépendance FCM au manager** (décision de l'utilisateur).

## Données d'entrée
- **Obligatoire :** types d'événements notifiés, écran cible de chaque notification.
- **Optionnel :** `minSdk`/`targetSdk`, nombre de canaux, actions (répondre, reporter), besoin de push distant.

## Disponibilité
- Gradle : `androidx.core:core` (`NotificationCompat`, `NotificationManagerCompat`, `TaskStackBuilder`, `RemoteInput`). Version stable consultée : **1.19.1** (2026-09-23) ; `core-ktx` est un artefact vide depuis 1.19.0-alpha01 (API Kotlin fusionnées dans `core`). `minSdk` de `core` : non indiqué explicitement (23 déduit des notes de version : **à vérifier**). La doc affirme que `NotificationCompat` assure la compatibilité jusqu'à Android 9 (API 28) pour certaines fonctions ; les autres sont sans effet sur les versions antérieures.
- Manifeste : `<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>` (permission d'exécution à partir d'Android 13). Activité cible : `android:exported` explicite ; filtre d'intention de deep link (`VIEW`, `DEFAULT`, `BROWSABLE`, `<data>`) si le lien est aussi ouvrable depuis l'extérieur. Activité « spéciale » : `android:taskAffinity=""` et `android:excludeFromRecents="true"`.
- `USE_FULL_SCREEN_INTENT` n'est requise que pour les notifications plein écran (appels, alarmes) : cas rare, à justifier avec `developer-android-delivery` (politique Play : à vérifier).
- Aucune clé d'API ni secret pour les notifications locales.

## Instructions de fonctionnement
- **Canal (API 26+) :** créer un `NotificationChannel(CHANNEL_ID, name, importance)` puis `NotificationManager.createNotificationChannel(channel)` **au démarrage** (idempotent) ; le nom et la description viennent de `strings.xml`. L'importance détermine l'intrusion ; l'utilisateur peut la modifier. Un canal par catégorie réellement distincte pour laisser le contrôle à l'utilisateur ; `setPriority` n'agit que sur Android 7.1 et antérieur.
- **Construire :** `NotificationCompat.Builder(context, CHANNEL_ID).setSmallIcon(...)` (seul élément obligatoire), `setContentTitle`, `setContentText`, `setStyle(BigTextStyle())`, `setAutoCancel(true)`, `setContentIntent(pendingIntent)`.
- **Publier :** `NotificationManagerCompat.from(context).notify(id, builder.build())`. Sur API 33+, vérifier `POST_NOTIFICATIONS` (`ActivityCompat.checkSelfPermission`) avant `notify`, et/ou `areNotificationsEnabled()` ; conserver l'`id` pour mettre à jour (`notify` avec le même id) ou retirer (`cancel`, `cancelAll`). Limiter les mises à jour rapprochées (le système peut les ignorer) ; `setOnlyAlertOnce(true)` pour les mises à jour silencieuses ; `setTimeoutAfter` pour l'expiration.
- **Permission (Android 13+) :** les notifications sont **désactivées par défaut** à l'installation. Si `targetSdk ≥ 33`, l'app choisit le moment de la demande ; sinon, le système affiche la boîte au premier lancement d'activité après création d'un canal. Recommandé : cibler 33+, demander **en contexte** après une action de l'utilisateur (cloche, abonnement, commande), après un écran d'explication si `shouldShowRequestPermissionRationale()` est vrai. Un balayage de la boîte de dialogue ne change pas l'état. Refus : les canaux sont bloqués (assimilé aux notifications coupées dans les réglages) ; proposer un lien vers les réglages de l'app, sans harceler. Les mises à jour d'une app existante reçoivent la permission pré-accordée. Les services de premier plan ne nécessitent pas la permission mais doivent poster une notification.
- **Compose (permission) :** `rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted -> … }` puis `launcher.launch(Manifest.permission.POST_NOTIFICATIONS)` si `Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU` ; état « autorisé/refusé » hissé dans le ViewModel (la `Activity` s'obtient via `LocalContext`, ne pas la stocker dans le ViewModel).
- **PendingIntent :** toujours `PendingIntent.FLAG_IMMUTABLE` ; `FLAG_MUTABLE` uniquement pour la réponse directe (`RemoteInput`), avec un code de requête distinct par conversation (sinon réponse envoyée à la mauvaise conversation).
- **Activité régulière :** `TaskStackBuilder.create(context).addNextIntentWithParentStack(intent).getPendingIntent(0, FLAG_UPDATE_CURRENT or FLAG_IMMUTABLE)` avec `android:parentActivityName` dans le manifeste ; la pile de retour est reconstituée.
- **Activité spéciale** (uniquement via notification) : `Intent` avec `FLAG_ACTIVITY_NEW_TASK or FLAG_ACTIVITY_CLEAR_TASK`, `PendingIntent.getActivity(...)`.
- **Deep links :** l'`Intent` du `PendingIntent` peut porter un `Uri` (`setData`) traité par un filtre `VIEW`/`DEFAULT`/`BROWSABLE` ; lire `intent.data` dans `onCreate`/`onNewIntent` et **valider l'entrée** (considérer l'URI comme non fiable : identifiants à vérifier côté serveur, jamais d'action sensible déclenchée sans contrôle). Le lien doit conduire directement au contenu, sans interstitiel. Avec Navigation Compose, déclarer les `navDeepLink` : **à vérifier** (page non consultée). Pour les liens de votre domaine, préférer les App Links vérifiés (API 23+). Ne pas lancer d'activité depuis un service ou un récepteur « tremplin » (restriction Android 12) : démarrer l'activité directement depuis le `PendingIntent`.
- **Actions :** jusqu'à 3 boutons via `addAction(icône, libellé, pendingIntent)` ; ne pas dupliquer l'action du toucher. Réponse directe : `RemoteInput.Builder(KEY).setLabel(...)` + `addRemoteInput`, récupérée par `RemoteInput.getResultsFromIntent`, puis mettre à jour la notification pour masquer l'UI de réponse.
- **Confidentialité écran verrouillé :** `setVisibility(VISIBILITY_PRIVATE)` + `setPublicVersion(...)` pour masquer le contenu sensible ; ne jamais mettre de secret, jeton ni donnée sensible dans le texte ou les extras visibles ; `security-mobile-audit` à consulter pour les intents (extras, composants exportés).
- **Accessibilité (bonnes pratiques, non issues d'une page dédiée) :** titre et texte courts et autonomes (lus par TalkBack), libellés d'action explicites, information jamais portée par la couleur ou le son seuls, icône monochrome lisible ; voir `designer-mobile-accessibility`.
- **FCM (push distant) :** dépendance Firebase **non adoptée ici**. Points confirmés par la documentation Firebase : service héritant de `FirebaseMessagingService` déclaré avec `com.google.firebase.MESSAGING_EVENT`, canal par défaut à renseigner pour API 26+, `POST_NOTIFICATIONS` inclus dans le manifeste par FCM SDK 23.0.6+ mais à demander à l'exécution, appareils avec Google Play Services (Android 7.0+), jeton transmis au serveur. Coordonnées Gradle / BoM, plugin `google-services` et `google-services.json` : **à vérifier** et à ne pas committer sans décision (le fichier de configuration contient des identifiants de projet : à traiter avec `security-supply-chain`). **Action : signaler au manager, décision de l'utilisateur.** Alternatives sans Google (UnifiedPush, etc.) : tiers.

## Déroulé
1. Lister les notifications, leur canal, leur importance et leur écran cible.
2. Déclarer permission et filtres de deep link dans le manifeste.
3. Créer les canaux au démarrage ; implémenter la demande de permission en contexte.
4. Construire les `PendingIntent` (pile de retour correcte) et publier.
5. Tester : permission accordée/refusée, notifications désactivées dans les réglages, deep link froid/chaud, bouton retour.

## Format de sortie
Code Kotlin (créateur de canaux, notificateur, écran de permission Compose) + extraits de manifeste + commandes `adb` de test + décisions à valider (FCM).

## Règles de qualité
- **Cache local d'abord :** le contenu affiché après le toucher vient du cache local (voir `developer-android-lib-room`), rafraîchi ensuite depuis le serveur ; ne pas transporter de données métier dans la notification.
- Tous les textes (titres, corps, canaux, actions) dans `strings.xml`.
- Aucune règle métier dupliquée côté client (le serveur décide quoi notifier et quand).
- Aucun secret dans les extras ni dans le dépôt ; aucune API non listée ici sans vérification.

## Gestion des exceptions
- **Permission refusée / notifications coupées :** la fonctionnalité reste utilisable ; informer sans bloquer ; `areNotificationsEnabled()` avant d'insister.
- **API < 26 / < 33 :** garder les garde-fous `Build.VERSION.SDK_INT` (canaux ≥ 26, permission ≥ 33).
- **Émulateur vs appareil :** tester la permission avec `adb shell pm revoke PACKAGE android.permission.POST_NOTIFICATIONS` (puis `pm clear-permission-flags … user-set / user-fixed`) ; comportement des constructeurs (économie d'énergie) à valider sur appareil.
- **Rythme :** pas de son plus d'une fois par seconde (Android 8.1+).
- **Dépréciations :** `setPriority` seul ne suffit plus (canaux) ; ne pas utiliser `Notification.Builder` brut quand `NotificationCompat` existe ; autres dépréciations : non relevées dans les pages consultées (à vérifier).
- **Alternatives :** WorkManager pour déclencher des rappels différés (voir `developer-android-lib-workmanager`) ; FCM pour le push (décision utilisateur).
- **Live Updates (Android 16) :** notification ongoing promue pour une activité en cours : voir `developer-android-lib-live-updates`.

## Exemples pratiques (non compilés)
```kotlin
object Notifier {
    const val CHANNEL_REMINDERS = "reminders"

    fun createChannels(context: Context) {
        val channel = NotificationChannel(
            CHANNEL_REMINDERS,
            context.getString(R.string.channel_reminders_name),
            NotificationManager.IMPORTANCE_DEFAULT,
        ).apply { description = context.getString(R.string.channel_reminders_description) }
        context.getSystemService(NotificationManager::class.java)
            .createNotificationChannel(channel) // API 26+ : minSdk >= 26 sinon garde SDK_INT
    }

    fun notifyReminder(context: Context, id: Int, itemId: String) {
        val intent = Intent(Intent.ACTION_VIEW, "myapp://items/$itemId".toUri(), context, MainActivity::class.java)
        val pending = TaskStackBuilder.create(context).run {
            addNextIntentWithParentStack(intent)
            getPendingIntent(id, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }
        val notification = NotificationCompat.Builder(context, CHANNEL_REMINDERS)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(context.getString(R.string.reminder_title))
            .setContentText(context.getString(R.string.reminder_text))
            .setContentIntent(pending)
            .setAutoCancel(true)
            .build()
        if (ActivityCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS)
            == PackageManager.PERMISSION_GRANTED
        ) {
            NotificationManagerCompat.from(context).notify(id, notification)
        }
    }
}
```
Vérification (import `toUri`, compilation, test Android 13+) à confier à `developer-android`.

## Sources (consultées le 2026-11-28)
- https://developer.android.com/develop/ui/views/notifications/build-notification (canaux, `NotificationCompat`, `PendingIntent`, actions, réponse directe, plein écran, visibilité, mise à jour)
- https://developer.android.com/develop/ui/views/notifications/notification-permission (`POST_NOTIFICATIONS`, comportements par `targetSdk`, flux recommandé, Compose, tests `adb`)
- https://developer.android.com/develop/ui/views/notifications/navigation (activité régulière/spéciale, `TaskStackBuilder`)
- https://developer.android.com/training/app-links/deep-linking (filtres d'intention, types de liens, lecture de l'intent)
- https://developer.android.com/jetpack/androidx/releases/core (`core` 1.19.1, `core-ktx` fusionné)
- https://firebase.google.com/docs/cloud-messaging/android/client (FCM : points signalés uniquement)
- Non consultées (à vérifier) : page des canaux détaillée, groupes de notifications, Navigation Compose `navDeepLink`, restriction des tremplins Android 12, politique Play sur `USE_FULL_SCREEN_INTENT`.
- Référence : AndroidX Core 1.19.1, Android 13 (API 33) pour la permission.
