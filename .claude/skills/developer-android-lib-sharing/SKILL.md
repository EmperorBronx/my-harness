---
name: using-sharing-in-android
description: Guides sharing content from an Android app in Kotlin and Jetpack Compose—ACTION_SEND and Intent.createChooser (Sharesheet), EXTRA_STREAM with FileProvider and temporary URI permissions, ACTION_SEND_MULTIPLE, preview title and thumbnail, Android 14 custom actions. Use when a feature shares text, links, images or files to other apps or sends an email or message through the user's apps.
---

# Partager du contenu (intents, Sharesheet) en Kotlin et Compose

## Objectif principal
Envoyer du contenu vers d'autres apps via la feuille de partage système, sans permission ni SDK tiers. Équivalent Swift : MessageUI (envoi de mail/SMS) et partage via `ShareLink`/UIActivityViewController.

## Déclencheurs
- Partager un lien, un texte, une image, un PDF.
- Envoyer un e-mail/SMS pré-rempli : l'intent laisse l'utilisateur choisir et envoyer (pas de composeur intégré équivalent).
- Échange direct entre appareils proches : `developer-android-lib-nearby`.

## Données d'entrée
- **Obligatoire :** type de contenu (MIME), source (texte, fichier privé).
- **Optionnel :** aperçu (titre, miniature), actions personnalisées (Android 14+).

## Disponibilité
- Plateforme (`android.content.Intent`) ; `FileProvider` de `androidx.core` (version : voir `developer-android-lib-notifications`). `ShareCompat.IntentBuilder` : **non confirmé** par les pages consultées (à vérifier).
- Manifeste : déclaration `FileProvider` (`<provider android:authorities="…" android:exported="false" android:grantUriPermissions="true">` + `res/xml` `<cache-path>`), aucune permission de stockage. Aucune clé d'API.

## Instructions de fonctionnement
- **Texte/lien :** `Intent(Intent.ACTION_SEND)` avec `putExtra(Intent.EXTRA_TEXT, …)` et `type = "text/plain"` ; afficher via `Intent.createChooser(intent, title)` puis `startActivity`.
- **Fichiers/images :** URI `content://` fournie par `FileProvider` (souvent depuis `<cache-path>`), `EXTRA_STREAM`, type MIME correct, `FLAG_GRANT_READ_URI_PERMISSION` (permissions temporaires par URI). Plusieurs : `ACTION_SEND_MULTIPLE` avec liste d'URI (le MIME varie selon le mélange).
- **Aperçu :** `Intent.EXTRA_TITLE` avant `createChooser` ; miniature via `ClipData`.
- **Cibles/actions :** `EXTRA_INITIAL_INTENTS` (jusqu'à deux activités personnalisées listées avant les suggestions) ; **Android 14 (API 34)+** : actions personnalisées dans la Sharesheet.
- **Compose :** page officielle dédiée (https://developer.android.com/develop/ui/compose/sharing/send, non lue en détail : **à vérifier**) ; usage courant : `val context = LocalContext.current` dans un `onClick` ; l'intention est construite par le `ViewModel`/une fonction pure.
- **Sécurité :** ne partager que le nécessaire ; pas de fichier privé exposé sans `FileProvider` ; ne jamais mettre de jeton/secret dans le texte partagé ; liens partageables générés **côté serveur** (jetons à durée limitée) ; `security-mobile-audit` pour l'exposition de fichiers.
- **Accessibilité :** libellé d'action explicite (« Partager… »), icône avec `contentDescription`, résultat annoncé.

## Déroulé
1. Déterminer type MIME et source ; préparer fichier + `FileProvider`.
2. Construire l'intent ; ajouter aperçu ; lancer le chooser.
3. Gérer l'absence de cible (aucune app).
4. Tester avec plusieurs apps cibles et Android 14+.

## Format de sortie
Fonction de construction d'intent, extrait manifeste/`file_paths.xml`, composable du bouton.

## Règles de qualité
- **Cache local d'abord :** ne partager que du contenu déjà disponible localement ; sinon afficher l'état de préparation sans bloquer.
- Textes (titre du chooser, messages) dans `strings.xml` ; droits de partage et liens décidés par le serveur ; aucun secret.

## Gestion des exceptions
- **Aucune app cible :** `ActivityNotFoundException` (**à vérifier**) → message.
- **URI révoquée/expirée :** régénérer.
- **Émulateur vs appareil :** les cibles disponibles diffèrent ; valider sur appareil.
- **Dépréciations :** non relevées (à vérifier).
- **Alternatives :** Nearby, e-mail via `ACTION_SENDTO` (`mailto:`, à vérifier).

## Exemples pratiques (non compilés)
```kotlin
fun shareText(context: Context, text: String, title: String) {
    val send = Intent(Intent.ACTION_SEND).apply {
        type = "text/plain"
        putExtra(Intent.EXTRA_TEXT, text)
        putExtra(Intent.EXTRA_TITLE, title)
    }
    context.startActivity(Intent.createChooser(send, null))
}
```
Vérification (compilation, test appareil) à confier à `developer-android`.

## Sources (consultées le 2026-11-28)
- https://developer.android.com/training/sharing/send (via résultats de recherche : `ACTION_SEND`, `createChooser`, `FileProvider`, aperçu, Android 14)
- https://developer.android.com/develop/ui/compose/sharing/send (non lue en détail)
- Référence : Android 14 pour les actions personnalisées.
