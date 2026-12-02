---
name: using-haptics-in-android
description: Guides haptic feedback on Android in Kotlin and Jetpack Compose—LocalHapticFeedback and HapticFeedbackType, View.performHapticFeedback with HapticFeedbackConstants, VibrationEffect (predefined, one-shot, waveform, composition, envelope), VIBRATE permission, capability checks and user touch-feedback setting. Use when a feature adds tactile feedback to taps, toggles, gestures or notifications.
---

# Utiliser le retour haptique Android (Compose, VibrationEffect)

## Objectif principal
Ajouter un retour tactile cohérent, avec repli sûr selon l'appareil et le réglage utilisateur. Équivalent Swift : CoreHaptics (et retours UIKit).

## Déclencheurs
- Confirmation, rejet, bascule, cran de sélecteur, fin de geste.
- Effets personnalisés riches (rare).
- Vibration de notification : motif de canal (`developer-android-lib-notifications`).

## Données d'entrée
- **Obligatoire :** événements concernés, intention (confirmer, rejeter, tick).
- **Optionnel :** `minSdk`, besoin d'effets riches/enveloppes.

## Disponibilité
- Plateforme (`android.os.VibrationEffect`, `Vibrator`, `View`) ; Compose : `androidx.compose.ui` (`LocalHapticFeedback`, `HapticFeedbackType`), déjà fourni par la BoM Compose du projet.
- `View.performHapticFeedback` + `HapticFeedbackConstants` : aucune permission ; respecte `hapticFeedbackEnabled` et le réglage système. **Jouer un `VibrationEffect` exige `<uses-permission android:name="android.permission.VIBRATE"/>`.**
- Disponibilité : constantes (Android 1.5+ par constante), `VibrationEffect` prédéfini (Android 10+), primitives `Composition` (Android 11+, vérification par primitive complète dès Android 12), `VibrationEffect.Builder` (Android 16, « 26Q4 » dans la doc ; préféré, repli automatique), enveloppes (`BasicEnvelopeBuilder`, `WaveformEnvelopeBuilder`).
- Aucune clé d'API.

## Instructions de fonctionnement
- **Compose (premier choix) :** `val haptic = LocalHapticFeedback.current` puis `haptic.performHapticFeedback(HapticFeedbackType.…)`. Constantes ajoutées dès Compose UI 1.8.0-alpha06 : `Confirm`, `ContextClick`, `GestureEnd`, `GestureThresholdActivate`, `Reject`, `SegmentFrequentTick`, `SegmentTick`, `ToggleOn`, `ToggleOff`, `VirtualKey` (plus les anciennes `LongPress`, `TextHandleMove`) ; la liste à jour pour votre version de Compose est **à vérifier** dans la référence. `LocalHapticFeedback` fournit une implémentation par défaut si l'appareil gère la vibration.
- **Vues :** `view.performHapticFeedback(HapticFeedbackConstants.…)`.
- **Prédéfinis :** `VibrationEffect.createPredefined(EFFECT_CLICK|TICK|DOUBLE_CLICK)` ; repli plateforme automatique ; `areEffectsSupported` seulement pour savoir si l'effet est optimisé.
- **One-shot/waveform :** `VibrationEffect.createOneShot`, `createWaveform` ; style « buzz » à éviter hors dernier recours (notifications). `hasAmplitudeControl()` avant de varier l'amplitude (sinon tout non-zéro = 100 %).
- **Composition :** `VibrationEffect.startComposition()` n'a **pas** de repli automatique : vérifier `arePrimitivesSupported`/`areAllPrimitivesSupported` sinon rien ne joue. Android 16 : `VibrationEffect.Builder` (presets `PRESET_CLICK`, `PRESET_TICK`, `PRESET_LOW_TICK` ; échelles 0–1 ; repli automatique sauf `WaveformEnvelopeBuilder`).
- **Vibrator :** `context.getSystemService(Vibrator::class.java)` ; `hasVibrator()` ; sans vibreur les appels sont sans effet.
- **Réglage utilisateur :** `Settings.System.HAPTIC_FEEDBACK_ENABLED` pour les effets personnalisés ; en arrière-plan : `AudioAttributes` d'usage (`USAGE_ALARM`, `USAGE_ASSISTANCE_SONIFICATION`).
- **Sobriété :** retours brefs, utiles et rares ; jamais seule indication d'un état (accessibilité : doublon visuel/texte) ; respecter réduction des mouvements/retour tactile désactivé.

## Déroulé
1. Cartographier événement → type haptique ; centraliser dans un `Haptics` injectable.
2. Utiliser `HapticFeedbackType` ; passer à `VibrationEffect` seulement si nécessaire.
3. Gérer repli et réglage utilisateur.
4. Tester sur plusieurs appareils (actionneurs différents).

## Format de sortie
Interface `Haptics` + implémentation Compose, extrait manifeste (si `VIBRATE`), tableau événement → effet.

## Règles de qualité
- Cache local sans objet ici ; textes éventuels dans `strings.xml` ; aucune règle métier dupliquée côté client (le retour haptique suit un résultat déjà décidé par le serveur ou l'UI) ; aucun secret.

## Gestion des exceptions
- **Pas de vibreur / émulateur :** pas d'effet ; tester sur appareil réel pour la sensation.
- **Effet non supporté :** repli plateforme (prédéfinis, Builder) ou aucun son (Composition).
- **Dépréciations :** `NotificationBuilder.setVibrate` (plateforme) déprécié ; `VibrationEffect.Composition` supplanté sur Android 16.
- **Alternatives :** motif de vibration dans le canal de notification.

## Exemples pratiques (non compilés)
```kotlin
@Composable
fun ConfirmButton(onConfirm: () -> Unit) {
    val haptic = LocalHapticFeedback.current
    Button(onClick = {
        haptic.performHapticFeedback(HapticFeedbackType.Confirm)
        onConfirm()
    }) { Text(stringResource(R.string.action_confirm)) }
}
```
Vérification (présence de `Confirm` dans la version de Compose retenue, compilation) à confier à `developer-android`.

## Sources (consultées le 2026-11-28)
- https://developer.android.com/develop/ui/views/haptics/haptics-apis (API, compatibilité, permissions, repli)
- Recherche : notes de version Compose UI (constantes `HapticFeedbackType`, 1.8.0-alpha06) et référence `androidx.compose.ui.hapticfeedback`.
- Non consultées (à vérifier) : https://developer.android.com/develop/ui/views/haptics/haptic-feedback, effets personnalisés.
- Référence : Android 16 pour `VibrationEffect.Builder`.
