# Luina Harness : spécification d'implémentation SwiftUI de la charte (`HubDesign`)

Référence unique du développeur pour créer le package Swift local `HubDesign` (jetons et composants) puis migrer les écrans existants. Plateforme : macOS 26, SwiftUI, Swift 6.

## 0. Cadre

### 0.1 Sources et priorité

1. `design/charte/CHARTES-LUINA.md`, `tokens.css`, `styles.css`, `index.html` (priment).
2. `design/SPEC.md`, `design/ADDENDUM-*.md` (comportements, libellés).
3. Code actuel : `app/Hub/Support/Theme.swift`, `app/Hub/Views/*.swift`.

Les décisions arbitrées de la section 6 priment sur ces sources. En particulier D2 : le repli opaque sous « Réduire la transparence » s'applique malgré CHARTES §4 (« le système givre automatiquement le verre »), non modifié. Polices : `design/charte/fonts/` et `PROVENANCE.md` (D6).

Conventions de ce document :
- **(proposition)** : élément absent de la charte, ajouté par cette spécification.
- Les noms Swift, les signatures et la structure du package sont tous des propositions.
- Les valeurs en « px » de la charte sont reprises en points (pt) à l'identique. Couleurs en sRGB, notées `#RRGGBB` ou `#RRGGBB @ alpha`.
- Les numéros de ligne renvoient aux fichiers lus le 2026-12-02. `app/` n'est pas suivi par git : ils se décalent dès la première modification.

### 0.2 Hypothèses

| # | Hypothèse |
|---|---|
| H1 | Le package est créé dans `app/HubDesign`, à côté de `HubCore` et `HubShared`, et déclaré dans `app/project.yml` (le projet Xcode est à régénérer). |
| H2 | Les polices et leurs licences sont dans `design/charte/fonts/` (téléchargement autorisé par l'utilisateur, voir `PROVENANCE.md`). Elles sont embarquées ; les polices système ne servent que de repli (D6). |
| H3 | Les écrans agents (maquettes 33 à 43) sont hors périmètre ; leurs composants sont listés en priorité P3. |
| H4 | Aucun flux de données, cache local, règle métier, libellé affiché ni identifiant d'accessibilité ne change du fait de la migration, sauf mention explicite. |
| H5 | Les ratios de contraste de ce document sont calculés à la main (formule WCAG 2.x, composition alpha en sRGB, canaux arrondis à l'entier). Ils sont à recalculer par un test unitaire (section 8.3). Aucun rendu n'a été mesuré. |
| H6 | Les comportements système de macOS 26 cités (couleur d'accent, anneau de focus, matière des feuilles, taille de texte) n'ont pas été constatés sur un rendu : ils sont marqués « à vérifier ». |

### 0.3 Structure du package (proposition)

```
app/HubDesign/
  Package.swift                    platforms: [.macOS(.v26)], aucune dépendance
  Sources/HubDesign/
    Tokens/      HubPalette (internal), HubColor, HubSpace, HubRadius, HubMetrics,
                 HubFont, HubShadow, HubMotion
    Styles/      styles de boutons, focus, carte, verre
    Status/      HubStatus, HubStatusBadge, HubBanner, HubTag, HubRunningDot
    Navigation/  barre latérale, lignes, rail, en-tête
    Chat/        bulle, en-tête de réponse, curseur, bloc de code, composer
    Surfaces/    carte, état vide, confirmation, toast, informations
    Brand/       HubBrandMark, HubWordmark
    Resources/   Media.xcassets (copie du symbole retenu), Fonts/ (13 polices et 3 licences, D6)
  Tests/HubDesignTests/
```

Règles du package :
- Aucun `import HubCore` ni `HubShared`. Les vues reçoivent `Text`, `String`, `Bool`, `Int`, `AttributedString`, des énumérations propres à `HubDesign` et des fermetures.
- Aucune chaîne visible ou lue par VoiceOver n'est codée dans le package : l'app les construit (`Text` ou `LocalizedStringResource`) pour conserver `Localizable.xcstrings`. Exception : le nom de marque « Luina Harness ».
- Restent dans l'app : `ProviderID` et son association à une couleur, `CodeHighlighter`, `MessageBlock`, `SafeMarkdown`, `RelativeDay`, `ProjectText`, `ConversationBadgeText`, `ConversationRow.accessibilityLabel`, `ConversationListLayout`, tous les modèles.
- Les `accessibilityIdentifier` restent posés par les vues de l'app, ou passés au composant, avec les valeurs actuelles.

---

## 1. Table des jetons

Les 108 jetons de `tokens.css` figurent ci-dessous. `color-scheme` est une propriété CSS et non un jeton.

### 1.1 Échelles primitives (`HubPalette`, internal)

Les vues n'utilisent jamais une primitive : uniquement les jetons sémantiques.

| Jeton CSS | Nom Swift | Valeur (identique clair et sombre) |
|---|---|---|
| `--plum-50` | `HubPalette.plum50` | `#FBF9FA` |
| `--plum-100` | `HubPalette.plum100` | `#F4EFF2` |
| `--plum-150` | `HubPalette.plum150` | `#ECE3E9` |
| `--plum-200` | `HubPalette.plum200` | `#F0D8E7` |
| `--plum-300` | `HubPalette.plum300` | `#E8B0D2` |
| `--plum-400` | `HubPalette.plum400` | `#C484AD` |
| `--plum-500` | `HubPalette.plum500` | `#9E5A87` |
| `--plum-600` | `HubPalette.plum600` | `#7D3F69` |
| `--plum-700` | `HubPalette.plum700` | `#6A3258` |
| `--plum-800` | `HubPalette.plum800` | `#3A2440` |
| `--plum-900` | `HubPalette.plum900` | `#2A1C2D` |
| `--plum-925` | `HubPalette.plum925` | `#211826` |
| `--plum-950` | `HubPalette.plum950` | `#19121C` |
| `--amber-50` | `HubPalette.amber50` | `#FFF9EB` |
| `--amber-100` | `HubPalette.amber100` | `#FEF0CE` |
| `--amber-200` | `HubPalette.amber200` | `#F9DC98` |
| `--amber-300` | `HubPalette.amber300` | `#F4C97E` |
| `--amber-400` | `HubPalette.amber400` | `#E8A02C` |
| `--amber-500` | `HubPalette.amber500` | `#D98E1F` |
| `--amber-600` | `HubPalette.amber600` | `#B36A00` |
| `--amber-700` | `HubPalette.amber700` | `#8A4F00` |
| `--amber-800` | `HubPalette.amber800` | `#7A4A00` |

### 1.2 Couleurs sémantiques (`HubColor`)

| Jeton CSS | Nom Swift | Clair | Sombre | Usage ou remarque |
|---|---|---|---|---|
| `--bg-desktop` | non applicable en natif | dégradé radial | dégradé radial | Simule le fond d'écran macOS dans la maquette. L'app ne le peint pas. |
| `--bg-window` | `windowBackground` | `#FBF9FA` | `#19121C` | Fenêtre, conversation, feuilles de formulaire |
| `--bg-content` | `contentBackground` (alias de `windowBackground`) | `#FBF9FA` | `#19121C` | |
| `--bg-list` | `listBackground` | `#F4EFF2` | `#211826` | Liste, inspecteur, réglages, bloc de code, sortie d'agent |
| `--bg-sidebar` | non applicable en natif | `#F0E7ED @ 0.84` | `#2E1F32 @ 0.80` | `NavigationSplitView` fournit le verre système : ne pas le peindre. |
| `--bg-elevated` | `elevated` | `#FFFFFF` | `#2A1F30` | Cartes, pastilles de rail, raccourcis clavier |
| `--bg-field` | `fieldBackground` | `#FFFFFF @ 0.96` | `#2A1F30 @ 0.92` | Champs personnalisés (recherche) |
| `--bg-field-muted` | `fieldMuted` | `#2A1C2D @ 0.055` | `#F6EFF5 @ 0.06` | Code en ligne, valeur masquée, squelettes |
| `--bg-hover` | `hover` | `#2A1C2D @ 0.06` | `#F6EFF5 @ 0.07` | Survol, pastilles neutres |
| `--bg-active` | `active` | `#2A1C2D @ 0.11` | `#F6EFF5 @ 0.12` | Piste de progression, envoi désactivé, pressé |
| `--bg-sel` | `selection` | `#7D3F69 @ 0.13` | `#9E5A87 @ 0.26` | Élément sélectionné, pastille « En cours » |
| `--bg-sel-strong` | `selectionStrong` | `#7D3F69 @ 0.20` | `#9E5A87 @ 0.34` | Ligne de sélecteur pressée (proposition) |
| `--scrim` | non applicable en natif | `#1A0F1E @ 0.30` | `#0A060C @ 0.56` | Le système assombrit lui-même sous feuilles et alertes. |
| `--glass-bg` | `glassOpaque` (repli seulement, opaque) | `#FBF9FA` | `#251A2A` | Matière : `glassEffect(.regular)`. Valeur Swift = repli opaque de `styles.css` pour « Réduire la transparence » (composer, D2). Jeton CSS translucide : `#FBF9FA @ 0.80` / `#281B2E @ 0.78`. |
| `--glass-bg-strong` | `glassOpaqueStrong` (repli seulement, opaque) | `#FFFFFF` | `#2A1F30` | Matière système. Valeur Swift = repli opaque de `styles.css` (toast, D2). Jeton CSS translucide : `#FDFBFC @ 0.94` / `#2C1E32 @ 0.94`. |
| `--glass-border` | non applicable en natif | `#FFFFFF @ 0.86` | `#F6EFF5 @ 0.14` | Le liseré est dessiné par le verre système. |
| `--glass-stroke` | `glassStroke` | `#2A1C2D @ 0.12` | `#F6EFF5 @ 0.13` | Contour posé sur composer et toast |
| `--glass-specular` | non applicable en natif | 2 ombres internes | 2 ombres internes | Reflet spéculaire fourni par le système. |
| `--fg` | `ink` | `#2A1C2D` | `#F6EFF5` | Texte principal |
| `--fg-2` | `ink2` | `#5A465D` | `#CDBCCD` | Texte secondaire |
| `--fg-3` | `ink3` | `#6B566E` | `#B7A3BA` | Métadonnées, aides |
| `--fg-on-accent` | `onAccent` | `#FFFFFF` | `#FFFFFF` | Sur `accent` et bulle utilisateur |
| `--fg-on-err` | `onError` | `#FFFFFF` | `#1D1220` | Sur fond plein `err` |
| `--prov-on` | `onProvider` | `#FFFFFF` | `#1D1220` | Initiale sur avatar de fournisseur |
| `--sep` | `separator` | `#2A1C2D @ 0.10` | `#F6EFF5 @ 0.10` | |
| `--sep-strong` | `separatorStrong` | `#2A1C2D @ 0.18` | `#F6EFF5 @ 0.18` | |
| `--border-field` | `fieldBorder` | `#2A1C2D @ 0.55` | `#F6EFF5 @ 0.43` | Contour des champs personnalisés, au moins 3:1 (section 2.6) |
| `--accent` | `accent` | `#7D3F69` | `#9E5A87` | Jamais comme couleur de texte en sombre |
| `--accent-hover` | `accentHover` | `#6A3258` | `#8F4E7B` | |
| `--accent-text` | `accentText` | `#6F3260` | `#E8B0D2` | Liens, texte et icônes teintés |
| `--focus-ring` | `focusRing` | `#7D3F69` | `#E8B0D2` | Anneaux dessinés par l'app |
| `--amber` | `amber` | `#B36A00` | `#E8A02C` | Décor seulement, jamais du texte |
| `--amber-soft` | `amberSoft` | `#D98E1F @ 0.18` | `#E8A02C @ 0.18` | Fond de badge décoratif |
| `--amber-ink` | `amberInk` | `#7A4A00` | `#F4C97E` | Texte de badge décoratif |
| `--bubble-user-bg` | `userBubble` (dégradé vertical) | `#3A2440` vers `#2A1C2D` | `#7F4570` vers `#6A3560` | |
| `--prov-anthropic` | `providerAnthropic` | `#B4532F` | `#F0A37E` | |
| `--prov-gemini` | `providerGemini` | `#3D6A96` | `#8EC0EE` | |
| `--prov-openai` | `providerOpenAI` | `#3D7355` | `#86D0A4` | |
| `--tok-kw` | `tokenKeyword` | `#6F3260` | `#E8B0D2` | Graisse 500 |
| `--tok-ty` | `tokenType` | `#8A4F00` | `#F4C97E` | |
| `--tok-str` | `tokenString` | `#1F6648` | `#6FD1A0` | Absent de `Theme.swift` |
| `--tok-cmt` | `tokenComment` | `#6B566E` | `#B7A3BA` | Italique |
| `--ok` | `ok` | `#1F6648` | `#6FD1A0` | |
| `--ok-bg` | `okBackground` | `#1F6648 @ 0.12` | `#6FD1A0 @ 0.15` | |
| `--warn` | `warn` | `#7A4A00` | `#F4C97E` | |
| `--warn-bg` | `warnBackground` | `#D98E1F @ 0.18` | `#E8A02C @ 0.18` | |
| `--err` | `err` | `#A63232` | `#F28A8A` | |
| `--err-bg` | `errBackground` | `#A63232 @ 0.11` | `#F28A8A @ 0.15` | |
| `--info` | `info` | `#5A465D` | `#CDBCCD` | |
| `--info-bg` | `infoBackground` | `#7D3F69 @ 0.10` | `#9E5A87 @ 0.18` | |

Implémentation : conserver la technique actuelle (`Color(nsColor: NSColor(name:nil) { appearance in ... })`, `Theme.swift:129-143`). Aucun catalogue de couleurs à synchroniser. `app/Hub/Assets.xcassets/AccentColor.colorset` est déjà conforme (`#7D3F69` / `#9E5A87`) et reste dans la cible de l'app.

### 1.3 Espacements (`HubSpace`)

| Jeton CSS | Nom Swift | Valeur (pt) |
|---|---|---|
| `--s-1` | `HubSpace.s1` | 4 |
| `--s-2` | `HubSpace.s2` | 8 |
| `--s-3` | `HubSpace.s3` | 12 |
| `--s-4` | `HubSpace.s4` | 16 |
| `--s-5` | `HubSpace.s5` | 20 |
| `--s-6` | `HubSpace.s6` | 24 |
| `--s-8` | `HubSpace.s8` | 32 |
| `--s-10` | `HubSpace.s10` | 40 |

### 1.4 Rayons (`HubRadius`)

| Jeton CSS | Nom Swift | Valeur | Usage | En natif |
|---|---|---|---|---|
| `--r-sm` | `HubRadius.small` | 6 | Contrôles, champs, badges rectangulaires | Composants personnalisés |
| `--r-md` | `HubRadius.medium` | 10 | Cartes, lignes, bandeaux | Idem |
| `--r-lg` | `HubRadius.large` | 14 | Popovers, feuilles, blocs de code, cartes fournisseur, toast | Popovers et feuilles : rayon système |
| `--r-bubble` | `HubRadius.bubble` | 16 | Bulle utilisateur (coin bas droit : 5, `HubMetrics.bubbleTail`) | Personnalisé |
| `--r-window` | non applicable en natif | 18 | Fenêtre | Dessiné par le système |
| `--r-alert` | non applicable en natif | 20 | Alerte modale | La confirmation reste une feuille système |
| `--r-capsule` | `HubRadius.capsule` | 22 | Composer | Personnalisé |
| `--r-pill` | `Capsule()` (pas de constante) | 999 | Pastilles, interrupteurs | `Capsule`, interrupteur natif |

Tous les rayons utilisent `style: .continuous` (proposition).

### 1.5 Dimensions et constantes de la charte (`HubMetrics`)

| Constante | Valeur | Source |
|---|---|---|
| `paneHeaderHeight` | 52 (hauteur minimale) | CHARTES §5 |
| `sidebarRowMinHeight` | 34 | CHARTES §5 |
| `minHitTarget` | 28 x 28 | CHARTES §5 |
| `iconButtonSize` | 32 x 32 | CHARTES §5, `.btn-icon` |
| `buttonMinHeight` | 28 | `.btn` |
| `fieldMinHeight` | 32 | `.field` |
| `activeBarWidth` | 3 (retraits verticaux : 7 en barre latérale, 9 sur une ligne) | `.side-item`, `.row-item` |
| `focusRingWidth` / `focusRingOffset` | 3 / 2 (champs : décalage 1) | `:focus-visible`, `.field:focus-within` |
| `readingWidth` | 598 (46 rem à 13 pt) | CHARTES §3 |
| `bubbleMaxWidthRatio` | 0.78 | `.msg-user` |
| `composerSendSize` | 30 | `.composer-send` |
| `inspectorWidth` | 280 (min 260, max 320 : SPEC §3.1) | `.inspector-panel` |
| `railWidth` / `railPillSize` | 56 / 32 | index §07 |
| `popoverWidth` | 276 (largeur minimale, proposition ; actuel 280) | `.popover` |
| `providerAvatarSize` | 30 | `.prov-avatar` |
| `providerDotSize` / `runningDotSize` | 7 / 7 | `.prov-dot`, `.dot-amber` |
| `caretSize` | 2.5 x 15, rayon 2 | `.caret` |
| `progressHeight` | 5 | `.progress` |
| `warningBarWidth` | 4 | PA-20 |
| `errorStrokeWidth` | 1.5 | PA-20 |

### 1.6 Typographie (`HubFont`)

| Jeton CSS | Nom Swift | Pile de la charte | Rendu retenu |
|---|---|---|---|
| `--font-display` | `HubFont.Family.display` | Plus Jakarta Sans puis SF Pro Display | Embarquée : `PlusJakartaSans-Medium`, `-SemiBold`, `-Bold`. Repli : `.system(..., design: .default)` |
| `--font-ui` | `HubFont.Family.ui` | Inter (`cv02 cv03 cv04 cv11`) puis SF Pro Text | Embarquée : `Inter-Regular`, `-Medium`, `-SemiBold`, `-Bold`, `-Italic`, `-SemiBoldItalic`, avec les variantes `cv`. Repli : `.system(..., design: .default)` |
| `--font-mono` | `HubFont.Family.mono` | JetBrains Mono puis SF Mono, Menlo | Embarquée : `JetBrainsMono-Regular`, `-Medium`, `-SemiBold`, `-Italic`, ligatures désactivées. Repli : `.system(..., design: .monospaced)` |

Intégration des polices (D6 ; API et mécanismes cités : propositions) :

1. Copier sans modification les 13 `.ttf` et les 3 licences de `design/charte/fonts/` dans `Sources/HubDesign/Resources/Fonts/`, en gardant les sous-dossiers (`.copy` et non `.process` : deux licences s'appellent `OFL.txt` ; à vérifier à la compilation).
2. Enregistrer au lancement avec `CTFontManagerRegisterFontsForURL`, portée `.process`, depuis `Bundle.module`. « Déjà enregistrée » vaut succès (aperçus, tests).
3. `HubFont` est le seul point de résolution. Si l'enregistrement ou la résolution du nom PostScript échoue, toute la famille bascule sur le repli système, même taille et même graisse, chasse fixe pour le mono. Ne jamais compter sur le repli silencieux de `Font.custom`. Aucun message à l'utilisateur ; l'échec est journalisé.
4. `cv02 cv03 cv04 cv11` sur **Inter uniquement**, par le descripteur de police (`CTFontDescriptor`). Les mêmes étiquettes modifient d'autres lettres dans JetBrains Mono. `cv11` est absente des italiques, sans effet visuel (leur `a` est déjà à un étage) : ce n'est pas une erreur.
5. JetBrains Mono : **ligatures désactivées** (`calt` et `liga` à 0) partout (code, code en ligne, sorties, commandes, chemins, branches, valeurs masquées), pour un affichage caractère par caractère.
6. JetBrains Mono n'a pas U+202F (espace fine insécable) : laisser le repli système pour ce caractère, sans modifier le contenu affiché ou copié. Les nombres mis en forme en français restent en Inter.
7. Inter et Plus Jakarta Sans ont des chiffres proportionnels par défaut : activer `tnum` pour les chiffres tabulaires (effet de `.monospacedDigit()` sur ces polices à vérifier ; sinon dans le descripteur). Rien à activer pour JetBrains Mono.
8. Licences : les 3 fichiers de licence (SIL OFL 1.1, avec mention de copyright) sont distribués dans le bundle de l'app, à côté des polices.
9. Graisses : Plus Jakarta Sans 400 n'est pas fournie. « Harness » du bloc-marque utilise `PlusJakartaSans-Medium` (proposition ; `index.html` ne charge que 500 à 700 et affiche donc 500). Inter italique n'existe qu'en 400 et 600.

Les menus, alertes, titres de fenêtre et autres textes dessinés par le système restent en police système (à vérifier). Les SF Symbols sont inchangés.

Les tailles de la charte diffèrent des styles de texte macOS que la charte cite comme équivalents (d'après le HIG, à vérifier : largeTitle 26, title 22, title2 17, title3 15, headline 13 gras, body 13, callout 12, subheadline 11, caption 10). **Valeur retenue : la taille de la charte**, avec la police embarquée (`.system(size:weight:)` en repli).

| Jeton CSS | Rôle Swift | Police charte | Style système le plus proche | Taille | Graisse | Interligne charte | `lineSpacing` indicatif (proposition) | Chiffres tabulaires |
|---|---|---|---|---|---|---|---|---|
| `--t-large` | `largeTitle` (écran vide d'identité, nom de projet) | display | `.largeTitle` (26) | 28 | bold, tracking -0.84 | 1.15 à 1.18 | 0 | non |
| `--t-title1` | `title1` (titre d'un essai de clonage ; usage : proposition) | display | `.title` (22) | 22 | semibold (proposition) | non fixé | 0 | non |
| `--t-title2` | `title2` (états vides, titres de feuille) | display | `.title2` (17) | 18 | semibold, tracking -0.36 | non fixé | 0 | non |
| `--t-title3` | `title3` (titre de section secondaire ; usage : proposition) | display | `.title3` (15) | 15 | semibold | non fixé | 0 | non |
| `--t-body` | `headline` (en-tête de panneau, titre de ligne et de bandeau) | ui | `.headline` (13) | 13 | semibold | 1.48 | 0 | non |
| `--t-body` | `body` (contrôles, listes) | ui | `.body` (13) | 13 | regular (boutons : medium ; primaire : semibold) | 1.48 | 3 (texte multiligne) | non |
| `--t-prose` | `prose` (réponse IA) | ui | aucun | 14 | regular | 1.62 | 6 | non |
| `--t-callout` | `callout` (aperçus, aides, informations) | ui | `.callout` (12) | 12 | regular (libellé de champ : semibold) | 1.48 | 3 | selon contenu |
| `--t-caption` | `caption` (heures, modèles, légendes) | ui | `.subheadline` (11) | 11 | medium (pastilles et étiquettes : semibold) | non fixé | 0 | **oui** |

Rôles hors échelle, repris de `styles.css` :

| Rôle Swift | Taille / graisse | Usage |
|---|---|---|
| `bubble` | 13.5 regular, interligne 1.5 (`lineSpacing` 4) | Bulle utilisateur |
| `composerInput` | 13.5 regular | Saisie |
| `bannerBody` | 12.5 regular | Corps de bandeau, texte d'état vide |
| `help` | 11.5 regular (erreur : medium) | Aide et erreur de champ |
| `badge` | 11.5 semibold | Pastilles PA-20 |
| `miniTag` | 10.5 semibold | « Bientôt » |
| `alertTitle` | 14.5 semibold (display) | Confirmation |
| `avatarInitial` | 13 bold (display) | Avatar de fournisseur |
| `keyCap` | 11 medium | Raccourcis |
| `code` | 12 mono, interligne 1.55 (`lineSpacing` 4) | Bloc de code, sortie d'agent |
| `codeMeta` | 11 mono | En-tête de bloc de code |
| `inlineCode` | 0.92 x taille environnante, mono | Code en ligne |
| `sectionLabel` | 11 semibold, majuscules, tracking 0.66 (`.ds-nav-group`, appliqué à l'app : proposition) | « Informations », « Actions » |
| `wordmark` | 28 : « Luina » bold, « Harness » regular `accentText`, tracking -0.84 | Bloc-marque |

Chiffres tabulaires (`.monospacedDigit()`, modificateur `hubTabular()`) : obligatoires sur toute heure, date, compteur, durée et pourcentage.

Texte agrandi : le HIG indique que macOS ne prend pas en charge Dynamic Type (à vérifier). Les `@ScaledMetric` actuels (`ThreadView.swift:83`, `MessageContentView.swift:7,45`, `ComposerView.swift:10`) sont conservés, sans garantir d'effet. Dans tous les cas : hauteurs en `minHeight`, retour à la ligne, aucun texte essentiel tronqué sans infobulle (voir D8).

### 1.7 Ombres (`HubShadow`)

SwiftUI n'a pas d'extension (`spread`) : approximation `radius = (flou + spread) / 2` (proposition, à valider visuellement). L'anneau `0 0 0 1px` devient un `strokeBorder` de 1 pt.

| Jeton CSS | Nom Swift | Clair (couche : y, radius, couleur) | Sombre | Anneau | Application |
|---|---|---|---|---|---|
| `--shadow-window` | non applicable en natif | 32/34, 12/10 | 36/36, 12/10 | oui | Ombre de fenêtre système |
| `--shadow-glass` | `HubShadow.glass` | y14 r13 `#2A1C2D @ .15` ; y2 r3 `@ .06` | y18 r16 `#000 @ .52` ; y4 r6 `@ .28` | `glassStroke` | Composer, toast |
| `--shadow-popover` | `HubShadow.popover` | y22 r19 `#2A1C2D @ .22` ; y4 r6 `@ .08` | y24 r23 `#000 @ .62` ; y6 r8 `@ .32` | `ink @ .12` | Non utilisé sur popover, menu, alerte (ombre système). Inspecteur en superposition (proposition). |
| `--shadow-card` | `HubShadow.card` | y1 r1 `#2A1C2D @ .05` | y1 r1.5 `#000 @ .25` | `separator` | Cartes |

### 1.8 Matières

| Règle CSS | Équivalent natif |
|---|---|
| `backdrop-filter: blur(20 à 28px) saturate(1.6 à 1.7)` | Non applicable : `glassEffect(.regular, in:)` ou composant système. Aucun flou ni `Material` pour imiter le verre. |
| Verre flottant personnalisé | `HubGlassSurface` (modificateur) : `glassEffect(.regular, in: shape)` + `glassStroke` + `HubShadow.glass`. Deux usages : composer, toast. |
| `prefers-reduced-transparency` | Dans `HubGlassSurface` seulement, si `accessibilityReduceTransparency` : sans `glassEffect`, fond opaque `glassOpaque` (composer) ou `glassOpaqueStrong` (toast), contour `fieldBorder` (comme le code actuel), `HubShadow.glass` conservée (D2). |
| Reflet spéculaire, liseré clair | Fournis par le système. |

### 1.9 Durées et courbes (`HubMotion`)

| Jeton CSS | Nom Swift | Valeur SwiftUI | Usage |
|---|---|---|---|
| `--ease-out` | `HubMotion.easeOut` | `.timingCurve(0.23, 1, 0.32, 1, duration:)` | Appui, transitions d'interface |
| `--ease-in-out` | `HubMotion.easeInOut` | `.timingCurve(0.77, 0, 0.175, 1, duration:)` | Non utilisé par la charte aujourd'hui |
| `--dur-press` | `HubMotion.press` | 0.11 s | Appui, survol |
| `--dur-ui` | `HubMotion.ui` | 0.18 s | Transitions d'interface, fondus |
| `--dur-panel` | `HubMotion.panel` | 0.24 s | Panneaux, inspecteur |
| (CHARTES §5) | `HubMotion.panelSpring` | `.spring(response: 0.35, dampingFraction: 1.0)` | Panneaux, inspecteur, réduction de liste (voir D9) |

Toute animation passe par `HubMotion.animation(_:reduceMotion:)` (proposition), qui renvoie `nil` ou un fondu court.

---

## 2. Écarts entre la charte et le code actuel

Règle : la charte est retenue, sauf mention.

### 2.1 Jetons de `Theme.swift` qui changent

| `Theme` | Actuel (clair / sombre) | Charte, retenu | Effet |
|---|---|---|---|
| `hover` (l. 21) | `#2A1C2D @ .065` / `#F6EFF5 @ .075` | `@ .06` / `@ .07` | Imperceptible |
| `fieldBorder` (l. 41) | `@ .22` / `@ .24` | `@ .55` / `@ .43` | Contour nettement plus marqué : 1.57 vers 3.69 à 3.72:1 (clair), 2.08 vers 3.72 à 3.75:1 (sombre), contre le champ. Le jeton actuel sert aussi au bandeau d'information (`ProjectDetailView.swift:152`, à passer sur `separator`, C23), au composer et au toast |
| `glassStroke` (l. 43) | `@ .11` / `@ .12` | `@ .12` / `@ .13` | Imperceptible |
| `okBackground` (l. 88) | `#267054 @ .12` / `#6FD1A0 @ .16` | `#1F6648 @ .12` / `#6FD1A0 @ .15` | Section 2.3 |
| `warnBackground` (l. 90) | `#D98E1F @ .20` / `#E8A02C @ .16` | `#D98E1F @ .18` / `#E8A02C @ .18` | Section 2.3 |
| `errBackground` (l. 92) | `#D15656 @ .13` / `#D65A5A @ .18` | `#A63232 @ .11` / `#F28A8A @ .15` | Section 2.3 |
| `glassFallback` (l. 27) | `#FDFBFC` / `#2E2034` | Remplacé par `glassOpaque` (composer) et `glassOpaqueStrong` (toast) ; le repli opaque est conservé | Teinte légèrement différente, toujours opaque (D2) |
| `shadowColor` (l. 95) | `#2A1C2D @ .20` / `#000 @ .55` | Remplacé par `HubShadow` à plusieurs couches | Ombres plus fidèles |
| `Radius.small` | 6 | 6 | Inchangé |
| `Radius.medium` | 9 | **10** | |
| `Radius.large` | 13 | **14** | |
| `Radius.bubble` | 18 | **16** | |
| `Radius.capsule` | 24 | **22** | |
| (absent) | | `window` 18, `alert` 20 : non applicables ; `pill` : `Capsule()` | |
| `Space` | s1 à s8 | Ajout de `s10` = 40 | |
| `tokenComment` (l. 84) | `ink3` | Même valeur, jeton propre | |
| (absents) | | `fieldBackground`, `active`, `onError`, `info`, `infoBackground`, `tokenString`, `glassOpaque`, `glassOpaqueStrong` | Ajouts |

Valeurs identiques à la charte (à reprendre telles quelles) : `contentBackground`, `listBackground`, `elevated`, `fieldMuted`, `selection`, `selectionStrong`, `ink`, `ink2`, `ink3`, `onAccent`, `separator`, `separatorStrong`, `accent`, `accentHover`, `accentText`, `focusRing`, `bubbleTop`, `bubbleBottom`, `amber`, `amberSoft`, `amberInk`, les trois couleurs de fournisseur, `providerOn`, `tokenKeyword`, `tokenType`, `ok`, `warn`, `err`, `proseSize` 14, `readingLineSpacing` 6, `codeSize` 12, `codeLineSpacing` 4, `readingWidth` 598, `Space.s1` à `s8`.

### 2.2 Écarts de composants

| # | Actuel | Charte, retenu | Gravité |
|---|---|---|---|
| E1 | Bandeau : avertissement `exclamationmark.circle.fill`, erreur `exclamationmark.triangle.fill` (`StatusBannerView.swift:60`) | `exclamationmark.triangle` / `xmark.octagon` (PA-20) | Majeure |
| E2 | Erreurs au triangle (`AccountsView.swift:290, 359-361, 374, 376` ; `ModelFormSheet.swift:69`) | `xmark.octagon` | Majeure |
| E3 | Lignes de résultat sans barre ni cadre (`AccountsView.swift:328-345`) ; bandeau « Base temporaire » sans barre (`RootView.swift:84-96`) | Barre gauche 4 pt (avertissement), cadre 1,5 pt (erreur) | Majeure |
| E4 | Arrêter la génération : fond `ink` (`ComposerView.swift:58-60`) | Fond `err`, glyphe `onError`, `stop.fill` | Majeure |
| E5 | Boutons icône 28 x 28 | 32 x 32 | Moyenne |
| E6 | Fermer du toast 24 x 24 (`ProjectSheets.swift:324`) ; menu de ligne de modèle 28 x 22 (`ModelsSectionView.swift:211`) | Cible minimale 28 x 28 | Majeure |
| E7 | En-têtes de liste 44 (`ConversationListView.swift:54`, `ProjectsSectionView.swift:78`) | 52 | Moyenne |
| E8 | Recherche : hauteur 28, anneau 2 pt | Hauteur 32, anneau 3 pt | Moyenne |
| E9 | « En cours » : spinner ambre (`Theme.swift:186-204`) | Point ambre, fixe sous Reduce Motion | Moyenne (D12) |
| E10 | Curseur de streaming fixe, glyphe (`ThreadView.swift:173-177`) | Barre 2.5 x 15 clignotante, fixe sous Reduce Motion | Mineure (D11) |
| E11 | Légendes en `.caption` (10 pt sur macOS, à vérifier) | 11 pt | Moyenne |
| E12 | Liens teintés par `hubTint()` (`ProjectSheets.swift:161`, `ProjectDetailView.swift:63`, `AccountsView.swift:172`, `GitHubSettingsView.swift:255`) | `accentText` | Majeure en sombre (à vérifier au rendu) |
| E13 | Toast : rayon 24 | Rayon 14 | Mineure |
| E14 | Contour `accent @ .22` sur la sélection (`SidebarView.swift:53`, `ConversationListView.swift:186`) | Supprimé (absent de la charte) | Mineure |
| E15 | Pastille de rail : fond `fieldMuted`, sélection `selectionStrong` + 2 pt | Fond `elevated` + `separator` ; sélection `selection` + 1,5 pt `accent`, initiale `accentText` bold | Moyenne |
| E16 | Pastilles d'arrêt avec `stop.circle` (`ThreadView.swift:47, 159`) | `stop.fill`, fond `hover` | Moyenne |
| E17 | Confirmation : triangle rouge (`ConfirmSheet.swift:17-22`) | Symbole de l'app 48 pt | Moyenne (D14) |
| E18 | Avatar : rayon `size x 0.3`, 28 à 32 pt ; point 6 pt | 30 pt, rayon 8 ; point 7 pt | Mineure |
| E19 | Réduction de liste : 200 ms `easeInOut` (`ChatSectionView.swift:21`, `ProjectsSectionView.swift:20`) | `panelSpring` | Mineure |
| E20 | Texte secondaire à 90 ou 92 % de blanc sur sélection système (`ConversationListView.swift:215, 221, 228` ; `ProjectsSectionView.swift:283, 337, 362, 363`) | `onAccent` plein (proposition) : en sombre 90 % donne environ 4.3:1 | Moyenne |

### 2.3 Contrastes des paires modifiées ou ajoutées

Seuils : texte 4.5:1 ; texte d'au moins 18 pt, ou 14 pt gras, 3:1 ; éléments non textuels porteurs de sens 3:1. « F », « L », « E » : sur fond fenêtre, liste, élevé.

| Paire | Statut | Clair (F / L / E) | Sombre (F / L / E) | Verdict |
|---|---|---|---|---|
| `ok` sur `okBackground` | modifiée (avant F : 5.57 / 7.20) | 5.49 / 5.11 / 5.76 | 7.38 / 6.81 / 6.19 | AA |
| `warn` sur `warnBackground` | modifiée (avant : 6.00 / 8.90) | 6.11 / 5.70 / 6.36 | 8.52 / 7.92 / 7.20 | AA |
| `err` sur `errBackground` | modifiée (avant : 5.49 / 6.22) | 5.40 / 5.00 / 5.63 | 5.97 / 5.53 / 5.01 | AA |
| `ink` sur `errBackground` | ajoutée (titre de bandeau) | 12.96 (F) | 12.64 (F) | AA |
| `ink` sur `warnBackground` | ajoutée | 13.16 (F) | 11.73 (F) | AA |
| `ink2` sur `errBackground` | ajoutée (corps de bandeau) | 6.84 / 6.32 / 7.12 | 7.94 / 7.36 / 6.66 | AA |
| `ink2` sur `warnBackground` | ajoutée | 6.94 / 6.48 / 7.23 | 7.36 / 6.84 / 6.22 | AA |
| `info` sur `infoBackground` | ajoutée | 6.95 / 6.44 / 7.30 | 8.53 / 7.91 / 7.22 | AA |
| `ink` sur `hover` | modifiée | 13.72 / 12.63 / 14.31 | 13.84 / 12.68 / 11.41 | AA |
| `ink3` sur `hover` (liste) | modifiée | 5.17 | 6.12 | AA |
| `ink2` sur `hover` (pastille « Arrêté ») | ajoutée | 7.24 (F) | 8.69 (F) | AA |
| `onError` sur `err` (Arrêter) | ajoutée | 6.72 | 7.57 | AA |
| `ink3` sur `active` (envoi désactivé) | ajoutée | 5.09 (F) | 5.69 (F) | AA |
| `tokenString` sur `listBackground` | ajoutée | 6.05 | 9.24 | AA |
| `accentText` (liens) | ajoutée | 8.71 / 8.03 / 9.13 | 10.11 / 9.46 / 8.65 | AA |
| `ink2` sur `elevated` (pastille de rail) | ajoutée | 8.51 | 8.73 | AA |
| `accentText` sur `selection` (rail, étiquette de projet) | ajoutée | 7.15 (F) / 6.62 (L) | 7.64 (F) / 7.14 (L) | AA |
| `ink3` sur « Bientôt » (`hover` sur barre latérale simulée) | ajoutée | 5.00 | 5.68 | AA, dépend du verre |
| `fieldBorder` contre le fond du champ | modifiée (avant, élevé : 1.64 / 2.08) | 3.72 / 3.69 / 3.72 | 3.75 / 3.75 / 3.72 | Non textuel, au moins 3:1 (section 2.6) |
| `fieldBorder` contre la surface | modifiée (avant, F : 1.56 / 2.40) | 3.54 / 3.27 / 3.72 | 4.33 / 4.05 / 3.72 | Non textuel, au moins 3:1 (section 2.6) |

### 2.4 Valeurs de la charte sous WCAG AA (signalées, non corrigées)

| # | Paire | Ratio | Portée | Proposition (non appliquée sans accord) |
|---|---|---|---|---|
| A2 | Barre `--amber` sur élément sélectionné de la barre latérale, clair | **2.96** (fond simulé) | La charte annonce « au moins 3:1 ». L'état reste porté par la graisse, la teinte et le trait VoiceOver. | Mesurer au rendu. |
| A3 | Remplissage `--accent` sur piste `--bg-active`, sombre | **2.71** (fenêtre), **2.49** (liste), **2.26** (carte) | Barre de progression si elle est redessinée | Garder `ProgressView` natif et écrire le pourcentage à côté. |
| A4 | Composer désactivé à `opacity 0.62` : texte d'invite | clair **2.74** ; sombre **3.75** | Le texte donne la consigne « Ajoutez une clé ». Les contrôles désactivés sont exemptés, mais l'information est utile. | Atténuer le seul bouton, pas le texte. Voir D17. |
| A5 | `--fg-3` sur verre clair au-dessus d'une bulle utilisateur | environ **4.20** (simulation sans flou) | Invite du composer | Mesurer au rendu ; repli : `ink2` (5.41). |
| A6 | `--accent` en couleur de texte, sombre | **3.73 / 3.49 / 3.19** | Interdit par usage (`accentText` à la place). Concerne les liens système (E12). | Règle R-C3. |
| A7 | `--amber` en couleur de texte, clair | **4.02 / 3.71 / 4.22** | Interdit par usage | Règle R-C2. |

A1 (`--border-field`, auparavant 1.64 / 1.56 en clair et 2.08 / 2.40 en sombre) est corrigé (D16, section 2.6) ; les identifiants A2 à A7 sont conservés. Le contour `ink3` sous Increase Contrast (6.60 clair, 6.79 sombre) n'est plus nécessaire au critère 1.4.11 ; il reste proposé comme renfort, car `ADDENDUM-projets.md` demande des champs renforcés sous ce réglage.

Marges faibles mais conformes : `fieldBorder` contre un popover au pire cas 3.17 clair et 3.13 sombre ; `onAccent` sur `accent` sombre 4.92 ; barre ambre sur ligne sélectionnée de liste claire 3.06 ; `ink3` sur ligne sélectionnée de liste claire 4.79 ; initiale blanche sur Anthropic clair 4.98.

Incohérences des pastilles WCAG de `index.html` (aucune n'est un échec) : `--fg-2` annoncé 6.8 / 8.6, calculé 8.11 / 10.20 sur `--bg-window` ; en sombre, `--ok`, `--warn`, `--err` annoncés 7.2 / 8.9 / 6.2, qui correspondent aux anciens fonds de `Theme.swift` ; avec les fonds de la charte : 7.38 / 8.52 / 5.97.

### 2.5 Paires de base (inchangées)

| Paire | Clair (F / L / E) | Sombre (F / L / E) |
|---|---|---|
| `ink` | 15.38 / 14.19 / 16.12 | 16.24 / 15.19 / 13.90 |
| `ink2` | 8.11 / 7.48 / 8.51 | 10.20 / 9.54 / 8.73 |
| `ink3` | 6.30 / 5.81 / 6.60 | 7.83 / 7.33 / 6.70 |
| `warn` sans fond | 7.14 / 6.58 / 7.48 | 11.80 / 11.04 / 10.10 |
| `err` sans fond | 6.41 / 5.91 / 6.72 | 7.67 / 7.18 / 6.56 |
| `ok` sans fond | 6.56 / 6.05 / 6.88 | 9.88 / 9.24 / 8.45 |
| `onAccent` sur `accent` / `accentHover` | 7.53 / 9.50 | 4.92 / 5.93 |
| `onAccent` sur bulle (haut, bas) | 13.94 / 16.12 | 7.03 / 9.17 |
| `onProvider` (Anthropic, Gemini, OpenAI) | 4.98 / 5.68 / 5.55 | 8.83 / 9.42 / 9.98 |
| Code : mot-clé, type, commentaire sur `listBackground` | 8.03 / 5.78 / 5.81 | 9.46 / 11.04 / 7.33 |
| `amberInk` sur `amberSoft` | 6.11 / 5.70 / 6.36 | 8.52 / 7.92 / 7.20 |
| Anneau `focusRing` (non textuel) | 7.19 / 6.63 / 7.53 | 10.11 / 9.46 / 8.65 |
| `amber` (non textuel) | 4.02 / 3.71 / 4.22 | 8.30 / 7.76 / 7.10 |

### 2.6 Contour de champ `fieldBorder` : calculs (D16)

Exigence : WCAG 1.4.11, au moins 3:1 contre l'intérieur du champ et contre la surface qui l'entoure. Teinte inchangée, seul l'alpha change.

**Méthode** (H5). Composition en sRGB, canal arrondi : `résultat = alpha x dessus + (1 - alpha) x dessous`. Intérieur = `fieldBackground` sur la surface. Contour = `fieldBorder` sur l'intérieur (le fond passe sous le trait, en CSS comme avec `strokeBorder` sur un fond). Luminance `L = 0.2126 R + 0.7152 G + 0.0722 B` (canaux linéarisés) ; ratio `(Lclair + 0.05) / (Lfoncé + 0.05)`.

**Choix de l'alpha** : le plus faible alpha à deux décimales qui donne au moins **3.10:1** dans tous les cas ci-dessous (marge de 0.1, égale à la tolérance du test 8.3).

**Clair, `#2A1C2D @ 0.55`**

| Surface qui porte le champ | Surface | Intérieur | Contour | L contour | Contre l'intérieur | Contre la surface |
|---|---|---|---|---|---|---|
| Fenêtre, contenu, feuilles | `#FBF9FA` (L 0.9516) | `#FFFFFF` | `#8A828C` | 0.2326 | 3.72 | 3.54 |
| Liste, inspecteur, réglages | `#F4EFF2` (L 0.8738) | `#FFFEFE` | `#8A828B` | 0.2323 | 3.69 | **3.27** |
| Élevé (cartes) ; repli opaque des popovers | `#FFFFFF` (L 1.0000) | `#FFFFFF` | `#8A828C` | 0.2326 | 3.72 | 3.72 |
| Popover sur la fenêtre | `#FDFBFC` (L 0.9691) | `#FFFFFF` | `#8A828C` | 0.2326 | 3.72 | 3.61 |
| Popover, pire cas (noir derrière) | `#EEECED` (L 0.8428) | `#FEFEFE` | `#89828B` | 0.2315 | 3.70 | **3.17** |

**Sombre, `#F6EFF5 @ 0.43`**

| Surface qui porte le champ | Surface | Intérieur | Contour | L contour | Contre l'intérieur | Contre la surface |
|---|---|---|---|---|---|---|
| Fenêtre, contenu, feuilles | `#19121C` (L 0.0072) | `#291E2E` | `#817884` | 0.1977 | 3.75 | 4.33 |
| Liste, inspecteur, réglages | `#211826` (L 0.0112) | `#291E2F` | `#817884` | 0.1977 | 3.75 | 4.05 |
| Élevé (cartes) ; repli opaque des popovers | `#2A1F30` (L 0.0169) | `#2A1F30` | `#827885` | 0.1987 | 3.72 | 3.72 |
| Popover sur la fenêtre | `#2B1D31` (L 0.0161) | `#2A1F30` | `#827885` | 0.1987 | 3.72 | 3.76 |
| Popover, pire cas (blanc derrière) | `#392C3E` (L 0.0302) | `#2B2031` | `#827985` | 0.2011 | 3.71 | **3.13** |

Exemple (liste, clair) : intérieur = `0.96 x #FFFFFF + 0.04 x #F4EFF2` = `#FFFEFE` ; contour = `0.55 x #2A1C2D + 0.45 x #FFFEFE` = `#8A828B` ; contre la liste : `(0.8738 + 0.05) / (0.2323 + 0.05)` = 3.27.

Valeurs écartées (ratio le plus faible) :

| Alpha | Surfaces opaques | Popover, pire cas |
|---|---|---|
| clair 0.52 | 3.02 (liste) | sous 3:1 |
| clair 0.54 | 3.19 (liste) | 3.08, sous la marge |
| sombre 0.36 | 3.03 (élevé) | sous 3:1 |
| sombre 0.40 | 3.42 (élevé) | **2.88, sous 3:1** |
| sombre 0.42 | 3.62 (élevé) | 3.05, sous la marge |

Limites :
- « Popover » est calculé avec `--glass-bg-strong` (0.94), flou ignoré. La matière réelle des popovers et des feuilles système est inconnue : à mesurer au rendu. Aucun champ n'est aujourd'hui spécifié dans un popover (C9 n'en a pas) ; les feuilles de formulaire sont peintes en `contentBackground`.
- Aucun champ n'est spécifié sur la barre latérale, un bandeau ou une ligne sélectionnée : non calculé.
- **Les champs natifs `.roundedBorder` (C7) n'utilisent pas ce jeton** : leur contour est dessiné par le système et reste à mesurer. Le jeton s'applique à `HubSearchField`.
- Le composer au repos utilise `glassStroke`, non concerné. Sous « Réduire la transparence », son contour `fieldBorder` donne 3.68 (clair) et 3.82 (sombre) contre `glassOpaque`, mais en sombre seulement 1.6 à 2.1:1 contre une bulle utilisateur qui passerait derrière lui.

**Focus et erreur restent distincts du repos**

| État | Forme et position | Contre les surfaces (F / L / E), clair ; sombre | Contre le contour au repos, clair ; sombre |
|---|---|---|---|
| Repos | trait 1 pt `fieldBorder` | voir ci-dessus | s.o. |
| Focus | anneau **supplémentaire** de 3 pt, décalé de 1, `focusRing` | 7.19 / 6.63 / 7.53 ; 10.11 / 9.46 / 8.65 | 2.03 ; 2.34 (avant : 4.59 ; 4.15) |
| Erreur | trait 1,5 pt `err`, icône `xmark.octagon` et message | 6.41 / 5.91 / 6.72 ; 7.67 / 7.18 / 6.56 | 1.81 ; 1.77 (avant : 4.10 ; 3.15) |

L'écart de luminance avec le repos diminue puisque le repos est plus foncé. Le focus reste distinct par l'anneau ajouté, son épaisseur et sa teinte : il ne doit jamais être une simple recoloration du trait. L'erreur reste distincte par l'icône et le message (PA-20), puis la teinte et l'épaisseur ; en niveaux de gris, ne pas compter sur le seul trait. Dans `styles.css`, `.field.is-error` reste à 1 px.

---

## 3. Catalogue des composants

Priorités : **P1** nécessaire à la migration des écrans existants ; **P2** utile, sans écran bloquant ; **P3** agents ou usage futur, à ne pas implémenter sans demande.

### 3.1 Conventions communes

**Natif conservé et teinté (ne pas redessiner)** : `Button` primaire (`.borderedProminent`), secondaire (`.bordered`) et lien ; `Toggle(.switch)` ; `Picker` (menu et `.segmented`) ; `TextField` et `SecureField` en `.roundedBorder` ; `Menu`, menus contextuels ; `popover` ; `sheet`, `alert` ; `toolbar` ; `NavigationSplitView`, `HSplitView`, `.inspector` ; `List` et sa sélection ; `TabView` des Réglages ; `ProgressView` ; `DisclosureGroup` ; `ContentUnavailableView`. Les cotes CSS correspondantes (`.switch` 38 x 22, `.segmented`, `.btn` secondaire) sont données à titre indicatif et ne sont pas imposées.

**Personnalisé** : tout ce qui suit dans ce catalogue sans mention « natif ».

**États par défaut d'un élément personnalisé interactif** :
- Survol : fond `hover` (charte : `.btn:hover`, `.side-item:hover`).
- Pressé : échelle 0.97 en 110 ms `easeOut`, au pointer-down (CHARTES §5). Non appliqué aux boutons natifs (D10).
- Focus clavier : anneau système quand le contrôle est focalisable par le système ; anneau `HubFocusRing` 3 pt, décalage 2, uniquement là où l'app gère le focus (composer, recherche). Jamais les deux.
- Désactivé : opacité 0.48 (`.btn:disabled`).
- Chargement : `ProgressView` `.small` + libellé textuel ; action désactivée (proposition).
- Erreur : `xmark.octagon` + texte en `err`.

**Reduce Motion** : aucune échelle, rotation, pulsation, clignotement ni glissement. Changement instantané ou fondu d'au plus 180 ms.

**Reduce Transparency** (D2) : `HubGlassSurface` (composer, toast) remplace le verre par son fond opaque de repli (section 1.8). Les composants système (barre latérale, barre d'outils, popovers, menus, feuilles, alertes) sont laissés au système, sans substitution manuelle (opacité à vérifier). Les fonds de la couche de contenu sont déjà opaques.

**Increase Contrast** (proposition) : contours `fieldBorder` à la place de `glassStroke` ; contour des champs personnalisés en `ink3` ; séparateurs `separatorStrong` ; pastilles avec contour. Si `accessibilityShowBorders` est vrai, tout contrôle personnalisé sans bordure en dessine une.

### 3.2 Matrice des états

« Std » : convention 3.1. « Natif » : état fourni par le système. « s.o. » : sans objet.

| Composant | Repos | Survol | Pressé | Focus clavier | Désactivé | Chargement | Erreur |
|---|---|---|---|---|---|---|---|
| Boutons primaire, secondaire, lien | Natif teinté | Natif | Natif | Natif | Natif | Libellé + `ProgressView` | s.o. |
| `HubDangerButton` | texte `err` | fond `errBackground` | Natif | Natif | Std | idem ci-dessus | s.o. |
| `HubIconButton` | transparent, `ink2` | `hover`, `ink` | Std | Système | Std | `ProgressView` à la place du glyphe | s.o. |
| `HubSearchField` | `fieldBorder` 1 | s.o. | s.o. | anneau 3 pt | opacité 0.6 (actuel) | s.o. | s.o. |
| `HubFormField` | Natif | Natif | Natif | Natif | Natif | champ désactivé + ligne d'attente | contour `err` + message |
| `HubPickerRow` | transparent | `hover` | `selectionStrong` | Système | Std | s.o. | note `warn` sous le groupe |
| `HubComposer` | verre | s.o. | s.o. | anneau 3 pt | invite explicative, bouton inactif | bouton Arrêter | via `HubBanner` |
| `HubSendButton` | `accent` | `accentHover` | Std | Système | `active` + `ink3` | mode Arrêter (`err`) | s.o. |
| `HubSidebarRow` | transparent | Natif (`List`) | Natif | Natif | s.o. | s.o. | s.o. |
| `HubListRow` | transparent | Natif ; `hover` hors `List` | Natif | Natif | s.o. | `HubSkeleton`, point « En cours » | icône + libellé d'état |
| `HubRailPill` | `elevated` | `hover` (proposition) | Std | Système | s.o. | point ambre | indicateur `xmark.octagon` |
| `HubCodeCard` (bouton Copier) | `elevated` | `hover` | Std | Système | s.o. | s.o. | s.o. ; « Copié » 1,6 s |
| `HubStatusBadge`, `HubTag`, `HubProviderAvatar` | statique | s.o. | s.o. | s.o. | s.o. | variante « En cours » | variante erreur |
| `HubBanner` | statique | s.o. | s.o. | ses boutons | boutons désactivés | bouton en cours | ton erreur |
| `HubCard`, `HubInfoList`, `HubUserBubble`, `HubEmptyState` | statique | s.o. | s.o. | texte sélectionnable ou actions | s.o. | `HubSkeleton` | s.o. |
| `HubToast` | verre | s.o. | s.o. | ne prend pas le focus ; boutons au Tab | s.o. | s.o. | s.o. |
| `HubProgress`, `HubStepList` | déterminé | s.o. | s.o. | s.o. | s.o. | indéterminé | étapes arrêtées + carte d'échec |

### 3.3 Statuts (PA-20)

`HubStatus` (proposition) : `success, warning, error, info, running, stopped, interrupted, neutral(symbol:)`. Le symbole, les couleurs et le conteneur sont déduits du cas ; l'app fournit le libellé, obligatoire.

| Statut | SF Symbol | Pastille | Bandeau ou ligne de résultat | Jetons | Exemples existants |
|---|---|---|---|---|---|
| `success` | `checkmark.circle.fill` | pastille douce | fond doux | `ok` / `okBackground` | Valide, Dossier retrouvé |
| `warning` | `exclamationmark.triangle` | `warn` sur `warnBackground` | **barre gauche 4 pt**, pas de cadre | `warn` / `warnBackground` | Dossier introuvable, quota, liste non actualisée |
| `error` | `xmark.octagon` | `err` sur `errBackground` | **cadre complet 1,5 pt** | `err` / `errBackground` | Invalide, Échec, champ en erreur |
| `info` | `info.circle` | `info` sur `infoBackground` | discret, contour 1 pt `separator` | `info` / `infoBackground` | Clonage annulé, confidentialité |
| `running` | point ambre 7 pt (pas de symbole) | fond `selection`, texte `accentText` | s.o. | `amber` + `accentText` | Test en cours, Clonage, Génération |
| `stopped` | `stop.fill` | neutre, fond `hover` | s.o. | `ink2` | Arrêtée |
| `interrupted` | `pause.circle` | avertissement | barre gauche | `warn` | Interrompu ; « Réponse incomplète » (proposition) |
| `neutral` (proposition) | `circle.dashed`, `questionmark.circle`, `wifi.slash`, `pencil`, `eye.slash`, `key`, `clock` | fond `hover`, `ink2` | fond `fieldMuted` | `ink2` | Non configurée, Non testée, Non vérifiée, Masqué |

Règles : icône (ou point) **et** libellé toujours présents ; un symbole n'a qu'un sens ; le symbole est masqué à VoiceOver, le libellé porte le sens. Variantes pleines (`.fill`) tolérées seulement pour les indicateurs d'au plus 11 pt posés sur une pastille (proposition) : la forme reste la même.

### 3.4 Fiches

Chaque fiche donne : couche (verre ou contenu), base, anatomie, accessibilité, Reduce Motion (RM), Reduce Transparency (RT). « RM, RT : aucun effet » signifie que le composant n'a ni mouvement ni transparence propre.

#### Boutons et contrôles

**C1. Boutons** (P1, natif teinté). Variantes : `hubPrimary` (`.borderedProminent`), `hubSecondary` (`.bordered`), `hubGhost` (`.borderless`, `ink2`), `hubLink` (`.link`, `accentText`), `HubDangerButton` (rôle `.destructive`, texte `err`, libellé explicite terminé par « … » s'il ouvre une confirmation). Hauteur minimale 28 ; grandes actions `.controlSize(.large)`. Une seule action primaire par zone. Accessibilité : libellé visible, contexte ajouté au libellé lu (« Modifier la clé, Anthropic »). Couche : contenu, ou plein sur verre. RM, RT : aucun effet.

**C2. `HubIconButton`** (P1). 32 x 32, rayon 6, glyphe 15, `ink2` (action principale d'en-tête : `accentText`). Paramètres : `systemImage`, `label` obligatoire (nom accessible et infobulle), `hint` (raccourci). Remplace les `Label(...).labelStyle(.iconOnly)` ; la bascule reste un `Toggle(.button)` stylé. RM : pas d'échelle à l'appui. RT : aucun effet.

**C3. Bouton flottant en verre** (P3). Natif `.buttonStyle(.glass)` ; aucun écran actuel n'en a besoin.

**C4. Interrupteur, segmenté** (P1, natif teinté). `Toggle(.switch)` avec libellé (masqué visuellement, jamais absent) ; `Picker(.segmented)` pour 2 à 3 choix.

**C5. `HubKeyCap`** (P2). Minimum 22 x 21, marge horizontale 6, rayon 5, 11 medium `ink2`, fond `elevated`, contour 1 `separatorStrong`. Accessibilité : masqué si le raccourci est déjà dans l'indice du contrôle voisin ; sinon lu en toutes lettres (« Commande virgule »). RM, RT : aucun effet.

#### Saisie

**C6. `HubSearchField`** (P1). Conteneur autour d'un `TextField(.plain)` : hauteur minimale 32, marge horizontale 10, espacement 7, rayon 6, fond `fieldBackground`, contour `fieldBorder`, loupe `ink3`, bouton Effacer 28 x 28. Focus : anneau 3 pt décalé de 1. Accessibilité : libellé « Rechercher dans les ... », loupe masquée, « Effacer » ; conserver Échap (vider puis rendre le focus à la liste). Contenu. RM, RT : aucun effet. `.searchable` n'est pas introduit (le placement actuel est conservé). Contour de 1 pt, au moins 3:1 au repos (section 2.6) ; au focus, l'anneau s'ajoute au contour sans le remplacer.

**C7. `HubFormField`** (P1). Libellé 12 semibold `ink2`, champ natif, puis aide 11.5 `ink3` ou erreur 11.5 medium `err` avec `xmark.octagon` ; espacement 5. En erreur : contour `err` sur le champ (le natif ne l'offre pas : superposition rayon 6, 1,5 pt). Accessibilité : libellé lié au champ ; erreur ajoutée à l'indice (« invalide. {message} ») et annoncée ; la valeur reste le texte saisi. Contenu.

**C8. `HubMaskedValue`** (P1). Libellé + valeur mono 12 sur `fieldMuted`, rayon 6, marges 10 x 4. Reçoit la chaîne **déjà masquée** et le libellé lu (4 derniers caractères épelés). Le composant ne reçoit jamais un secret complet. Aucune sélection de texte.

#### Sélecteur et composer

**C9. `HubModelPicker`** : `HubPickerGroupHeader` + `HubPickerRow` dans un `popover` natif (P1). Largeur minimale 276, marge 6, ligne : marges 6 x 8, rayon 7 (voir D4), sélection `selection` + semibold + `checkmark` `accentText`. En-tête de groupe : point 7 pt + nom 11 semibold `ink3`, séparateur entre groupes. Accessibilité : en-tête avec trait `.isHeader` ; ligne « {modèle}, {fournisseur}[, ajouté manuellement] », trait `.isSelected` ; coche et étiquette visuelle masquées ; flèches, Entrée, Échap. Verre : celui du popover système, sans `glassEffect` ajouté. RM, RT : système.

**C10. `HubComposer`** (P1, **verre personnalisé**). Marges 8 (haut, bas), 16 (gauche), 10 (droite), espacement 8, rayon 22, `HubGlassSurface`, largeur maximale 598, champ `TextField(axis: .vertical)` 13.5, 1 à 6 lignes. États : vide (envoi désactivé), saisie, génération (champ désactivé, Arrêter), sans clé (invite explicative). La logique clavier (`ComposerEditing`, Entrée, Maj+Entrée) reste dans l'app, qui fournit le champ en `ViewBuilder`. Focus : anneau 3 pt autour de la capsule. Accessibilité : « Message », indice Entrée / Maj+Entrée. RT : fond opaque `glassOpaque`, contour `fieldBorder` (D2). RM : aucun mouvement propre.

**C11. `HubSendButton`** (P1, plein, **jamais de verre**). Cercle 30, glyphe 13 bold. `send` : `arrow.up`, `accent` / `onAccent` ; désactivé : `active` / `ink3` ; `stop` : `stop.fill`, `err` / `onError`. Accessibilité : « Envoyer le message » / « Arrêter la génération » (indice ⌘.). Les deux modes diffèrent par la forme, pas seulement la couleur. RM : pas d'échelle.

#### Navigation et coque

**C12. `HubSidebarRow` + `HubSelectionBackground`** (P1, dans `List` natif). Hauteur minimale 34, marge horizontale 10, espacement 8, rayon 10 (voir D4). Actif : `selection` + libellé semibold + barre `amber` 3 pt (retraits 7). Icône `accentText` pour une section disponible, `ink3` pour « bientôt » ; pastille « Bientôt » 10.5 semibold `ink3` sur `hover`. Pastille « En cours » avec compteur : P3. Sous sélection système accentuée : texte et icône `onAccent`. Accessibilité : un seul élément, « {Section}[, bientôt disponible] », trait `.isSelected` ; barre décorative. Fond de barre latérale : verre système, ne pas peindre. Pied « Réglages… » : même ligne, avec `HubKeyCap` ⌘, (P2).

**C13. `HubPaneHeader`** (P1, contenu, opaque). Hauteur minimale 52, marge horizontale 12, titre `headline` avec trait `.isHeader`, actions à droite. La barre d'outils de la conversation reste native (verre système) ; l'en-tête de liste est du contenu et n'a pas de verre.

**C14. `HubListRow`** (P1, contenu). Marges 10 x 12, rayon 10, espacements 3 x 8. Emplacements : titre (`headline`, 1 ligne), méta à droite (`caption`, tabulaire), aperçu (12 `ink2`, 2 lignes), pied (point + modèle 11 `ink3`, `HubTag`), accessoire (progression). Sélection : `selection` + barre `amber` (retraits 9). Variantes : conversation, projet, essai de clonage, conversation d'un projet, modèle (Réglages). Accessibilité : élément unique avec le libellé fourni par l'app ; actions nommées conservées ; infobulle pour tout texte tronqué. La variante modèle reste un conteneur (`children: .contain`).

**C15. `HubRailPill`** (P1). Cercle 32 dans une cible 44 x 40, initiale 14 semibold. Repos : `elevated`, contour 1 `separator`, `ink2`. Sélection : `selection`, contour 1,5 `accent`, `accentText` bold. Indicateur : point ambre (en haut à droite, détouré en `listBackground`), `xmark.octagon` (échec), `exclamationmark.triangle` (dossier introuvable ; contour `warn` en renfort). Accessibilité : bouton, `.isSelected`, libellé complet fourni (état inclus), infobulle. RM : point fixe. Sous Increase Contrast : contour sélectionné `ink`, 2 pt (comportement actuel).

**C16. `HubSectionLabel`** (P1). Style `sectionLabel`, `ink3`, trait `.isHeader`. La capitalisation est appliquée par `.textCase` (VoiceOver lit le texte d'origine).

#### Chat

**C17. `HubUserBubble`** (P1, contenu). Largeur maximale 78 % de la colonne, marges 10 x 14, rayons 16 / 16 / 5 (bas droit) / 16, dégradé `userBubble`, texte 13.5 `onAccent`, sélectionnable. Note d'état dessous (`caption`, icône). Accessibilité : « Vous, {heure}. {texte} ».

**C18. `HubAssistantMessage`** (P1, contenu). En-tête : avatar 18 (proposition, usage actuel), nom 12 semibold `ink2`, heure `caption` tabulaire `ink3`. Corps : `prose`, largeur de lecture. Pied : `HubStatusBadge` (arrêtée, incomplète). Attente du premier jeton : `HubRunningDot` + texte. Accessibilité : pendant le flux, libellé stable « {Modèle}, réponse en cours » (comportement actuel à conserver) ; pas d'animation du contenu en streaming.

**C19. `HubStreamingCaret`** (P1). Barre 2.5 x 15 `amber`, rayon 2, 3 pt après le texte ; clignotement 1,1 s par paliers vers l'opacité 0.15. Masqué à VoiceOver (l'état est porté par « Génération en cours… »). RM : fixe. Implémentation en `Text` concaténé ou `TextRenderer` laissée au développeur, sans recalcul de mise en page à chaque clignotement.

**C20. `HubCodeCard`** (P1, contenu). Rayon 14, fond `listBackground`, contour `separator`. En-tête : marges 6 x 12, langage `codeMeta` `ink3`, bouton Copier (hauteur 28, `doc.on.doc` puis `checkmark`). Corps : marge 12, `code`, défilement horizontal, texte sélectionnable. Reçoit un `AttributedString` déjà coloré et `copied`. Accessibilité : « Copier le bloc de code » / « Copié ». RM, RT : aucun effet.

**C21. `HubProviderAvatar`, `HubProviderDot`** (P1). Paramètre `HubProviderKind` (`anthropic, gemini, openai, other` ; `other` en `ink3`). Avatar 30, rayon 8, initiale 13 bold `onProvider`. Point 7. Toujours masqués à VoiceOver et **toujours à côté du nom écrit**.

#### États et retours

**C22. `HubStatusBadge`** (P1). Capsule, marges 3 x 9, espacement 5, 11.5 semibold, icône 12. Accessibilité : élément unique « Statut : {libellé} ».

**C23. `HubBanner`** (P1, contenu, **jamais de verre**). Marges 12 x 14, rayon 10, espacement 10, icône 16 teintée, titre `headline` `ink`, corps 12.5 `ink2`, actions à droite s'il y en a une, dessous s'il y en a plusieurs (proposition). Tons : `warning` (barre gauche 4), `error` (cadre 1,5), `info` (contour 1 `separator`), `success` (fond doux). Variante `inline` (ligne de résultat) : mêmes règles de barre et de cadre, sans titre ; variante `strip` pleine largeur (base temporaire), barre gauche conservée. Accessibilité : « {Titre}. {Message} », annoncé à l'apparition par l'app (`announce`) ; boutons atteignables (`children: .contain`). Increase Contrast : cadre erreur 2,5, contour avertissement 2 (comportement actuel de `ProblemCardView`). RM : apparition en fondu ou instantanée.

**C24. `HubTag`** (P1). Capsule, marges 2 x 7, 11 medium, icône + texte. Tons : `manual` (`amberInk` / `amberSoft`, `hand.point.up.left`), `project` (`accentText` / `selection`, `square.stack.3d.up`), `warning`, `neutral`, `count`. Lu dans le libellé de la ligne parente (masqué en propre). Retour à la ligne par `TagFlow` (à déplacer dans le package sous `HubFlowLayout`).

**C25. `HubRunningDot`, `HubSkeleton`** (P1). Point `amber` 7 (10 avec détourage sur le rail), pulsation d'opacité 1 vers 0.45 en 0,9 s (paramètres actuels, proposition) ; toujours accompagné d'un libellé ou inclus dans le libellé parent. Squelette : barres `fieldMuted`, rayon 4, pulsation identique, élément unique « Chargement ... », affiché après 200 ms par l'app. RM : fixes.

**C26. `HubProgress`, `HubStepList`** (P1). `ProgressView(value:)` natif teinté `accent` (la cote de 5 pt n'est pas imposée) avec pourcentage tabulaire écrit. Indéterminé sous RM : texte « En cours… » seul. Étapes : fait `checkmark.circle.fill` `ok` ; en cours `HubRunningDot` + semibold ; à venir `circle` `ink3`. Accessibilité : « Progression du clonage », valeur « 42 %, téléchargement des fichiers » ; « {étape} : terminé / en cours / à venir » ; jamais d'annonce par pourcent.

#### Surfaces

**C27. `HubCard`** (P1, contenu). `elevated`, rayon 14, contour `separator`, `HubShadow.card`. Marges : standard 16 ; fournisseur 14 x 16, espacement 10 (`.prov-card`).

**C28. `HubInfoList`** (P1, contenu). Variante inspecteur : lignes libellé à gauche `ink3`, valeur à droite medium `ink`, 12 pt, espacement 7 ; empilement vertical si la valeur ne tient pas (proposition, obligatoire pour les chemins). Accessibilité : chaque paire lue ensemble (`accessibilityLabel` + `accessibilityValue`). Inspecteur : `.inspector` natif, marge 14, fond `listBackground`, sans verre.

**C29. `HubEmptyState`** (P1, contenu). Centré, marges 28 x 20, espacement 10. Visuel : `brand` (symbole 44) pour « Par quoi commençons-nous ? », `symbol` (SF Symbol sur disque `selection`, 68 ou 48 en compact, usage actuel, proposition) ailleurs. Titre `title2` (`headline` en compact, proposition) avec `.isHeader` ; texte 12.5 `ink2`, largeur maximale 420 ; une action principale au plus. Les puces d'amorce (`.prompt-chip`) sont P3 : elles supposent un comportement inexistant (D15). Visuel masqué à VoiceOver. Doit défiler si la hauteur manque.

**C30. `HubConfirmDialog`** (P1). Contenu d'une `sheet` native (conserver : Entrée et Échap annulent). Largeur 300 (charte) portée à 380 si le texte est long (proposition ; largeur actuelle). Symbole de l'app 48, titre `alertTitle`, message 12 `ink2`, deux boutons de largeur égale : Annuler primaire, action destructive à bordure, texte `err`. Matière : celle de la feuille système, aucun `glassEffect` ; le fond opaque actuel est retiré si la feuille système reste lisible (à vérifier). Accessibilité : `.isModal`, titre lu à l'ouverture, focus sur Annuler.

**C31. `HubToast`** (P1, **verre personnalisé**). Marges 10 x 14, rayon 14, espacement 10, `HubGlassSurface`, icône 16 `ok`, titre semibold, détail facultatif 11.5 `ink2` (non fourni par l'app aujourd'hui), bouton plein (`.borderedProminent`), fermer 28 x 28. Non temporisé, ne vole pas le focus. Accessibilité : « {Nom} est prêt », annonce unique. RM : apparition en fondu. RT : fond opaque `glassOpaqueStrong`, contour `fieldBorder` (D2).

#### Marque

**C32. `HubBrandMark`, `HubWordmark`** (P1 pour le symbole, P2 pour le bloc-marque). Voir section 5.

#### Agents (P3, listés seulement)

`HubStopAgentButton` (fond `err`, `onError`, `stop.fill`, libellé « Arrêter l'agent ») ; badge « Autonomie complète » (`amberSoft`, `amberInk`, contour 40 %, icône éclair, libellé) ; `HubAgentOutput` (`.aout` : `listBackground`, rayon 10, marges 12 x 14, mono 12, texte inerte, contenu) ; pastille « point + N » en barre latérale ; ligne d'exécution.

---

## 4. Correspondance vues actuelles vers composants

Chemins relatifs à `app/Hub/`.

### Socle

| Élément (fichier:ligne) | Devient |
|---|---|
| `Support/Theme.swift:10-144` | `HubColor`, `HubSpace`, `HubRadius`, `HubFont`, `HubShadow` ; supprimer `Theme` en fin de migration |
| `Support/Theme.swift:71-78` `providerColor` | Reste dans l'app : `ProviderID` vers `HubProviderKind` |
| `Support/Theme.swift:146-155` | `hubTint()`, styles C1 |
| `Support/Theme.swift:158-183` | C21 |
| `Support/Theme.swift:186-204` `AmberSpinner` | C25 (D12) |
| `Support/CodeHighlighter.swift:102, 111, 113` | `HubColor.token*` ; colorer les chaînes avec `tokenString` (modification de présentation, test `RedesignTests` à garder vert) |

### Coque et navigation

| Élément | Composant |
|---|---|
| `Views/SidebarView.swift:20-37` | C12 (pied) |
| `Views/SidebarView.swift:43-98` | C12 |
| `Views/RootView.swift:20` ; `Views/ProjectSheets.swift:309-354` | C31 |
| `Views/RootView.swift:68-75` | Natif conservé (`ContentUnavailableView`) |
| `Views/RootView.swift:84-96` | C23 `strip`, `warning` |
| `Views/ConversationListView.swift:28-55` ; `Views/ProjectsSectionView.swift:67-79` | C13 + C2 |
| `Views/ConversationListView.swift:37-51, 347-367, 377-400` ; `Views/ProjectsSectionView.swift:185-210, 236-256, 383-393` ; `Views/ProjectDetailView.swift:296-310` | C2 |
| `Views/ConversationListView.swift:57-87` ; `Views/ProjectsSectionView.swift:81-113` | C6 |
| `Views/ConversationListView.swift:153-172` ; `Views/ProjectsSectionView.swift:163-181` | Pied de liste : `caption` `ink3` tabulaire |
| `Views/ConversationListView.swift:176-192` | `HubSelectionBackground` |
| `Views/ConversationListView.swift:194-240` | C14 |
| `Views/ConversationListView.swift:252-271` | C24 `project` |
| `Views/ConversationListView.swift:317-343` | C25 `HubSkeleton` |
| `Views/ConversationListView.swift:427-498` ; `Views/ProjectsSectionView.swift:413-473` | C15 |
| `Views/ConversationListView.swift:274-302` ; `Views/ProjectsSectionView.swift:213-234` | Menus natifs, inchangés |
| `Views/ProjectsSectionView.swift:260-371` | C14 + C26 + C25 |
| `Views/ChatSectionView.swift:21` ; `Views/ProjectsSectionView.swift:20` | `HubMotion.panelSpring` |

### Chat

| Élément | Composant |
|---|---|
| `Views/ConversationDetailView.swift:17-35` | Barre d'outils et `.inspector` natifs |
| `Views/ConversationDetailView.swift:36-69` ; `Views/ThreadView.swift:15-23` | C29 |
| `Views/ConversationDetailView.swift:83-95` | Inspecteur en superposition : `HubShadow.popover` (proposition) |
| `Views/ConversationDetailView.swift:104-127` | Bouton natif de barre d'outils + C21 |
| `Views/ConversationDetailView.swift:132-270` | C9 ; étiquette manuelle (l. 233-241) en C24 `manual` |
| `Views/ConversationDetailView.swift:274-355` | C28, C16, C1 |
| `Views/ConversationDetailView.swift:362-411` | C28 + `Menu` natif + C23 `inline` |
| `Views/ThreadView.swift:14` | Espacement 22 vers `HubSpace.s5` (SPEC §9.2) |
| `Views/ThreadView.swift:46-51, 188-201` | C22 `stopped` + C1 |
| `Views/ThreadView.swift:95-124` | C17 |
| `Views/ThreadView.swift:126-170` | C18, C25 |
| `Views/ThreadView.swift:173-177` | C19 |
| `Views/MessageContentView.swift:15-37` | Style `prose` et `inlineCode` |
| `Views/MessageContentView.swift:41-116` | C20 |
| `Views/ComposerView.swift:23-69, 83-107` | C10, C11 |
| `Views/StatusBannerView.swift:64-139` | C23 (textes et actions restent dans la vue) |
| `Views/EmptyStateView.swift:4-41` | C29 |
| `Views/ConfirmSheet.swift:6-48` ; `Views/ChatSectionView.swift:30-36` ; `Views/ProjectsSectionView.swift:31-38` ; `Views/RootView.swift:40-47` | C30 |

### Réglages

| Élément | Composant |
|---|---|
| `Views/GitHubSettingsView.swift:14-22` | `TabView` natif |
| `Views/AccountsView.swift:13-22` ; `Views/GitHubSettingsView.swift:42-47` | Titre `title2` + C1 |
| `Views/AccountsView.swift:30-39, 63-106, 315-323` ; `Views/GitHubSettingsView.swift:70-97` | C27, C21 (l'avatar « G » neutre est conservé, D18) |
| `Views/AccountsView.swift:122-147` ; `Views/GitHubSettingsView.swift:109-124` | C7 |
| `Views/AccountsView.swift:170-184` | C1 `hubLink` |
| `Views/AccountsView.swift:206-219` ; `Views/GitHubSettingsView.swift:149-162` | C8 |
| `Views/AccountsView.swift:242-246` ; `Views/GitHubSettingsView.swift:175-178` | `HubDangerButton` |
| `Views/AccountsView.swift:253-275, 328-381` ; `Views/GitHubSettingsView.swift:183-231` | C23 `inline` |
| `Views/AccountsView.swift:278-312` ; `Views/GitHubSettingsView.swift:296-325` | C22 |
| `Views/GitHubSettingsView.swift:244-267` | `DisclosureGroup` natif |
| `Views/GitHubSettingsView.swift:279-292` | C23 `info` |
| `Views/ModelsSectionView.swift:20-35` | `DisclosureGroup` natif |
| `Views/ModelsSectionView.swift:81-99` | C23 `inline` ou texte `caption` |
| `Views/ModelsSectionView.swift:134-138` | C25 `HubSkeleton` |
| `Views/ModelsSectionView.swift:141-143` | `TextField` natif |
| `Views/ModelsSectionView.swift:159-233` | C14 `modèle`, C4 ; cible du menu portée à 28 x 28 |
| `Views/ModelsSectionView.swift:247-295` | C24, `HubFlowLayout` |
| `Views/ModelFormSheet.swift:20-122` | C7, `Picker` natif ; marge 22 vers `s6` |

### Projets

| Élément | Composant |
|---|---|
| `Views/ProjectSheets.swift:6-14` | C7 (message d'erreur) |
| `Views/ProjectSheets.swift:18-147, 172-251, 255-304` | Feuilles natives, C7, C8 (destination en valeur non masquée), C1 |
| `Views/ProjectSheets.swift:149-168` | C23 `info` |
| `Views/ProjectSheets.swift:216-225` | C23 `error` |
| `Views/ProjectsSectionView.swift:121-124` ; `Views/ProjectDetailView.swift:31-77` | C29 |
| `Views/ProjectDetailView.swift:80-169` | C23 (ton selon `CloneProblemContent.tone`) ; l'association reste dans l'app |
| `Views/ProjectDetailView.swift:184-187, 261-314` | Titres `title1` et `largeTitle`, C7 (renommage) |
| `Views/ProjectDetailView.swift:316-340` | C1 dans `HubFlowLayout` |
| `Views/ProjectDetailView.swift:344-423` | C27 + C26 |
| `Views/ProjectDetailView.swift:427-480` | C23 `warning` puis `error` |
| `Views/ProjectDetailView.swift:482-496` | C23 `success` |
| `Views/ProjectDetailView.swift:500-553` | C27 + C28 |
| `Views/ProjectDetailView.swift:555-617` | C27 + C14 + C24 `count` |

---

## 5. Icône d'app et logo

### 5.1 Fichiers (`design/logo/`)

| Fichier | Contenu constaté | Statut |
|---|---|---|
| `luina-l-orbite-solaire.png` | L ambre, double anneau, planètes, fond prune sombre, image carrée | **Symbole retenu** |
| `luina-mark.svg` | Deux arcs et un noyau ambre, **sans L** | Ne représente pas le symbole retenu (D13) |
| `luina-mark-mono.svg` | Même dessin, monochrome `currentColor` | Désigné par `index.html` pour la barre de menus, mais sans L (D13) |
| `luina-wordmark.svg` | Ancien dessin + texte non vectorisé, couleurs claires figées | Pas de variante sombre ; à ne pas intégrer en l'état |
| `luina-l-ruban.png`, `luina-l-orbite-ambre.png`, `luina-l-curseur.png`, `luina-icon-orbite.png`, `luina-icon-monogramme.png` | Pistes écartées | Ne pas embarquer |
| `index.html` | Planche de comparaison | Documentation |
| `icone/` | Calques d'icône demandés par l'utilisateur, à produire par un autre agent (D13) | Contenu non vérifié par cette spécification |

L'« L » provisoire (PA-21, addendum agents) est remplacé par l'Orbite Solaire de la charte. L'app n'a actuellement **aucune** icône (`Assets.xcassets` ne contient que `AccentColor`).

### 5.2 Usages et règles (charte, section 01)

- Zone de protection : au moins 18 % du côté de l'icône autour du squircle.
- Ne jamais recolorer le L en prune ni retirer le contraste du fond obsidienne.
- Barre de menus : gabarit monochrome uniquement (aucun élément de barre de menus n'existe aujourd'hui).
- Tailles montrées : 136, 56, 36, 24, 16. Dans l'app : 44 (état vide), 48 (confirmation).
- `HubBrandMark(size:)` : copie du PNG dans les ressources du package (original inchangé), masque `RoundedRectangle(cornerRadius: size * 0.2237, style: .continuous)`, `accessibilityIgnoresInvertColors()`, masqué à VoiceOver quand le nom ou le titre est voisin ; sinon libellé « Luina Harness ».
- `HubWordmark` : symbole 54, « Luina » bold et « Harness » regular (rendu en `PlusJakartaSans-Medium`, section 1.6) `accentText`, 28 pt ; accroche « Espace IA & Agents · macOS » 11 semibold, majuscules (texte fourni par l'app). Composé en SwiftUI, pas à partir du SVG.

### 5.3 Limites des PNG pour une icône macOS 26

1. Image aplatie, sans calques : pas de profondeur Liquid Glass ni de variantes sombre, claire translucide ou teintée.
2. Reflets, halos et verre sont cuits dans l'image et se superposeraient aux effets système.
3. Un liseré arrondi semble visible dans le fond (coin supérieur gauche) : risque de double arrondi sous le masque système.
4. L'anneau extérieur arrive à environ 5 % des bords : marge faible sous masque.
5. À 16 et 32 pt, anneaux fins et petites planètes disparaissent ; il faut un dessin simplifié.
6. Aucune source vectorielle. Dimensions exactes, profil colorimétrique et canal alpha non vérifiés (à lire avec `sips`).

Cible : fichier `.icon` créé dans Icon Composer, calques proposés : fond obsidienne, anneau extérieur, anneau de verre prune, anneau ambre et planètes, L. L'utilisateur a demandé la production des calques (D13) : un autre agent les crée dans `design/logo/icone/` (contenu, découpage et rendu non vérifiés ici).
Provisoire (proposition, seulement tant que les calques ne sont pas livrés et relus) : `AppIcon` dans `app/Hub/Assets.xcassets` à partir du PNG et de ses réductions, étiqueté provisoire ; vérifier le rendu dans le Dock, le Finder, `⌘Tab` et les notifications avant de livrer (le traitement par macOS 26 d'une icône carrée pleine est à constater).

---

## 6. Ambiguïtés et décisions à prendre par l'utilisateur

La colonne « Retenu par défaut » s'applique tant que l'utilisateur n'a pas tranché.

Mise à jour du 2026-12-02 : **D2, D6, D13 et D16 sont décidées** (leur colonne centrale donne la décision). Toutes les autres gardent leur valeur « retenue par défaut ».

| # | Question | Retenu par défaut | Alternative |
|---|---|---|---|
| D1 | Si l'utilisateur choisit une couleur d'accent système autre que « Multicolore », macOS remplace l'accent des contrôles natifs (à vérifier). La prune doit-elle s'imposer ? | Respect du choix système pour les contrôles natifs ; prune pour les composants personnalisés | Redessiner les contrôles (déconseillé) |
| D2 | Reduce Transparency : la charte dit que le système givre le verre ; `styles.css`, SPEC §8.3 et le code actuel imposent un fond opaque. | **Tranché (arbitrage du manager : pas de régression d'accessibilité)** : fond opaque de repli conservé, avec `glassOpaque` et `glassOpaqueStrong` (sections 1.8 et 3.1). CHARTES §4 reste à aligner. | Écartée : système seul, repli supprimé |
| D3 | La sélection système d'une `List` peut remplir la ligne en accent (texte blanc) et masquer la teinte douce et la barre ambre. | Conserver `List` et sa sélection native | Liste personnalisée : perte du clavier et de VoiceOver natifs (déconseillé) |
| D4 | Rayons hors échelle dans `styles.css` : 8 (barre latérale, avatar, segmenté), 7 (ligne de sélecteur), 5 (code en ligne, raccourci, pointe de bulle), alors que CHARTES §5 dit 10 pour les lignes. | Lignes et barre latérale : 10 ; avatar 8, sélecteur 7, détails 5 (`HubMetrics`) | Suivre `styles.css` (barre latérale 8) |
| D5 | La grille est de 4 pt, mais `styles.css` utilise 6, 7, 10, 14 dans ses composants. | Mise en page : `HubSpace` ; marges internes : valeurs exactes de `styles.css` | Tout ramener à des multiples de 4 |
| D6 | Polices Plus Jakarta Sans, Inter, JetBrains Mono absentes. | **Tranché (téléchargement autorisé par l'utilisateur)** : polices et licences de `design/charte/fonts/` embarquées ; repli système si l'enregistrement échoue (section 1.6) | Écartée : polices système seules |
| D7 | Les tailles de la charte diffèrent des styles de texte macOS. | Tailles de la charte | Styles système (largeTitle 26, title2 17, caption 10) |
| D8 | Texte agrandi : sans Dynamic Type sur macOS, faut-il un réglage de taille dans l'app ? La SPEC le suppose (écran 15). | Mises en page robustes, pas de nouveau réglage | Réglage de taille de lecture (nouvelle fonctionnalité) |
| D9 | Panneaux : « 240 ms » et ressort `response 0.35` sont tous deux demandés. | Ressort pour panneaux et inspecteur ; 240 ms pour les fondus de panneau | Courbe à 240 ms partout |
| D10 | L'échelle 0.97 à l'appui s'applique-t-elle aux boutons natifs ? | Non, composants personnalisés seulement | Style personnalisé pour tous les boutons |
| D11 | Curseur : la charte le fait clignoter, le code le garde fixe. | Clignote hors Reduce Motion | Toujours fixe |
| D12 | Spinner ambre absent de la charte mais utilisé (et cité dans les addendums). | Remplacé par le point ambre | Conserver le spinner pour l'attente du premier jeton |
| D13 | Les trois SVG ne reprennent pas le symbole retenu. | **Tranché pour l'icône (demande de l'utilisateur)** : produire les calques, créés par un autre agent dans `design/logo/icone/` (section 5.3). SVG inchangé : ne pas les intégrer ; PNG pour le symbole dans l'app | Non demandé : redessiner les SVG et le gabarit monochrome |
| D14 | La confirmation de la charte montre le symbole de l'app à la place du triangle. | Symbole de l'app | Garder une icône de danger (ni triangle ni octogone, réservés par PA-20) |
| D15 | Puces d'amorce de la charte : aucune fonction correspondante. | Non implémentées | Spécifier leur comportement |
| D16 | `--border-field` sous 3:1. | **Résolu (demande de l'utilisateur)** : jeton foncé, `#2A1C2D @ 0.55` en clair et `#F6EFF5 @ 0.43` en sombre (avant : 0.24 et 0.24), section 2.6. Les champs natifs ne sont pas concernés | Sans objet |
| D17 | Composer désactivé à 62 % : consigne peu lisible. | Texte à pleine opacité, bouton inactif (écart assumé à la maquette) | Opacité 0.62 conforme à la maquette |
| D18 | Avatar GitHub neutre : non défini par la charte. | Conservé | Autre représentation |
| D19 | Pastille d'une conversation en échec : la SPEC demande une icône d'avertissement, PA-20 réserve l'octogone aux erreurs ; l'état ne distingue pas quota et erreur. | `xmark.octagon` | Triangle, ou transmettre le type d'échec (modifie la présentation du modèle) |
| D20 | Texte secondaire sur verre : la charte utilise `fg-2` et `fg-3` ; la SPEC et les règles Liquid Glass demandent la couleur primaire. | Charte | Texte primaire sur composer et toast |
| D21 | « Non traité par … » et tests impossibles n'ont pas de statut PA-20 défini. | « Non traité » : `info.circle` ; test impossible : `neutral` avec l'icône actuelle | Les traiter en avertissement avec barre |

---

## 7. Règles vérifiables

| Id | Règle | Vérification |
|---|---|---|
| R-C1 | Prune = identité et action : primaire, interrupteur actif, focus, bulle utilisateur, neutres teintés, progression. | Revue des écrans clair et sombre |
| R-C2 | L'ambre n'est jamais un fond de bouton, jamais du texte, jamais seul porteur d'un statut. Usages permis : curseur, indicateur « En cours », barre active 3 pt, badge décoratif (`amberSoft` + `amberInk`), point d'attention. | Recherche de `HubColor.amber` : uniquement C12, C14, C15, C19, C25 |
| R-C3 | `accent` n'est jamais une couleur de texte ou de lien : `accentText`. | Recherche `foregroundStyle(HubColor.accent)` : aucun résultat ; liens contrôlés en sombre |
| R-C4 | Une couleur de fournisseur est toujours accompagnée de l'initiale et du nom (avatar) ou du nom (point). | Revue |
| R-C5 | Aucune couleur littérale hors de `HubDesign`. | Recherche `Color(`, `.red`, `.white`, `NSColor(` dans `app/Hub/Views` |
| R-C6 | Champ personnalisé : contour `fieldBorder` 1 pt au repos, au moins 3:1 ; focus par anneau ajouté (3 pt, décalage 1) ; erreur par trait `err` 1,5 pt, `xmark.octagon` et message. | Test 8.3 ; mesure au rendu ; lecture en niveaux de gris |
| R-F1 | Aucune police résolue hors de `HubFont` ; repli système (chasse fixe pour le mono) si l'enregistrement échoue. | Recherche `.custom(` hors de `HubFont` ; test du repli |
| R-F2 | `cv02 cv03 cv04 cv11` sur Inter uniquement. | Test des descripteurs par famille |
| R-F3 | JetBrains Mono sans ligatures : commandes, chemins, branches et code caractère par caractère. | Test des glyphes ; revue visuelle |
| R-F4 | Les 3 licences des polices sont dans le bundle livré. | Inspection de l'app construite |
| R-S1 | Tout statut a icône ou forme et libellé (tableau 3.3). Avertissement : barre 4 pt ; erreur : cadre 1,5 pt. | Test du mappage `HubStatus` ; lecture en niveaux de gris |
| R-S2 | `exclamationmark.triangle` = avertissement uniquement ; `xmark.octagon` = erreur uniquement. | Recherche des symboles dans le code |
| R-G1 | Verre uniquement en couche fonctionnelle : barre latérale, barre d'outils, composer, popovers, menus, toast, feuilles et alertes système. | Recherche `glassEffect` : uniquement `HubGlassSurface` |
| R-G2 | Aucun verre en contenu : listes, fil, bulles, cartes, inspecteur, bandeaux, sorties d'agent. | Revue |
| R-G3 | Jamais verre sur verre : les boutons posés sur du verre sont pleins ou natifs non vitrés ; jamais `.glass` dans le composer ou le toast. | Recherche `.buttonStyle(.glass` |
| R-G4 | Ne pas peindre la barre latérale ni la barre d'outils. Sous Reduce Transparency, seul `HubGlassSurface` remplace le verre, par `glassOpaque` (composer) ou `glassOpaqueStrong` (toast) avec contour `fieldBorder` ; aucune autre substitution. | Revue + test avec le réglage actif |
| R-L1 | Espacements de mise en page : 4, 8, 12, 16, 20, 24, 32, 40 (`HubSpace`). | Recherche `padding(` et `spacing:` avec littéraux dans les vues |
| R-L2 | En-tête au moins 52 ; ligne de barre latérale au moins 34 ; cible au moins 28 x 28 ; bouton icône 32 x 32. | Inspecteur d'accessibilité (cadres) |
| R-L3 | Rayons uniquement depuis `HubRadius` ou `HubMetrics`. | Recherche `cornerRadius:` avec littéraux |
| R-L4 | Prose limitée à 598 pt. | Fenêtre large |
| R-T1 | Heures, dates, compteurs, durées, pourcentages en chiffres tabulaires. | Revue des emplacements de la section 4 |
| R-T2 | Aucune hauteur fixe sur un conteneur de texte ; chemins et noms complets accessibles. | Fenêtre 900 x 600, textes longs |
| R-M1 | Appui personnalisé : 0.97 en 110 ms ; interface 180 ms ; panneaux 240 ms ou ressort sans rebond (`dampingFraction` 1.0). | Test unitaire de `HubMotion` ; revue |
| R-M2 | Reduce Motion : aucune échelle, pulsation, rotation, clignotement ni glissement ; fondu court ou instantané. | Test avec le réglage actif |
| R-A1 | Tout bouton sans texte a un nom accessible et une infobulle ; tout décor est masqué à VoiceOver. | `accessibility-audit`, VoiceOver |
| R-A2 | Libellés et identifiants d'accessibilité existants inchangés. | `HubTests` + parcours VoiceOver |

---

## 8. Passation

### 8.1 Ordre de migration (proposition)

1. Sauvegarder ou mettre `app/` sous git avant toute modification (aucun retour arrière possible aujourd'hui).
2. Créer le package : jetons, polices (section 1.6) et tests. Ajouter à `project.yml`, régénérer le projet, compiler.
3. Faire de `Theme` un relais vers `HubColor`, `HubRadius`, etc. : seul effet visible, les valeurs de la section 2.1.
4. Corriger les écarts majeurs E1 à E4, E6, E12 avec `HubStatus`, `HubBanner`, `HubStatusBadge`, `HubSendButton`.
5. Migrer par écran : Chat, listes, Réglages, Projets. Une vérification clair et sombre par écran.
6. Supprimer `Theme` et les composants devenus morts.
7. Icône : à partir des calques de `design/logo/icone/` une fois livrés et relus ; sinon icône provisoire (section 5.3), après accord.

### 8.2 Notes développeur

- Swift 6, concurrence stricte : jetons en constantes statiques `Sendable` ; vues sur `MainActor`.
- Environnements à lire dans les composants : `colorScheme` (seulement si nécessaire), `colorSchemeContrast`, `accessibilityReduceMotion`, `accessibilityShowBorders`, `accessibilityDifferentiateWithoutColor`, `backgroundProminence`.
- Chaque composant a des `#Preview` clair et sombre, avec texte long, état vide et erreur.
- Ne pas introduire de dépendance tierce.
- `ConversationSelectionBackground`, `CardSurface`, `Tag`, `TagFlow`, `StatusPill`, `ProviderAvatar` sont partagés entre fichiers : migrer toutes les références dans le même lot.

### 8.3 Tests unitaires du package

1. Chaque jeton résout aux valeurs de la section 1 en apparence claire et sombre.
2. Calcul WCAG : recalculer les paires des sections 2.3 à 2.6 (tolérance 0.1) ; les paires A2 à A7 sont attendues sous le seuil et documentées ; chaque cas retenu de la section 2.6 donne au moins 3.0.
3. `HubStatus` : symbole et conteneur conformes au tableau 3.3.
4. Le package ne dépend ni de `HubCore` ni de `HubShared`.
5. Polices : les 13 fichiers s'enregistrent et se résolvent par nom PostScript ; un échec simulé donne le repli système ; les variantes `cv` ne sont posées que sur Inter ; en JetBrains Mono, `->`, `=>`, `!=`, `==`, `//`, `--` donnent les glyphes de chaque caractère (comparer les identifiants de glyphes, pas leur nombre) ; les 3 licences sont dans les ressources.

### 8.4 Scénarios QA

1. Clair et sombre : Chat (vide, streaming, erreurs réseau, quota, modèle introuvable), listes normales et réduites, Réglages (6 états de carte), Projets (vide, clonage, échec, dossier introuvable), confirmations, toast.
2. Niveaux de gris : chaque statut reste identifiable.
3. VoiceOver : libellés identiques à l'existant ; annonces non répétées pendant le streaming.
4. Clavier seul avec navigation au clavier complète : anneau visible partout, jamais doublé ; Entrée et Échap annulent les confirmations.
5. Reduce Motion, Reduce Transparency, Increase Contrast, Differentiate Without Color, bordures visibles : un passage chacun.
6. Couleur d'accent système différente de Multicolore (D1).
7. Contrastes mesurés au rendu (Accessibility Inspector) : verre sur bulle et code, barre latérale sélectionnée, liens, contours de champs, sélection système.
8. Fenêtre 900 x 600, inspecteur superposé, noms de 200 caractères, emoji et écriture de droite à gauche, 0 et 500 conversations.
9. Non-régression : `HubTests` et tests des packages inchangés et verts ; aucun accès réseau ; aucun accès disque nouveau hors lecture des ressources du bundle.
10. Contour de champ, clair et sombre : recherche, champs natifs en carte et en feuille, au repos, au focus, en erreur et désactivé. Mesurer au rendu, y compris les champs natifs (non couverts par le jeton).
11. Polices : accents français, `4 6 9 a` en Inter, chiffres tabulaires, chemins et branches avec `->` ou `--` en mono, U+202F en mono, troncatures en fenêtre 900 x 600 (chasses différentes de la police système).
12. Réduire la transparence : composer et toast opaques et lisibles ; barre latérale, popovers, menus et feuilles opaques par le système (à constater).
