# Luina Harness v2 — Journal de refonte (3 boucles Critique → Correction)

Refonte visuelle complète de **Luina Harness** (macOS 26 / Liquid Glass) à partir du système existant (`SPEC.md`, `ADDENDUM-modeles-openai.md`, `hub.css`, `hub-modeles.css`), réalisée sans modifier les fichiers d’origine.

Fichiers produits :
- `redesign/index.html` — Prototype interactif (Fenêtre Luina Harness, Réglages Comptes IA & Modèles, états Streaming / Nouveau / Erreur, Sélecteur de modèle, Inspecteur, 1280 px / 900 px, Clair / Sombre)
- `redesign/hub-v2.css` — Nouveau design system (tokens, Liquid Glass spéculaire, typographie de lecture, identité fournisseurs, accessibilité)
- `redesign/hub-v2.js` — Interactions et cohérence d’état

---

## Parti pris de la refonte (v1)

- **Icônes SVG vectorielles** façon SF Symbols (trait 1.6 px, coins arrondis) en remplacement des glyphes Unicode (`❝`, `✉`, `◆`, `◫`).
- **Matière Liquid Glass disciplinée** : réservée à la couche fonctionnelle (barre latérale, zone de saisie flottante, popover modèle) avec reflets spéculaires (`inset 0 1px 0`) et ombres multi-couches.
- **Hiérarchie typographique dédiée à la lecture** : chrome macOS compact à 13 px, prose des réponses IA à 14 px / interligne 1.62, blocs de code dédiés avec coloration sobre.
- **Identité discrète des fournisseurs** : pastilles colorées (Anthropic terre cuite, Gemini bleu-violet, OpenAI monochrome) dans la liste, le sélecteur et les Réglages.

---

## Boucle 1 — Bugs de mise en page et contrastes critiques

| Constat (Critique 1) | Correction appliquée | Pourquoi |
|---|---|---|
| `[hidden]` écrasé par `display: flex/grid` sur `.empty-state` et `.btn-send` | Ajout de `[hidden] { display: none !important; }` | L’état vide apparaissait pendant le streaming et le bouton Envoyer s’affichait à côté d’Arrêter |
| Cartes `.provider` écrasées dans `.settings-body` (flex shrink) + 4e modèle Anthropic absent | `flex: none` sur `.provider` et `.settings-intro` + ajout de `Claude Opus` | Les cartes de Réglages défilent désormais à taille réelle et le compteur « 4 modèles » est exact |
| Débordement du style `<code>` inline dans `<pre><code>` (bandes grises par ligne) | Sélecteur `:not(pre) > code` + reset `.code-card pre code` | Bloc Swift propre, sans artefacts visuels en mode sombre |
| Inspecteur en mode compact `900 px` masquant son propre bouton de fermeture | Ajout d’un bouton `×` dans `.inspector-head` + ajustement largeurs compactes | L’utilisateur peut toujours fermer l’inspecteur en superposition |
| Contraste faible des métadonnées en mode sombre & barre de démo trop présente | `--fg-3` relevé à `#9696a4`, ambiance subtile dans la sidebar, `.showcase-bar` allégée | Meilleure lisibilité WCAG et hiérarchie claire au profit de la fenêtre macOS |

---

## Boucle 2 — Proportions, alignement et finition des Réglages

| Constat (Critique 2) | Correction appliquée | Pourquoi |
|---|---|---|
| Proportions 4 colonnes trop étroites pour le Chat à `1280 px` (484 px, code Swift coupé) | Colonnes affinées : Sidebar `200px`, Liste `264px`, Inspecteur `248px` (+84 px pour le Chat) | Le fil atteint 568 px et le bloc Swift s’affiche sans coupure horizontale |
| Bord droit du message assistant décalé de 26 px par rapport à la bulle utilisateur et au composer | `.msg-ai { width: 100%; max-width: 100%; }` | Alignement optique rigoureux entre bulle utilisateur, bloc de code et composer |
| Tiroir Inspecteur en mode `900 px` sans séparation de plan suffisante | Ajout d’un scrim flouté cliquable (`#insp-scrim`) + ombre portée renforcée | Lecture immédiate de la superposition et fermeture au clic extérieur |
| Inspecteur 70 % vide | Ajout des sections `Informations`, `Actions` (`Copier en Markdown`, `Gérer les modèles…`) et pied dédié à la suppression | Densité utile sans surcharger l’interface |
| Réglages : CTA « Ajouter un modèle… » dupliqué, triple rouge sur Gemini, bouton destructif trop proche, scrollbar claire en mode sombre | Suppression du doublon haut, sous-texte Gemini adouci, `Supprimer la clé…` séparé à droite en style fantôme, scrollbars fines adaptées au thème | Hiérarchie visuelle plus calme et réduction du risque de clic destructif accidentel |
| État « Nouveau » conservant le titre et le compteur de l’ancienne conversation | Synchronisation dynamique du titre (`Nouvelle conversation`), compteur (`0`) et chips d’amorce cliquables | Cohérence complète du prototype interactif |

---

## Boucle 3 — Micro-détails de précision et cohérence finale

| Constat (Critique 3) | Correction appliquée | Pourquoi |
|---|---|---|
| Texte d’un chip d’amorce persistant dans le composer en revenant sur `Streaming`, et actions d’inspecteur actives sur une conversation vide | Nettoyage du champ au passage en `Streaming` ; désactivation de `Copier en Markdown` / `Supprimer` et retrait de la sélection liste en état `Nouveau` | Aucune incohérence d’état lors de la navigation entre presets |
| Popover du sélecteur de modèle recouvrant le bouton Inspecteur à droite et légèrement trop transparent en mode clair | Alignement à `right: 52px` (au ras du déclencheur) + opacité verre renforcée (`0.96` clair / `0.94` sombre) | Le bouton Inspecteur reste dégagé et le texte sous-jacent ne perturbe plus le menu |
| Contenu défilé visible trop nettement sous le bord supérieur du composer en `900 px` | Dégradé de fondu agrandi (`padding-top: 42px`, 4 stops) et `padding-bottom: 10.5rem` sur `.transcript` | Dissolution douce du texte sous la capsule flottante |
| Bouton `Copier` dans l’en-tête du bloc de code ressemblant à du texte passif | Ajout d’une icône copier SVG, bordure fine et feedback tactile `:active` (`scale(0.96)`) | Affordance interactive claire et immédiate |

---

## Palette prune & ambre

Nouvelle palette `data-palette="prune-ambre"` (bouton « Prune & Ambre Luina Harness »), clair + sombre. Elle est distincte de `plum` (« Prune & Ambre », inchangée, conservée pour comparaison). Elle est définie par défaut dans `hub-v2.js` (`setPalette(... : 'prune-ambre')`) ; les autres palettes restent sélectionnables par la barre ou `?palette=…`. Rien n’est persisté (comme les autres palettes). Le rendu n’a **pas** été observé dans un navigateur : tout ce qui suit vient de la relecture du CSS/HTML et d’un calcul manuel.

### Rôles
- **Prune** = identité : `--accent` (boutons primaires, interrupteur, focus), surfaces teintées très désaturées (fenêtre, liste, sidebar, inspecteur), bulle utilisateur, mots-clés de code.
- **Ambre** = accent secondaire décoratif, jamais fond de bouton principal : curseur de streaming (`.caret`), spinner, barre d’élément actif (sidebar, conversation courante, soulignement des segments et des palettes), badge de présentation, tag « Manuel ». Nouveaux jetons propres à la palette : `--amber`, `--amber-soft`, `--amber-ink`, `--focus-ring`, `--prov-on`.
- **Statuts** : `--warn` (texte, plus sombre que `--amber` en clair) et `--err` restent doublés d’une icône ou d’un libellé (`✓ Valide`, `⚠ Invalide`, titre du bandeau). Bandeau avertissement = barre gauche de 4 px ; bandeau erreur = cadre complet de 1,5 px.

### Jetons (clair / sombre)

| Jeton | Clair | Sombre |
|---|---|---|
| `--bg-window` / `--bg-content` | `#fbf9fa` | `#19121c` |
| `--bg-list` (liste, inspecteur, bloc de code) | `#f4eff2` | `#211826` |
| `--bg-sidebar` | `rgba(240,231,237,.84)` | `rgba(46,31,50,.80)` |
| `--bg-elevated` | `#ffffff` | `#2a1f30` |
| `--bg-sel` | `rgba(125,63,105,.13)` | `rgba(158,90,135,.26)` |
| `--fg` / `--fg-2` / `--fg-3` | `#2a1c2d` / `#5a465d` / `#6b566e` | `#f6eff5` / `#cdbccd` / `#b7a3ba` |
| `--fg-on-accent` | `#ffffff` | `#ffffff` |
| `--accent` / `-hover` / `-text` | `#7d3f69` / `#6a3258` / `#6f3260` | `#9e5a87` / `#8f4e7b` / `#e8b0d2` |
| `--focus-ring` | `#7d3f69` | `#e8b0d2` |
| `--amber` / `--amber-soft` / `--amber-ink` | `#b36a00` / `rgba(217,142,31,.18)` / `#7a4a00` | `#e8a02c` / `rgba(232,160,44,.18)` / `#f4c97e` |
| `--prov-anthropic` / `gemini` / `openai` | `#b4532f` / `#3d6a96` / `#3d7355` | `#f0a37e` / `#8ec0ee` / `#86d0a4` |
| `--prov-on` (lettre des avatars) | `#ffffff` | `#1d1220` |
| `--tok-kw` / `--tok-ty` | `#6f3260` / `#8a4f00` | `#e8b0d2` / `#f4c97e` |
| `--ok` / `--warn` / `--err` | `#1f6648` / `#7a4a00` / `#a63232` | `#6fd1a0` / `#f4c97e` / `#f28a8a` |
| `--bubble-user-bg` | `#3a2440 → #2a1c2d` | `#7f4570 → #6a3560` |

### Ratios de contraste (WCAG 2.x, calcul manuel)
Méthode : luminance relative L = 0,2126 R + 0,7152 G + 0,0722 B (R, G, B linéarisés sRGB), ratio = (L1 + 0,05) / (L2 + 0,05). Les surfaces translucides sont composées sur leur pire fond plausible (sidebar claire ≈ `#eee4ea`, sombre ≈ `#2c2031`). Précision attendue : ±0,05. À re-vérifier avec un outil automatique.

| Paire | Clair | Sombre | Seuil |
|---|---|---|---|
| `--fg` sur fenêtre | 15,4 | ≈ 16 (sur `#19121c`) | 4,5 |
| `--fg-2` sur sidebar | 6,85 | 8,6 | 4,5 |
| `--fg-3` sur fenêtre | 6,30 | 7,3 (sur liste) | 4,5 |
| `--fg-3` sur liste | 5,81 | 7,3 | 4,5 |
| `--fg-3` sur sidebar | 5,32 | 6,60 | 4,5 |
| `--fg-3` sur survol / sélection active (sidebar) | ≈ 4,97 (survol) | 4,65 (actif) | 4,5 |
| `--fg-on-accent` sur `--accent` (bouton primaire, bouton Envoyer) | 7,53 | 4,92 | 4,5 |
| `--fg-on-accent` sur `--accent-hover` | 9,5 | 5,92 | 4,5 |
| `--fg-on-accent` sur bulle utilisateur (stop le plus clair) | 13,9 | 7,03 | 4,5 |
| `--accent-text` sur `--bg-sel` (sidebar) | 6,01 | 6,47 | 4,5 |
| `--accent` vs fenêtre (interrupteur, UI) | 7,19 | 3,73 (3,19 sur élevé, 3,14 sur sidebar) | 3 |
| `--focus-ring` vs fenêtre | 7,19 | 10,1 | 3 |
| `--tok-kw` sur liste | 8,03 | 9,46 | 4,5 |
| `--tok-ty` sur liste | 5,77 | 11,0 | 4,5 |
| `--amber` (curseur, spinner, barres) vs fenêtre | 4,02 (3,71 liste, 3,40 sidebar) | 8,3 | 3 |
| `--amber-ink` sur `--amber-soft` (badge, tag Manuel) | ≈ 6,0 – 6,2 | ≈ 7,1 | 4,5 |
| `--warn` sur `--warn-bg` | 6,00 | 8,9 | 4,5 |
| `--ok` sur `--ok-bg` | 5,53 | 7,2 | 4,5 |
| `--err` sur `--err-bg` | 5,48 | 6,2 | 4,5 |
| Lettre d’avatar sur Anthropic | 4,98 (blanc) | 8,8 (`#1d1220`) | 4,5 |
| Lettre d’avatar sur Gemini | 5,68 | 9,4 | 4,5 |
| Lettre d’avatar sur OpenAI | 5,55 | 9,97 | 4,5 |
| Pastille 6 px Anthropic / Gemini / OpenAI sur liste | 4,38 / 4,99 / 4,89 | > 7 | 3 |

### Choix
- Départ depuis `plum`, mais surfaces recalculées sur un violet plus désaturé et ambre rendu explicite par des jetons dédiés, appliqués uniquement par des sélecteurs `:root[data-palette="prune-ambre"] …` (aucune autre palette ni aucun fichier hors `design/redesign/` modifié).
- Ambre clair assombri (`#b36a00`) pour tenir ≥ 3:1 comme élément d’interface ; l’ambre vif décoratif de `plum` (`#d99b43`) n’aurait pas atteint 3:1 sur fond clair.
- Bouton primaire = prune, jamais ambre (texte blanc sur ambre insuffisant).
- `--accent` sombre éclairci (`#9e5a87` au lieu de `#8c4a78`) pour dépasser 3:1 comme composant d’interface tout en gardant 4,5:1 pour le texte blanc ; le survol sombre est donc plus foncé (et non plus clair) pour ne pas casser ce ratio.
- Anneau de focus rendu plein (`--focus-ring`) : l’accent à 72 % d’opacité de la règle globale donnait ≈ 2,5:1 en sombre.
- Fournisseurs : trois teintes séparées (terracotta chaud, bleu acier froid, vert sauge), distinctes de la prune et de l’ambre ; avatars unis (pas de dégradé), lettre A/G/O et noms toujours visibles, donc le sens ne repose pas sur la couleur seule.
- Valeurs codées en dur neutralisées pour cette palette seulement : fond du `.picker` clair, voile `.insp-scrim`, couleur de lettre des avatars, ombres teintées prune en clair, `--bg-field-muted` sombre neutre (plum le teintait d’ambre).

### Limites et points à valider
- Rendu visuel non vérifié dans un navigateur ; ratios calculés à la main et à confirmer avec un outil (sondes DevTools, Stark, etc.). Les surfaces en verre dépendent du fond derrière elles (`backdrop-filter`) : les ratios sont des estimations pire cas.
- `--amber` clair vs sidebar : 3,40:1, juste au-dessus du seuil de 3:1 ; rôle purement décoratif (l’état actif reste porté par la teinte, le graissage et `aria-current`/`aria-pressed`).
- `--accent` sombre vs surfaces : 3,14 à 3,73:1, marge faible pour l’interrupteur.
- `--fg-3` sombre sur sélection active : 4,65:1, marge faible (les autres palettes ont la même limite).
- Warn et ambre décoratif restent proches en teinte : ils ne sont jamais utilisés pour le même rôle (décor sans texte d’état vs statut avec libellé/icône). `.banner-warn` n’est pas encore instancié dans `index.html` ; l’intégration doit lui donner une icône différente du triangle de l’erreur et un titre explicite (par exemple « Attention »).
- Barres actives ambre à gauche : le rayon des éléments sidebar/liste peut les faire paraître courbes ; à juger à l’écran.
- Avec JavaScript désactivé, le balisage statique reste en palette pétrole (aucun `data-palette` posé) ; la bascule par défaut se fait au chargement du script.
