---
name: using-device-providers-in-android
description: Guides the Calendar Provider and Contacts Provider on Android in Kotlin and Jetpack Compose—READ_CALENDAR/WRITE_CALENDAR, READ_CONTACTS/WRITE_CONTACTS, CalendarContract and ContactsContract tables, permission-free intents (ACTION_INSERT event, ACTION_PICK contact), coroutine-wrapped ContentResolver queries and privacy. Use when a feature reads or adds calendar events or picks or reads contacts.
---

# Utiliser les fournisseurs de données de l'appareil (calendrier, contacts)

## Objectif principal
Accéder aux événements et contacts de l'utilisateur avec le **minimum** de permissions : intents d'abord, `ContentResolver` seulement si nécessaire. Fusion de deux équivalents Swift : EventKit (calendrier) et Contacts (contacts), car mêmes mécanismes (`ContentProvider`, permissions, intents).

## Déclencheurs
- Ajouter un événement/rappel à l'agenda, afficher des événements.
- Choisir un contact (destinataire, invité), lire nom/téléphone/e-mail.
- Rappels liés à l'app : `developer-android-lib-notifications` / `developer-android-lib-workmanager` (pas besoin du calendrier).

## Données d'entrée
- **Obligatoire :** donnée visée (événement, contact), lecture ou écriture.
- **Optionnel :** `minSdk`/`targetSdk`, volume, besoin de synchronisation.

## Disponibilité
- API plateforme (`android.provider.CalendarContract`, `ContactsContract`), pas de dépendance Gradle.
- Permissions : `android.permission.READ_CALENDAR` / `WRITE_CALENDAR` ; `READ_CONTACTS` / `WRITE_CONTACTS` (runtime) ; profil utilisateur : `READ_PROFILE`/`WRITE_PROFILE` (guide consulté ; statut actuel **à vérifier**).
- **Sans permission :** calendrier — intents (`ACTION_INSERT`/`ACTION_VIEW`/édition) qui ouvrent l'app Agenda ; contacts — `Intent.ACTION_PICK` avec `ContactsContract.Contacts.CONTENT_URI` : le sélecteur système accorde un accès temporaire en lecture, `READ_CONTACTS` inutile ; insertion/édition par intent sans `WRITE_CONTACTS`.
- Visibilité des paquets (`<queries>`) pour résoudre les intents : à vérifier selon `targetSdk`.
- Aucune clé d'API.

## Instructions de fonctionnement
- **Calendrier :** tables `CalendarContract.Calendars`, `Events`, `Instances`, `Attendees`, `Reminders` ; les intents évitent permission et UI dédiée ; adaptateurs de synchronisation : règles différentes (hors périmètre).
- **Contacts :** `Contacts` (agrégés, non insérables par une app : `UnsupportedOperationException`), `RawContacts` (par compte), `Data` (lignes typées par `MIMETYPE`, colonnes `CommonDataKinds`), `LOOKUP_KEY` comme lien stable. Modifier uniquement les raw contacts que l'app possède. `applyBatch` + `ContentProviderOperation` pour les modifications en lot.
- **Requêtes :** le guide utilise `LoaderManager`/`CursorLoader` (ancien) ; en Kotlin : `withContext(Dispatchers.IO)` + `contentResolver.query(...)?.use { … }`, exposé en `Flow` ; observer avec `ContentObserver`/`callbackFlow` (usage non consulté : à vérifier).
- **Compose :** permission en contexte (`rememberLauncherForActivityResult(RequestPermission())`) ; sélecteur de contact via `ActivityResultContracts.PickContact()` (**à vérifier** dans la référence) ; état hissé dans le `ViewModel`.
- **Confidentialité :** les contacts sont sensibles ; demander seulement ce qui sert, expliquer l'usage, ne pas téléverser le carnet entier sans consentement explicite ; champs d'usage (`LAST_TIME_CONTACTED`, `TIMES_CONTACTED`) obsolètes depuis Android 10.
- **Accessibilité :** listes avec libellés complets (nom + numéro), fonctionnement TalkBack du sélecteur système.

## Déroulé
1. Choisir intent vs provider ; justifier toute permission.
2. Implémenter lecture/écriture hors thread principal.
3. Gérer refus : fonction dégradée (saisie manuelle).
4. Tester : sans compte Google, plusieurs agendas, contacts sans téléphone.

## Format de sortie
Manifeste, fonctions `suspend`/`Flow`, intents, matrice de permissions.

## Règles de qualité
- **Cache local d'abord :** si des données du fournisseur alimentent l'app, ne copier que le nécessaire dans Room (minimisation) et afficher le cache avant l'interrogation ; jamais de synchronisation du carnet complet vers le serveur par défaut.
- Textes dans `strings.xml` ; règles métier (qui peut être invité, quotas) côté serveur ; aucun secret ; `security-data-privacy` pour tout envoi de données personnelles.

## Gestion des exceptions
- **Permission refusée :** repli sur intent ou saisie manuelle.
- **Émulateur vs appareil :** émulateur sans données ; tester avec comptes réels.
- **Dépréciations :** `LoaderManager`/`CursorLoader`, champs d'usage de contacts.
- **Alternatives :** intents ; fournir un fichier `.ics`/vCard (non consulté : à vérifier).

## Exemples pratiques (non compilés)
```kotlin
fun addEventIntent(title: String, startMillis: Long, endMillis: Long) =
    Intent(Intent.ACTION_INSERT)
        .setData(CalendarContract.Events.CONTENT_URI)
        .putExtra(CalendarContract.Events.TITLE, title)
        .putExtra(CalendarContract.EXTRA_EVENT_BEGIN_TIME, startMillis)
        .putExtra(CalendarContract.EXTRA_EVENT_END_TIME, endMillis)
```
Extras confirmés par la page calendrier en général (« extra fields ») ; noms exacts à vérifier. Vérification (compilation, résolution d'intent) à confier à `developer-android`.

## Sources (consultées le 2026-11-28)
- https://developer.android.com/identity/providers/calendar-provider (tables, permissions, intents ; lecture partielle, page volumineuse)
- https://developer.android.com/identity/providers/contacts-provider (permissions, structure, sélecteur, confidentialité ; fin de page non lue)
- Référence : API plateforme, Android 10 pour l'obsolescence des champs d'usage.
