---
name: using-shortcuts-in-android
description: Guides the use of Android app shortcuts with ShortcutManagerCompat (androidx.core)—static shortcuts in shortcuts.xml, dynamic shortcuts (pushDynamicShortcut), pinned shortcuts (requestPinShortcut), the Google Shortcuts Integration Library and App Actions capabilities for Google Assistant. Use when a feature needs launcher shortcuts, pinned home-screen shortcuts, direct-share targets or voice launch of an in-app screen on Android.
---

# Utiliser les raccourcis (ShortcutManagerCompat, App Actions) sur Android

## Objectif principal
Fournir à `developer-android` les API de raccourcis confirmées par la documentation officielle : raccourcis statiques (manifeste + `shortcuts.xml`), dynamiques, épinglés, publication vers Google Assistant (Google Shortcuts Integration Library) et déclaration de capacités App Actions, en Kotlin et avec une navigation Jetpack Compose. Équivalent Android de `developer-swift-lib-appintents`.

## Déclencheurs
- Menu d'appui long sur l'icône de l'app (actions rapides), raccourci vers un contenu récent (conversation, dernier élément).
- Épingler un écran ou un contenu sur l'écran d'accueil.
- Suggestions Google Assistant, lancement vocal d'une fonction (« Hey Google, démarre une course dans X »).
- Mise à jour, désactivation ou republication des raccourcis (changement de langue, restauration sur un nouvel appareil).

## Données d'entrée
- **Obligatoire :** destination(s) à exposer (écran, lien profond) et type de raccourci (statique, dynamique, épinglé).
- **Optionnel :** `minSdk`/`compileSdk`, besoin Assistant (BII), source des données (base locale), icônes adaptatives.

## Disponibilité
- **Gradle (catalogue `libs.versions.toml`)** : `androidx.core:core` **1.19.1** (stable, publiée le 2026-09-23 ; `core-ktx` est fusionné dans `core` depuis 1.19.0-alpha01, artefact vide conservé) ; optionnel pour Google/Assistant : `androidx.core:core-google-shortcuts` **1.1.0** (stable ; 1.2.0-alpha01 existe en pré-version, ne pas l'utiliser en production). Les extraits de la doc citent encore `core:1.6.0` et `core-google-shortcuts:1.0.0` : versions obsolètes, utiliser celles de la page de versions AndroidX Core. `minSdk` de `core` 1.19.1 : **à vérifier** (non relevé).
- **Versions d'Android :** raccourcis statiques/dynamiques : `ShortcutManager` (Android 7.1, API 25) ; **raccourcis épinglés : Android 8.0 (API 26)+**, en dessous `ShortcutManagerCompat` retombe sur l'extra obsolète `EXTRA_SHORTCUT_INTENT` ; App Actions : **Android 5 (API 21)+**, téléphones uniquement, pas sur Android Go (confirmé).
- **Manifeste :** dans l'activité `MAIN`/`LAUNCHER` (ou son `activity-alias`) :
  `<meta-data android:name="android.app.shortcuts" android:resource="@xml/shortcuts" />`. Fichier `res/xml/shortcuts.xml` (racine `<shortcuts>`). Aucune permission d'exécution. Pour un écran de création de raccourci personnalisé : `ACTION_CREATE_SHORTCUT` dans l'`<intent-filter>`.
- **Aucune clé d'API ni secret.** Pour App Actions, les capacités sont enregistrées par Google au téléversement sur la Play Console.

## Instructions de fonctionnement
- **Types :** statiques = actions stables pendant toute la version de l'app ; dynamiques = actions contextuelles (dernière conversation) ; épinglés = choisis par l'utilisateur, toujours visibles.
- **Statique (`shortcuts.xml`) :** `<shortcut android:shortcutId android:enabled android:icon android:shortcutShortLabel android:shortcutLongLabel android:shortcutDisabledMessage>` + `<intent>` (obligatoire, avec `android:action`, `targetPackage`, `targetClass`) + `<categories>` + `<capability-binding android:key="actions.intent.…">`. `shortcutId` est un littéral (pas de `@string`) ; les libellés sont **obligatoirement des ressources `@string`**. Les icônes ne peuvent pas être teintées ; préférer l'icône adaptative. Le premier intent d'un raccourci statique reçoit `FLAG_ACTIVITY_NEW_TASK` et `FLAG_ACTIVITY_CLEAR_TASK` (détruit les activités ouvertes) : utiliser une activité « trampoline » (`android:taskAffinity=""`) pour l'éviter.
- **Dynamique (Kotlin) :** `ShortcutInfoCompat.Builder(context, id).setShortLabel(...).setLongLabel(...).setIcon(IconCompat.createWithResource(...)).setIntent(...).build()` puis `ShortcutManagerCompat.pushDynamicShortcut(context, shortcut)` (publie ou met à jour ; même identifiant = mise à jour des raccourcis mutables). Retrait : `removeDynamicShortcuts(context, ids)`, `removeAllDynamicShortcuts(context)`. Autres : `setDynamicShortcuts`, `addDynamicShortcuts`, `updateShortcuts`, `getDynamicShortcuts`, `getMaxShortcutCountPerActivity`.
- **Intent d'un raccourci dynamique :** privilégier `Intent.FLAG_ACTIVITY_SINGLE_TOP | FLAG_ACTIVITY_CLEAR_TOP` pour réutiliser l'activité (architecture mono-activité) et traiter l'intent dans `onNewIntent()` / le graphe de navigation (lien profond Compose).
- **Épinglé :** `ShortcutManagerCompat.isRequestPinShortcutSupported(context)`, puis `ShortcutInfoCompat` (identifiant, **intent et libellé court obligatoires**, sinon `IllegalArgumentException` au `build()`), puis `requestPinShortcut(context, info, successCallback.intentSender)`. Le lanceur demande confirmation à l'utilisateur ; **aucun rappel si refus**. Rappel de succès : `createShortcutResultIntent` + `PendingIntent.getBroadcast(... FLAG_IMMUTABLE)`. Identifiants **stables ou venant du serveur** (sauvegarde/restauration automatiques des épinglés). Mise à jour d'un épinglé : `updateShortcuts` (pas `setDynamicShortcuts`/`addDynamicShortcuts`, qui convertissent en dynamique).
- **Limites :** `getMaxShortcutCountPerActivity` raccourcis statiques + dynamiques par activité (l'API accepte jusqu'à 15 combinés selon la doc) ; la plupart des lanceurs en affichent 4 (2 statiques + 2 dynamiques) : **publier 4 raccourcis distincts**. Libellé court ≤ 10 caractères, long ≤ 25. Épinglés illimités. Avec `core-google-shortcuts`, `pushDynamicShortcut` n'est pas soumis à la limite par appareil ; utiliser `setRank()` pour ceux qui doivent apparaître dans le lanceur.
- **Mise à jour :** `updateShortcuts` seulement si le sens du raccourci est conservé ; sinon `pushDynamicShortcut` / `requestPinShortcut`. Mettre à jour dynamiques et épinglés sur `Intent.ACTION_LOCALE_CHANGED`. `disableShortcuts(context, ids, message)` pour un épinglé périmé. Limitation de débit en arrière-plan : `isRateLimitingActive` ; test : `adb shell cmd shortcut reset-throttling`.
- **Usage :** `reportShortcutUsed(context, id)` pour statiques/épinglés quand l'action est faite aussi dans l'app ; ne pas l'appeler pour un raccourci poussé par `pushDynamicShortcut` (qui rapporte déjà l'usage).
- **Sauvegarde/restauration :** statiques republiés automatiquement ; **dynamiques non sauvegardés** : à chaque lancement, si `getDynamicShortcuts(context).isEmpty()`, republier ; épinglés restaurés sans leurs icônes (conserver les images).
- **Visibilité :** les raccourcis sont dans le stockage chiffré par identifiants : inaccessibles avant le déverrouillage de l'appareil.
- **App Actions (Assistant) :** dans `shortcuts.xml`, `<capability android:name="actions.intent.START_EXERCISE">` (exemple de BII confirmé) contenant `<intent android:action android:targetPackage android:targetClass>` et `<parameter android:name="exercise.name" android:key="exerciseType"/>` (paramètre BII → extra de l'intent). Associer un raccourci à une capacité via `<capability-binding android:key="actions.intent.CREATE_MESSAGE"/>`. Cible : activité explicite ou lien profond. Après une action de l'utilisateur, pousser un raccourci dynamique (`pushDynamicShortcut` + `core-google-shortcuts`) pour des suggestions contextuelles. Test : plugin Google Assistant d'Android Studio. Catalogue des BII, intents personnalisés et SDK de promotion in-app : voir la référence App Actions (non détaillés ici, **à vérifier**).
- **Compose :** les destinations se traitent par la navigation (lien profond / extras) ; un bouton « Épingler » appelle `requestPinShortcut` depuis un événement UI (`LocalContext`), jamais pendant la composition. Les raccourcis se reconstruisent depuis un dépôt/ViewModel (effet de bord hors UI), pas depuis un composable.
- **Accessibilité :** libellés courts et explicites (lus par TalkBack et affichés dans le menu), icônes contrastées, message de désactivation (`shortcutDisabledMessage`) expliquant la raison ; l'action doit rester atteignable aussi dans l'app.
- **Confidentialité / sécurité :** un libellé de raccourci est visible dans le lanceur et sur les surfaces Google : ne jamais y mettre de donnée sensible (solde, diagnostic, message). Les intents de raccourcis ciblent des composants explicites ; valider côté app tout extra reçu (voir `security-mobile-audit`). Les données poussées vers Assistant quittent l'appareil : minimiser.

## Déroulé
1. Choisir le type (statique/dynamique/épinglé) et le nombre (4 visibles).
2. Déclarer `meta-data` + `shortcuts.xml` ; libellés dans `strings.xml`.
3. Isoler la publication dans un `ShortcutPublisher` (injectable) alimenté par la base locale ; republier au lancement et sur changement de langue.
4. Gérer la navigation entrante (lien profond / `onNewIntent`) et `reportShortcutUsed`.
5. Ajouter `core-google-shortcuts` et capacités seulement si Assistant est demandé.
6. Tester sur appareil/émulateur avec un lanceur compatible (appui long, glisser pour épingler).

## Format de sortie
Code Kotlin (publication + gestion de l'intent) + `shortcuts.xml` + extrait de manifeste + entrées `strings.xml` + points à valider sur appareil.

## Règles de qualité
- **Cache local d'abord** : contenu des raccourcis dynamiques issu de la base locale (voir `developer-front-cache`), jamais d'appel réseau bloquant pour publier.
- Tous les libellés et messages dans `strings.xml` (`@string/…` dans `shortcuts.xml`, `context.getString` en Kotlin) ; republier à chaque changement de langue.
- Aucune règle métier dupliquée côté client (droits d'accès à l'écran visé : serveur).
- Aucun secret en clair ; aucune API non listée ici sans vérification.

## Gestion des exceptions
- **`build()` lève `IllegalArgumentException` :** libellé court ou intent manquant (même pour un épinglé existant).
- **Épinglage non supporté :** `isRequestPinShortcutSupported` faux → masquer l'action ; refus utilisateur : aucun rappel.
- **Limitation de débit :** `isRateLimitingActive` ; réessayer au retour au premier plan.
- **Restauration sur nouvel appareil :** republier les dynamiques, rafraîchir les épinglés.
- **Raccourci statique supprimé :** désactivé automatiquement par le système.
- **Dépréciations :** `ChooserTargetService` déprécié (Android 11) et ses cibles n'apparaissent plus depuis Android 12 : utiliser les raccourcis de partage ; `EXTRA_SHORTCUT_INTENT` obsolète (secours sous API 26).

## Exemples pratiques (non compilés)
```kotlin
class ShortcutPublisher(private val context: Context) {
    fun publishRecent(item: RecentItem) { // RecentItem : modèle local
        val intent = Intent(context, MainActivity::class.java)
            .setAction(Intent.ACTION_VIEW)
            .setData("app://item/${item.id}".toUri())
            .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        val shortcut = ShortcutInfoCompat.Builder(context, "item-${item.id}")
            .setShortLabel(item.title)
            .setLongLabel(context.getString(R.string.shortcut_open_item, item.title))
            .setIcon(IconCompat.createWithResource(context, R.drawable.ic_shortcut_item))
            .setIntent(intent)
            .build()
        ShortcutManagerCompat.pushDynamicShortcut(context, shortcut)
    }

    fun requestPin(item: RecentItem) {
        if (!ShortcutManagerCompat.isRequestPinShortcutSupported(context)) return
        val info = ShortcutInfoCompat.Builder(context, "item-${item.id}")
            .setShortLabel(item.title)
            .setIntent(Intent(Intent.ACTION_VIEW, "app://item/${item.id}".toUri(), context, MainActivity::class.java))
            .build()
        ShortcutManagerCompat.requestPinShortcut(context, info, null)
    }
}
```
```xml
<!-- res/xml/shortcuts.xml : statique + capacité App Actions -->
<shortcuts xmlns:android="http://schemas.android.com/apk/res/android">
  <shortcut android:shortcutId="compose" android:enabled="true"
      android:icon="@drawable/ic_compose"
      android:shortcutShortLabel="@string/shortcut_compose_short"
      android:shortcutLongLabel="@string/shortcut_compose_long"
      android:shortcutDisabledMessage="@string/shortcut_compose_disabled">
    <intent android:action="android.intent.action.VIEW"
        android:targetPackage="com.example.app" android:targetClass="com.example.app.MainActivity" />
    <capability-binding android:key="actions.intent.CREATE_MESSAGE" />
  </shortcut>
</shortcuts>
```
(Le passage de `null` comme `IntentSender` à `requestPinShortcut` est valide d'après la signature de la doc : **à vérifier** à la compilation.)

## Sources (consultées le 2026-11-28)
- https://developer.android.com/develop/ui/views/launch/shortcuts/creating-shortcuts (contenu servi sous `/develop/ui/compose/system/shortcuts/…`)
- https://developer.android.com/develop/ui/views/launch/shortcuts/managing-shortcuts
- https://developer.android.com/develop/ui/compose/system/shortcuts/best-practices
- https://developer.android.com/develop/ui/compose/system/shortcuts/adding-capabilities
- https://developer.android.com/guide/app-actions/overview (redirection depuis developers.google.com/assistant/app/overview)
- https://developer.android.com/jetpack/androidx/releases/core (début de page) ; https://dl.google.com/android/maven2/androidx/core/core-google-shortcuts/maven-metadata.xml
- Non consultés : référence de classe `ShortcutManagerCompat`/`ShortcutInfoCompat` (signatures déduites des liens de la doc), catalogue des BII, `minSdk` de `core`. Référence : AndroidX Core 1.19.1, doc de novembre 2026. Aucun exemple compilé : à faire valider par `developer-android`.
