---
name: using-photo-picker-in-android
description: Guides the use of the Android Photo Picker via Jetpack Activity result contracts (PickVisualMedia, PickMultipleVisualMedia) in Kotlin and Jetpack Compose—no storage permission, single and multiple selection, media type filters, Google Play services backport, persisted URI access, HDR transcoding, loading and accessibility. Use when a feature lets the user choose photos or videos from their library on Android.
---

# Utiliser le Photo Picker Android en Kotlin et Compose

## Objectif principal
Fournir à `developer-android` les API confirmées pour laisser l'utilisateur choisir photos et vidéos **sans permission de stockage** : l'app ne reçoit que les éléments sélectionnés. Le client récupère un `Uri` ; la validation (taille, type, droits d'envoi) reste côté serveur.

## Déclencheurs
- Choix d'une photo de profil, d'images ou vidéos à joindre/envoyer.
- Remplacement de `READ_EXTERNAL_STORAGE` / `READ_MEDIA_IMAGES` pour un simple choix d'élément.

## Données d'entrée
- **Obligatoire :** type de média (image, vidéo, les deux, MIME précis) et nombre d'éléments (un ou plusieurs).
- **Optionnel :** `minSdk`, besoin de persister l'accès, upload en arrière-plan.

## Disponibilité
- **Dépendance :** `androidx.activity` **1.7.0 ou plus** (confirmé) ; dernière stable consultée **1.13.0** (2026-03-11), alpha `1.14.0-alpha03` (2026-09-23). Pour Compose : `androidx.activity:activity-compose` (mêmes numéros de version, confirmé). `activity-ktx` est vide depuis 1.9.0.
- Catalogue : `activity = "1.13.0"`, `androidx-activity-compose = { group = "androidx.activity", name = "activity-compose", version.ref = "activity" }` (coordonnées confirmées, déclaration de catalogue à valider).
- **`minSdk` :** le contrat est utilisable dès **API 19** (`PickVisualMediaRequest` aussi, depuis 1.9.0-alpha01, confirmé).
- **Permission : aucune** (confirmé : accès limité aux éléments choisis). Pas de `READ_MEDIA_*` pour ce cas.
- **Disponibilité du sélecteur système :** Android 11 (API 30)+ avec mises à jour de composants système ; sinon, **rétroportage via Google Play services** sur API 19 à 29 et appareils Android Go 11/12 (confirmé). Pour l'installation automatique du module, ajouter dans `<application>` du manifeste :
  ```xml
  <service android:name="com.google.android.gms.metadata.ModuleDependencies"
           android:enabled="false" android:exported="false" tools:ignore="MissingClass">
      <intent-filter>
          <action android:name="com.google.android.gms.metadata.MODULE_DEPENDENCIES" />
      </intent-filter>
      <meta-data android:name="photopicker_activity:0:required" android:value="" />
  </service>
  ```
  (confirmé ; nécessite l'espace de noms `tools`). Sans sélecteur disponible : repli automatique sur `ACTION_OPEN_DOCUMENT` (API 19+) ; `isPhotoPickerAvailable(context)` permet de le savoir (confirmé) ; la bibliothèque bascule automatiquement (`ACTION_SYSTEM_FALLBACK_PICK_IMAGES` puis `ACTION_OPEN_DOCUMENT`, d'après une seconde lecture de la doc).
- Aucune clé d'API.
- Alternative : `androidx.photopicker` (artefact distinct) n'existe qu'en **1.0.0-alpha03** (21 oct. 2026) : à ne pas utiliser en production ; non étudiée ici ; `minSdk` par défaut AndroidX 24 (valeur exacte des artefacts `activity` : à vérifier dans les métadonnées).

## Instructions de fonctionnement
- **Un élément (confirmé) :** `rememberLauncherForActivityResult(PickVisualMedia()) { uri: Uri? -> ... }` (Compose) ou `registerForActivityResult(PickVisualMedia())` (Views) ; lancement `launcher.launch(PickVisualMediaRequest(PickVisualMedia.ImageOnly))`. Types : `ImageOnly`, `VideoOnly`, `ImageAndVideo`, `SingleMimeType("image/gif")`. `uri == null` = annulation (état normal, pas une erreur). Avec `PickVisualMedia`, le sélecteur s'ouvre en demi-écran.
- **Plusieurs éléments :** `PickMultipleVisualMedia(maxItems)` ; callback `List<Uri>` (vide si annulation). Limite plateforme : `MediaStore.getPickImagesMaxLimit()` ; **ignorée** sur les appareils sans sélecteur (repli `ACTION_OPEN_DOCUMENT`) : revérifier le nombre côté app (confirmé).
- **Sélection ordonnée et onglet initial :** pris en charge depuis `activity` 1.10.0 (confirmé ; API exacte à vérifier).
- **Persister l'accès :** par défaut valable jusqu'au redémarrage ou à l'arrêt de l'app ; pour un envoi long, `contentResolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)` ; **5 000 autorisations maximum** (confirmé). Alternative plus robuste : copier le média choisi dans le stockage privé de l'app (cache local) puis l'envoyer.
- **Vidéo HDR :** `PickVisualMediaRequest.Builder().setMediaCapabilitiesForTranscoding(MediaCapabilities)` pour transcoder HDR → SDR ; API 33+ et `activity` 1.11.0-alpha01+ ; vidéos limitées à 1 minute ; `null` désactive (confirmé) ; fichiers transcodés mis en cache puis purgés. Forme : `PickVisualMediaRequest.Builder().setMediaType(PickVisualMedia.VideoOnly).setMediaCapabilitiesForTranscoding(mediaCapabilities).build()` (`@RequiresApi(TIRAMISU)`).
- **Coroutines / ViewModel :** le callback envoie l'`Uri` au `ViewModel` (`onMediaPicked(uri)`) qui lance le travail dans `viewModelScope` ; lecture via `contentResolver.openInputStream(uri)` sur `Dispatchers.IO` ; état en `StateFlow` (`Idle`, `Loading`, `Picked(uris)`, `Error`). Ne pas stocker un `Uri` éphémère comme source de vérité ; il doit survivre à la recréation (état du `ViewModel` ou `rememberSaveable`).
- **Chargement / affichage :** décoder avec échantillonnage (taille d'affichage) pour éviter les `OutOfMemoryError` ; **une bibliothèque de chargement d'images tierce (Coil, Glide) est hors périmètre officiel : décision de l'utilisateur**. Aperçu avec `Image(bitmap = ..., contentDescription = ...)` ; `ImageDecoder` (API 28+) / `BitmapFactory` : API plateforme non consultées, à vérifier. Pour les vidéos, voir `developer-android-lib-media3`.
- **Accessibilité (TalkBack) :** le sélecteur est une UI système accessible ; côté app, bouton d'ouverture avec libellé explicite (`stringResource`), cible ≥ 48 dp, `contentDescription` des aperçus (`strings.xml`, sinon `null` si purement décoratif), annoncer le nombre d'éléments sélectionnés, proposer la suppression/réordonnancement accessible, ne pas dépendre de la seule couleur.
- **Confidentialité :** les médias peuvent contenir des données personnelles et métadonnées (GPS EXIF) ; informer l'utilisateur de ce qui est envoyé, retirer l'EXIF si non nécessaire (à décider avec le serveur et `security-data-privacy`), ne pas journaliser les `Uri`.

## Déroulé
1. Choisir le type de média et le mode (simple/multiple) ; déclarer la dépendance `activity` ≥ 1.7.0.
2. Ajouter l'entrée de manifeste du rétroportage si `minSdk` < 30.
3. Lancer le contrat depuis une action utilisateur ; gérer `null`/liste vide.
4. Copier/traiter hors thread principal, mettre à jour l'état ; envoyer au serveur qui valide (type, taille, droits).
5. Tester : API 30+ (sélecteur système), API 29 ou moins avec/sans Play services (repli), annulation, sélection > limite.

## Format de sortie
Composable de sélection + `ViewModel` + entrée de manifeste + textes `strings.xml` + points à vérifier sur appareils (rétroportage, repli, limite de sélection).

## Règles de qualité
- **Sans permission de stockage** pour ce cas : ne pas demander `READ_MEDIA_*`/`READ_EXTERNAL_STORAGE` (voir `security-mobile-audit`, minimisation des permissions).
- **Cache local d'abord :** conserver une copie locale du média choisi/d'aperçu ; l'envoi au serveur est asynchrone et réessayable ; le serveur valide et reste source de vérité (aucune règle de taille/type métier seulement côté client).
- Textes dans `strings.xml` ; pas de secret en clair ; pas de dépendance tierce sans décision.

## Gestion des exceptions
- **Annulation :** `null` / liste vide, aucun message d'erreur.
- **Sélecteur indisponible :** repli `ACTION_OPEN_DOCUMENT` (UI différente, limite de nombre ignorée).
- **`Uri` expiré après redémarrage :** `SecurityException` ; recopier le média ou persister l'accès.
- **Grosses vidéos / HDR :** transcodage limité à 1 minute ; prévoir un état de chargement.
- **Dépréciations :** `isPhotoPickerAvailable()` sans argument déprécié → `isPhotoPickerAvailable(Context)` ; anciennes demandes `READ_EXTERNAL_STORAGE` inutiles pour ce flux.
- **Correctif signalé :** `activity` 1.12.4 / 1.13.0-rc01 : lancement correct avec les derniers correctifs de sécurité d'URI (confirmé) : rester à jour.

## Exemples pratiques (non compilés)
```kotlin
@Composable
fun PhotoPickerButton(onPicked: (List<Uri>) -> Unit) {
    val launcher = rememberLauncherForActivityResult(PickMultipleVisualMedia(5)) { uris ->
        if (uris.isNotEmpty()) onPicked(uris)       // vide = annulation
    }
    Button(onClick = {
        launcher.launch(PickVisualMediaRequest(PickVisualMedia.ImageOnly))
    }) {
        Text(stringResource(R.string.pick_photos))
    }
}

suspend fun copyToCache(context: Context, uri: Uri, target: File) = withContext(Dispatchers.IO) {
    context.contentResolver.openInputStream(uri)?.use { input ->
        target.outputStream().use { input.copyTo(it) }
    }
}
```
Imports (`ActivityResultContracts.PickMultipleVisualMedia`, `PickVisualMediaRequest`), gestion de la limite plateforme et erreurs d'E/S : à vérifier à la compilation, à faire valider par `developer-android` (non compilé).

## Sources (consultées le 2026-11-28 ; `androidx.activity` 1.13.0 stable)
- https://developer.android.com/training/data-storage/shared/photopicker
- https://developer.android.com/jetpack/androidx/versions (photopicker 1.0.0-alpha03, minSdk par défaut 24)
- https://developer.android.com/jetpack/androidx/releases/activity (lu jusqu'au caractère 100 000 sur 155 333 : fin des notes non lue)
- Non lus : référence `ActivityResultContracts.PickVisualMedia`, guide fournisseurs de médias cloud, sélection ordonnée (API précise).
