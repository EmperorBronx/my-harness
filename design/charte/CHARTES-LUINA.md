# Luina Harness — Charte Graphique & Design System (macOS 26)

Document de référence de l’identité visuelle et du système de composants de **Luina Harness**, application native **macOS 26 (SwiftUI / Liquid Glass)** conçue pour orchestrer les échanges IA, les projets locaux et les agents autonomes.

---

## 1. Identité & Territoire de marque

- **Nom** : **Luina Harness** (*Luina* évoque la lumière lunaire et le calme ; *Harness* évoque la maîtrise et l’orchestration d’intelligences multiples).
- **Symbole** : **Orbite Solaire** (`logo/luina-l-orbite-solaire.png`) — un **L** sculpté en verre ambre lumineux agissant comme un astre central, entouré d’un double anneau orbital en Liquid Glass prune et de planètes en verre figurant les modèles et agents IA.
- **Posture** : Calme, précise, tactile et locale. Aucun bruit visuel, aucun cliché « néon IA ».

---

## 2. Système chromatique — Prune & Ambre

### Règle d’or de répartition
- **Prune (`--accent`) = Identité & Action** : boutons primaires, interrupteurs actifs, anneau de focus, bulle utilisateur, surfaces neutres légèrement teintées.
- **Ambre (`--amber`) = Énergie & Présence** : **jamais** utilisé comme fond de bouton principal (contraste insuffisant avec texte blanc). Réservé au curseur de streaming (`.caret`), aux indicateurs « en cours », aux barres d’élément actif (3 px à gauche), aux badges décoratifs et aux points d’attention.
- **Fournisseurs IA** : trois teintes distinctes de la prune et de l’ambre, toujours accompagnées d’une initiale et du nom :
  - Anthropic : `#b4532f` (clair) / `#f0a37e` (sombre)
  - Google Gemini : `#3d6a96` (clair) / `#8ec0ee` (sombre)
  - OpenAI : `#3d7355` (clair) / `#86d0a4` (sombre)

### Règle d’accessibilité des statuts (PA-20)
La couleur ne porte **jamais seule** le sens. Chaque état combine couleur, forme géométrique distincte et libellé :

| Statut | SF Symbol | Conteneur | Jeton |
|---|---|---|---|
| **Réussite** | `checkmark.circle.fill` | Pastille douce | `--ok` sur `--ok-bg` |
| **Avertissement** | `exclamationmark.triangle` | Bandeau avec **barre gauche 4 px** | `--warn` sur `--warn-bg` |
| **Erreur** | `xmark.octagon` | Bandeau avec **cadre complet 1,5 px** | `--err` sur `--err-bg` |
| **Information** | `info.circle` | Bandeau discret | `--info` sur `--info-bg` |
| **En cours** | Point ambre (fixe sous Reduce Motion) | Pastille `--bg-sel` | `--amber` + `--accent-text` |
| **Arrêté / Interrompu** | `stop.fill` / `pause.circle` | Pastille neutre / avertissement | `--fg-2` / `--warn` |

---

## 3. Typographie libre de droit (SIL OFL 1.1)

Trois polices **100 % libres de droit** (licence **SIL Open Font License 1.1**, utilisables commercialement et embarquables dans un bundle `.app` macOS sans redevance) :

| Rôle | Police libre (OFL 1.1) | Équivalent système SwiftUI | Usage |
|---|---|---|---|
| **Titres & Identité** | **Plus Jakarta Sans** (600–700) | `.title`, `.title2` (SF Pro Display) | Écrans vides, titres de feuilles, en-tête de projet, wordmark |
| **Interface & Lecture** | **Inter** (400, 500, 600, `cv02 cv03 cv04 cv11`) | `.headline`, `.body`, `.callout`, `.caption` (SF Pro Text) | Chrome macOS à 13 px, prose IA à 14 px / interligne 1,62 |
| **Code & Sorties CLI** | **JetBrains Mono** (400, 500) | `.system(.callout, design: .monospaced)` | Blocs de code, sorties d’agents, branches Git, chemins |

- **Chiffres tabulaires (`font-variant-numeric: tabular-nums`)** obligatoires sur les heures, compteurs, durées d’agents et pourcentages de clonage.
- **Largeur de lecture** : prose IA bornée à `46 rem` (~600 px) pour un confort optimal sur grand écran.

---

## 4. Matière Liquid Glass (macOS 26) & Élévation

1. **Couche fonctionnelle (Liquid Glass)** : barre latérale, barre d’outils, zone de saisie flottante (`Composer`), popovers (`ModelPicker`), toasts (`CloneToast`) et alertes. Caractérisée par `backdrop-filter: blur(24px) saturate(1.6)`, reflet spéculaire supérieur `inset 0 1px 0` et ombre multi-couches.
2. **Couche de contenu (jamais de verre)** : liste des conversations, fil de messages, bulles, cartes de réglages, inspecteur, sorties d’agents, bandeaux d’état.
3. **Jamais verre sur verre** : un bouton primaire (Envoyer / Arrêter) posé dans le `Composer` en verre utilise un remplissage plein (`--accent` ou `--err`), jamais une seconde couche translucide.
4. **Accessibilité** : sous *Reduce Transparency*, le système givre automatiquement le verre ; sous *Reduce Motion*, toute transition devient instantanée ou fondu court.

---

## 5. Grille spatiale, Rayons & Mouvement

- **Grille de base** : `4 pt` (`4, 8, 12, 16, 20, 24, 32`).
- **Dimensions clés** : en-tête `52 pt`, ligne de barre latérale `≥ 34 pt`, cible cliquable mini `28×28 pt` (boutons icône `32×32 pt`).
- **Rayons concentriques** : contrôles `6 pt`, cartes/lignes `10 pt`, popovers/blocs code `14 pt`, bulles `16 pt`, fenêtre `18 pt`, saisie flottante `22 pt` (capsule).
- **Mouvement** : retour tactile immédiat au `pointerdown` (`scale(0.97)` en `110 ms`), transitions d’interface `180 ms`, panneaux/inspecteur `240 ms` en ressort amorti sans rebond (`damping: 1.0`, `response: 0.35`).
