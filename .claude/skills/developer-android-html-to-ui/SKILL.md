---
name: converting-html-design-to-jetpack-compose
description: Converts HTML/CSS screen or component designs into clean, modular, accessible Jetpack Compose composables with realistic Android Studio previews. Use when translating HTML templates, markup, or web UI layouts into Jetpack Compose UI.
---

# Converting HTML Design to Jetpack Compose

## Objectif principal
Traduire fidèlement un design HTML (et son CSS/styles associés si fournis) en un composable Jetpack Compose modulaire, idiomatique et prêt à être collé dans Android Studio, adapté aux conventions Material Design 3 et accompagné d'un `@Preview` fonctionnel.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De convertir ou porter un fichier HTML, un extrait HTML/CSS ou une maquette web en composable Jetpack Compose (`@Composable`).
- D'adapter un composant ou un écran HTML (carte, formulaire, liste, barre, modale, en-tête) vers Jetpack Compose.
- D'utiliser `/html-to-compose` ou de demander « transforme ce HTML en Jetpack Compose / convertis ce design HTML en composable... ».

## Données d'entrée
- **Obligatoire :** Le code ou fichier HTML du design à convertir (avec son CSS/styles inline ou externe s'il est disponible).
- **Optionnel (à utiliser directement si fourni) :** `minSdk` / version de Compose BOM cible, thème Material 3 et composants/tokens existants du projet, contraintes d'écran Android, comportements interactifs attendus, données réelles ou règles d'accessibilité.

## Instructions de fonctionnement
- **Traduction structurelle & layout :**
  - Mapper la hiérarchie HTML et les conteneurs flex/grid/blocs vers des conteneurs Compose natifs (`Column`, `Row`, `Box`, `LazyColumn`, `LazyRow`, `LazyVerticalGrid`, `Scaffold`, `FlowRow`) en respectant les *window insets* (`WindowInsets`, `Modifier.windowInsetsPadding`, edge-to-edge).
  - Convertir les espacements, alignements, bordures, coins arrondis et ombres via `Modifier`, `Arrangement`, `Alignment`, `RoundedCornerShape` et l'élévation Material de manière cohérente, sans reproduire aveuglément des largeurs fixes rigides qui casseraient selon la taille d'écran (préférer `fillMaxWidth`, `weight`, `WindowSizeClass`).
- **Modularité & état Compose :**
  - Découper les sections répétitives ou complexes (cartes, en-têtes, barres d'action) en composables `private` ou dédiés pour garder le composable principal lisible.
  - Appliquer le *state hoisting* : isoler l'état d'interface local (`remember`, `mutableStateOf`, `rememberSaveable`, `FocusRequester`) et exposer les actions utilisateur via des lambdas/callbacks ou paramètres propres ; passer un `Modifier` en paramètre optionnel.
  - Remplacer les icônes HTML/SVG génériques ou textes d'icônes par des `Icons` Material (`androidx.compose.material.icons`) pertinentes lorsque le contexte s'y prête, ou signaler les assets image/vector drawable à intégrer.
- **Accessibilité & qualité Android :**
  - Utiliser `MaterialTheme.typography` et des tailles en `sp` compatibles avec le *Font Scaling* du système (éviter les tailles fixes non justifiées) et ajouter des `contentDescription` / `semantics` sur les contrôles interactifs et images, avec des cibles tactiles d'au moins 48dp.
  - Ne jamais laisser de balises, classes CSS ou commentaires HTML dans le code Kotlin final.

## Déroulé
1. **Analyser le design HTML :** Repérer les zones fonctionnelles, la hiérarchie visuelle, les éléments répétitifs, les états interactifs et les ressources visuelles (images, icônes).
2. **Concevoir l'architecture Compose :** Choisir les conteneurs, sous-composables, paramètres d'entrée et états locaux appropriés.
3. **Écrire le composable et le preview :** Rédiger le code Compose complet avec un `@Preview` peuplé de données d'exemple réalistes reflétant le HTML.
4. **Vérifier les écarts et points critiques :** Contrôler le layout adaptatif (téléphone/tablette), les *insets*, l'accessibilité et les éléments web non transposables directement.
5. **Conclure brièvement :** Résumer les choix de traduction, les points d'intégration et les hypothèses retenues, sans questions superflues.

## Format de sortie
Toujours structurer la réponse en 3 sections :
1. **Composable Compose** : code Kotlin complet prêt à copier-coller avec `@Preview`.
2. **Mapping & Intégration** : correspondances clés HTML → Compose et paramètres/actions à connecter depuis le composable parent ou le `ViewModel` (3 à 5 puces maximum).
3. **Hypothèses & écarts** : uniquement si des choix par défaut ont été pris (styles CSS manquants, assets externes, `minSdk` ou adaptations ergonomiques Android).

## Règles de qualité
- Ne pas recopier en dur les textes du HTML dans les composables : les extraire dans `res/values/strings.xml` et les lire avec `stringResource`.
- Employer une terminologie Compose cohérente (`@Composable`, `Modifier`, state hoisting, `@Preview`, *window insets*, `MaterialTheme`).
- Produire un code Kotlin propre, idiomatique et sans code mort ni commentaire superflu.
- Adapter les largeurs fixes rigides au profit de layouts flexibles compatibles avec les tailles d'écran et le *Font Scaling* Android.
- Ne jamais inventer de propriétés, composants ou méthodes inexistantes dans le projet ou dans Jetpack Compose / Material 3.

## Gestion des exceptions
- **HTML partiel ou CSS externe absent :** Déduire une mise en page et un style Material 3 cohérents à partir de la structure HTML, l'indiquer dans **Hypothèses & écarts**, et livrer un composable complet plutôt que de bloquer.
- **HTML invalide ou mal structuré :** Nettoyer et interpréter la hiérarchie visuelle probable pour produire un composable fonctionnel, puis signaler les ambiguïtés dans **Hypothèses & écarts**.
- **Éléments web non natifs (SVG complexes, animations CSS avancées, styles externes) :** Fournir l'équivalent Compose le plus fidèle (`Canvas`, `animate*AsState`, `AnimatedVisibility`) ou un placeholder clair, et préciser ce qui doit être vérifié dans Android Studio / l'émulateur sans inventer de rendu.

## Exemples pratiques
- `/html-to-compose Convertis ce fichier HTML de carte produit (image, badge promo, titre, prix, bouton ajouter au panier) en composable Jetpack Compose.`
- `Transforme cet écran de connexion HTML/CSS en composable Compose avec champs email/mot de passe, état de chargement et preview.`
- `Adapte ce formulaire d'inscription HTML en composable Compose modulaire pour smartphone avec validation locale.`
