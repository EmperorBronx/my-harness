# Luina Harness - Spécification de conception, lot 1 (coque + Chat)

Plateforme : macOS 26 minimum, SwiftUI, Liquid Glass autorisé. Un seul utilisateur, tout en local.
Maquettes : `design/*.html` (ouvrir `index.html`). Elles sont statiques et illustrent l'intention ; ce n'est pas du code de production. Les glyphes texte (❝ ✉ ✎ ▤ ⚙ ◆) remplacent les SF Symbols (voir table des icônes).

## 1. Hypothèses (à valider)

1. Nom provisoire « Luina Harness ». Langue de l'interface : français (chaînes à externaliser pour la localisation).
2. Une fenêtre principale unique (pas de multi-fenêtres au lot 1) + la scène Settings.
3. Les clés d'API sont stockées dans le Trousseau macOS ; seules les 4 derniers caractères sont lisibles par l'interface.
4. Noms de modèles (Claude Sonnet, Claude Opus, Gemini Pro, Gemini Flash) : exemples. La liste réelle vient de l'API de chaque fournisseur ou d'une configuration, jamais figée dans l'interface.
5. Les conversations sont stockées en local ; la recherche porte sur le titre et le contenu des messages.
6. Les 3 sections Mails, Notes, Projets sont sélectionnables (états « bientôt disponible »), pas grisées.
7. Pas d'Annuler (Undo) pour la suppression de conversation au lot 1.
8. Pas de support multi-langue, de glisser-déposer ni de pièces jointes au lot 1 (hors périmètre).

## 2. Arborescence de navigation

```
Luina Harness (une fenêtre)
├─ Barre latérale (Sections, ordre fixe, ⌘1 à ⌘4)
│  ├─ Chat      ⌘1  -> Liste des conversations | Conversation | [Inspecteur]
│  ├─ Mails     ⌘2  -> État « bientôt disponible »
│  ├─ Notes     ⌘3  -> État « bientôt disponible »
│  ├─ Projets   ⌘4  -> État « bientôt disponible »
│  └─ Pied : Réglages…  ⌘,
└─ Réglages (scène Settings)
   └─ Comptes IA (seul onglet au lot 1 ; la barre d'onglets n'apparaît qu'avec 2 onglets ou plus)
      └─ Un bloc par fournisseur : Anthropic, Google Gemini, [futurs]
```

Principes :
- Une section = une valeur d'une énumération `Section` (chat, mails, notes, projets). Ajouter une section revient à ajouter un cas, un raccourci ⌘N°, une icône et une vue de contenu.
- Navigation 3 colonnes (barre latérale / liste / détail) pour le Chat ; les sections futures choisissent leur propre structure. Les sections « bientôt » utilisent 1 colonne.
- La section active est la seule coche du menu Présentation et porte `aria-current` / trait « sélectionné ».
- Les chemins vers « Réglages > Comptes IA » depuis le Chat : ⌘, ; bouton de l'état vide ; bandeau d'erreur « clé refusée / manquante » ; pied de la barre latérale.

## 3. Fenêtre principale

### 3.1 Disposition (écrans 01, 14)

| Zone | Largeur (min / idéal / max) | Contenu |
|---|---|---|
| Barre latérale | 200 / 220 / 280 | 4 sections, pied Réglages. Matière verre (barre latérale native) |
| Liste des conversations | 260 / 300 / 360 (réduite : 56 fixe) | En-tête (titre, Nouvelle), recherche, liste, pied (compteur). Réductible en bande étroite (voir ci-dessous) |
| Conversation | 440 / flexible / flexible | En-tête (titre, modèle, inspecteur), fil, zone de saisie |
| Inspecteur (optionnel) | 260 / 280 / 320 | Fournisseur, modèle, date, nombre de messages, suppression |

- Taille minimale de fenêtre 900 x 600 pt ; par défaut 1280 x 800 pt, centrée au premier lancement.
- Inspecteur : bouton d'en-tête (trait bascule, `aria-pressed`) + ⌥⌘I ; fermé par défaut. Sous 1100 pt de large il s'affiche par-dessus la conversation (superposition), pas en réduisant la colonne centrale.
- Barre latérale : masquable (⌃⌘S). Elle ne passe pas en mode icônes.
- Liste des conversations réductible : un bouton d'en-tête (trait bascule, `aria-pressed`, icône `sidebar.left`) + ⌥⌘L fait passer la liste de sa largeur normale à une bande verticale de 56 pt, et inversement. La colonne Conversation récupère l'espace libéré.
  - Contenu de la bande réduite : bouton Nouvelle conversation (icône seule) ; bouton Rechercher (icône seule, rouvre la liste et place le focus dans le champ de recherche) ; une pastille ronde de 32 pt par conversation (initiale du titre ou icône du modèle), la conversation sélectionnée repérée par fond + contour (jamais la couleur seule) ; ordre identique à la liste. En-tête de liste, aperçus, dates et compteur sont masqués.
  - Chaque pastille affiche une infobulle avec le titre complet au survol et au focus clavier ; clic ou Entrée ouvre la conversation sans rouvrir la liste. Le menu contextuel (Supprimer) reste disponible.
  - Une conversation en cours de génération ou en erreur garde un indicateur sur sa pastille (point animé, sauf Reduce Motion, ou icône d'avertissement).
  - La transition de largeur dure 200 ms (instantanée si Reduce Motion). Le texte de recherche en cours est conservé à la réduction et le filtre reste appliqué à la bande.
  - Sous 1100 pt de large, la liste reste réductible par l'utilisateur mais n'est pas réduite automatiquement. Le choix est indépendant du masquage de la barre latérale (⌃⌘S) : les deux peuvent être combinés.
- Colonne de lecture : texte du fil limité à 46 rem de large, centré, pour garder des lignes lisibles sur grand écran.
- Zone de saisie : flottante au-dessus du fil (couche fonctionnelle, verre), 1 ligne au repos, jusqu'à 6 lignes puis défilement interne. Le fil a un padding bas pour que le dernier message ne soit jamais masqué.

### 3.2 Restauration au relancement

| Donnée | Restaurée | Règle |
|---|---|---|
| Section active | Oui | Persistée à chaque changement ; valeur inconnue ou section retirée -> Chat |
| Taille et position de la fenêtre | Oui | Cadre de fenêtre sauvegardé automatiquement ; position hors écran (écran débranché) -> recentrer sur l'écran principal ; respecter la taille minimale |
| Conversation sélectionnée | Oui | Si elle n'existe plus -> la plus récente, sinon état vide |
| Inspecteur ouvert/fermé, barre latérale masquée, liste des conversations réduite | Oui | Par défaut : inspecteur fermé, barre latérale visible, liste à largeur normale |
| Brouillon de saisie | Oui, par conversation | Conservé en local ; jamais conservé s'il contient une clé collée par erreur (hors périmètre de détection) |
| Génération en cours | Non | Au relancement, la réponse partielle est conservée avec le bandeau « Connexion interrompue » + Réessayer |
| Texte de recherche | Non | Vidé au relancement |

## 4. Composants

| Composant | Variantes / états | Notes |
|---|---|---|
| `SidebarItem` | repos, survol, sélectionné, focus clavier, avec pastille « Bientôt » | Hauteur mini 34 pt, icône + libellé, le libellé passe à la ligne si texte agrandi |
| `ConversationRow` | repos, survol, sélectionnée, focus ; titre long (tronqué fin, 1 ligne), aperçu 2 lignes, modèle, heure | Menu contextuel : Supprimer… (et plus tard Renommer…) |
| `SearchField` | vide, saisie, résultats, aucun résultat | Natif (`.searchable` ou champ dédié selon le placement de la liste) |
| `ModelPicker` | fermé, ouvert (menu), désactivé pendant la génération (hypothèse) | Menu groupé par fournisseur ; fournisseur sans clé : entrées grisées + action « Ajouter une clé… » |
| `MessageUser` | normal | Bulle alignée à droite, texte sélectionnable |
| `MessageAssistant` | complet, en streaming (curseur + « Génération en cours… »), incomplet (erreur), arrêté par l'utilisateur | Rendu Markdown (hors périmètre détaillé ici) ; texte sélectionnable en tout temps |
| `Composer` | vide (Envoyer désactivé), saisie, génération (Arrêter), désactivé (sans clé) | Entrée envoie, ⇧Entrée = nouvelle ligne |
| `StatusBanner` | erreur (réseau, clé), avertissement (quota) | Dans le fil, après le dernier message ; Réessayer + actions secondaires |
| `EmptyState` | sans clé, nouvelle conversation, aucune conversation, aucun résultat, section à venir | Titre + explication + 1 action principale |
| `ConfirmAlert` | suppression de conversation, suppression de clé | Alerte modale native, défaut = Annuler |
| `ProviderCard` | non configurée, saisie, test en cours, valide, invalide, test impossible | Générée depuis une liste de fournisseurs |
| `KeyField` | masqué (champ sécurisé), erreur | Jamais d'affichage en clair |
| `Inspector` | fermé, ouvert | Informations en lecture seule + suppression |

Icônes (SF Symbols suggérés) : Chat `bubble.left.and.bubble.right`, Mails `envelope`, Notes `note.text`, Projets `square.stack.3d.up`, Réglages `gearshape`, Nouvelle `square.and.pencil`, Rechercher `magnifyingglass`, Envoyer `arrow.up.circle.fill`, Arrêter `stop.circle.fill`, Inspecteur `sidebar.right`, Avertissement `exclamationmark.triangle`, Valide `checkmark.circle.fill`, Supprimer `trash`.

## 5. États du Chat (une maquette par état)

| État | Écran | Comportement clé |
|---|---|---|
| Streaming | 01 | Jetons ajoutés au fil ; fil collé en bas tant que l'utilisateur n'a pas remonté ; Arrêter visible ; saisie désactivée |
| Vide, sans clé | 02 | Liste vide, CTA « Ouvrir Réglages > Comptes IA », Nouvelle conversation atténuée |
| Vide, nouvelle conversation | 03 | Invite « Par quoi commençons-nous ? », focus dans la saisie |
| Chargement liste | 04 | Squelettes (seulement si le chargement dépasse 200 ms) |
| Attente du premier jeton | 04 | « Claude Sonnet prépare une réponse… », Arrêter actif |
| Erreur réseau | 05 | Réponse partielle conservée, bandeau + Réessayer + Copier |
| Erreur de quota / débit | 06 | Bandeau avertissement + Réessayer + Changer de modèle + Ouvrir Comptes IA |
| Recherche : résultats / aucun résultat | 07 | Filtrage à la frappe, compteur, effacer |
| Suppression | 08 | Alerte, défaut = Annuler |
| Clé manquante / refusée (401) | via 05 | Bandeau « Clé d'API manquante / refusée », action « Ouvrir Comptes IA » à la place de Réessayer |
| Arrêt par l'utilisateur | 01 -> | Réponse partielle conservée, pastille « Arrêtée », actions Continuer / Réessayer (à confirmer) |

Cas limites : titre très long (tronqué), conversation à 1 message, centaines de conversations (liste paresseuse, pas de pagination visible), réponse très longue (défilement fluide, pas de saut quand de nouveaux jetons arrivent), bloc de code large (défilement horizontal interne), changement de modèle en pleine génération (désactivé), suppression de la conversation en cours de génération (annule la requête), perte de réseau au milieu d'un flux (écran 05), deuxième envoi rapide (impossible : saisie désactivée), fenêtre redimensionnée pendant le streaming (pas de saut de défilement).

## 6. Réglages > Comptes IA (écrans 10 à 12)

Fenêtre 640 pt de large, hauteur selon le contenu (défilement si trop grand), non redimensionnable en largeur.

États d'un `ProviderCard` :

| État | Badge (texte + icône) | Contenu | Actions |
|---|---|---|---|
| Non configurée | « Non configurée » (gris) | Phrase d'invitation | Ajouter une clé… |
| Saisie / modification | « Modification en cours » | Champ sécurisé « Nouvelle clé d'API » + aide | Annuler, Enregistrer et tester |
| Test en cours | « Test en cours… » + spinner | Message de progression (10 s max) | Annuler le test ; autres actions désactivées |
| Valide | « Valide » (vert, coche) | Clé masquée + 4 derniers caractères ; « Testée aujourd'hui à HH:MM » | Tester, Modifier la clé…, Supprimer la clé… |
| Invalide | « Invalide » (rouge, triangle) | Message d'erreur du fournisseur traduit en conseil | Modifier la clé… (principal), Tester, Supprimer |
| Non vérifiée (test impossible) | « Non vérifiée » (gris) | « Impossible de tester : pas de connexion Internet » ou « délai dépassé » | Réessayer le test |

Messages (modèles) :
- Valide : « Connexion réussie. Testée aujourd'hui à 10:41. »
- Invalide (401/403) : « Clé refusée par {fournisseur}. Vérifiez que la clé est complète et que l'API est activée, puis modifiez la clé. »
- Réseau : « Impossible de tester : pas de connexion Internet. »
- Délai : « {fournisseur} n'a pas répondu dans les 10 secondes. Réessayez. »
- Limite atteinte pendant le test : « La clé est valide mais la limite d'utilisation est atteinte. » (badge Valide + avertissement, hypothèse)

Règles de sécurité de l'interface :
- La clé n'est jamais affichée en entier : points + 4 derniers caractères, ni dans l'interface, ni dans les journaux, ni dans les erreurs, ni dans le presse-papiers, ni dans l'accessibilité (valeur épelée uniquement pour les 4 derniers).
- Champ sécurisé, sans bouton « afficher », correction automatique désactivée.
- Un test raté n'efface pas la clé existante. Un remplacement n'a lieu qu'après test réussi.
- La suppression demande confirmation et rappelle les 4 derniers caractères.
- Extensibilité : un fournisseur = nom, logo, URL d'aide pour obtenir une clé, format attendu (message de validation en amont, sans bloquer), test de connexion, liste de modèles. Le bouton « Ajouter un fournisseur… » (désactivé au lot 1) ouvrira un menu des fournisseurs disponibles ; les blocs sont triés par ordre d'ajout.

## 7. Menus et raccourcis (écran 13)

| Action | Raccourci | Menu |
|---|---|---|
| Aller à Chat / Mails / Notes / Projets | ⌘1 / ⌘2 / ⌘3 / ⌘4 | Présentation |
| Nouvelle conversation | ⌘N | Fichier |
| Rechercher dans les conversations | ⌘F | Édition |
| Réglages | ⌘, | Luina Harness |
| Masquer / afficher la barre latérale | ⌃⌘S | Présentation |
| Afficher / masquer l'inspecteur | ⌥⌘I | Présentation |
| Réduire / développer la liste des conversations | ⌥⌘L | Présentation |
| Envoyer / nouvelle ligne | ↩ / ⇧↩ | Conversation |
| Arrêter la génération | ⌘. | Conversation |
| Réessayer | ⌘R | Conversation |
| Changer de modèle | ⇧⌘M | Conversation |
| Conversation précédente / suivante | ⌥⌘↑ / ⌥⌘↓ | Conversation |
| Supprimer la conversation | ⌘⌫ | Conversation |
| Fermer la fenêtre, Quitter, Masquer | ⌘W, ⌘Q, ⌘H | Standard |
| Plein écran | ⌃⌘F | Présentation |

Chaque action est atteignable à la fois par un menu et par un raccourci. Les éléments hors contexte sont grisés, pas retirés.

## 8. Accessibilité

### 8.1 Libellés accessibles par élément

| Élément | Libellé (nom accessible) | Rôle / état / valeur | Notes |
|---|---|---|---|
| Barre latérale | « Sections » | Liste de navigation | |
| Chat | « Chat » | Bouton, sélectionné | |
| Mails / Notes / Projets | « Mails, bientôt disponible » | Bouton, sélectionné si actif | La pastille ne se lit pas deux fois |
| Réglages (pied) | « Réglages » | Bouton | Indice : « Ouvre la fenêtre Réglages, ⌘, » |
| Nouvelle conversation | « Nouvelle conversation » | Bouton | Indice ⌘N ; si sans clé : état désactivé + « Ajoutez d'abord une clé d'API » |
| Champ de recherche | « Rechercher dans les conversations » | Champ de recherche | Bouton effacer : « Effacer » |
| Liste des conversations | « Liste des conversations » / « Résultats de recherche, N conversations » | Liste | |
| Ligne de conversation | « {Titre}, {modèle}, {date}. {aperçu} » | Bouton, sélectionné | Une seule cellule de lecture ; actions via le menu d'actions rotor : « Supprimer » |
| En-tête de conversation | « {Titre} » | Titre niveau 1 | Titre complet même si tronqué |
| Sélecteur de modèle | « Modèle : {nom}. Changer de modèle pour cette conversation » | Bouton menu (déplié/replié) | Entrées : « {modèle}, {fournisseur} », cochée = sélectionnée |
| Bouton Inspecteur | « Afficher l'inspecteur » / « Masquer l'inspecteur » | Bouton à bascule | |
| Bouton Réduire la liste | « Réduire la liste des conversations » / « Développer la liste des conversations » | Bouton à bascule | Indice ⌥⌘L ; annonce « Liste réduite » / « Liste développée » |
| Pastille de conversation (liste réduite) | « {Titre}, {modèle}, {date} » ; en cours : « {Titre}, réponse en cours » ; erreur : « {Titre}, erreur » | Bouton, sélectionné | Même ordre que la liste ; infobulle = titre complet |
| Fil de messages | « Messages de la conversation » | Journal | Annonces ci-dessous |
| Message utilisateur | « Vous, {heure}. {texte} » | Texte | |
| Message assistant | « {Modèle}, {heure}. {texte} » ; incomplet : « {Modèle}, réponse incomplète » | Texte | |
| Champ de saisie | « Message » ; placeholder « Écrire un message à {modèle}… » | Zone de texte multiligne | |
| Envoyer | « Envoyer le message » | Bouton, désactivé si vide | |
| Arrêter | « Arrêter la génération » | Bouton | Indice ⌘. |
| Réessayer | « Réessayer » + contexte « la dernière réponse » | Bouton | |
| Bandeau d'erreur | « {Titre}. {Message} » | Alerte | Annoncé à l'apparition |
| Inspecteur | « Inspecteur » | Région | Paires étiquette/valeur lues ensemble (« Fournisseur, Anthropic ») |
| Bloc fournisseur | « {Fournisseur} » | Région/groupe | |
| Statut fournisseur | « Statut : Valide » | Texte | Icône masquée |
| Clé masquée | « Clé d'API enregistrée, se terminant par a, 9, Q, x » | Texte statique | Jamais plus |
| Champ nouvelle clé | « Nouvelle clé d'API » | Champ sécurisé | Aide liée comme description |
| Boutons des clés | « Tester la connexion, {fournisseur} », « Modifier la clé, {fournisseur} », « Supprimer la clé, {fournisseur} » | Bouton | |
| Alertes de suppression | « Supprimer {titre} ? … » | Alerte modale | Défaut Annuler |

Annonces VoiceOver (annonces ponctuelles, jamais en continu) : début de génération « {Modèle} répond », fin « Réponse terminée », arrêt « Génération arrêtée », erreur (rôle alerte), résultat de test « {Fournisseur} : connexion réussie / clé refusée », compteur de recherche, « Conversation supprimée », « Clé {fournisseur} supprimée », changement de section « {Section} ».

### 8.2 Clavier et focus

- Accès au clavier complet activable : toutes les actions possibles sans souris (menus, raccourcis, Tab, flèches, Espace, Entrée, Échap).
- Ordre de focus (Tab) : barre latérale -> en-tête de liste (Nouvelle) -> recherche -> liste -> modèle -> inspecteur -> fil -> saisie -> Envoyer/Arrêter -> inspecteur (si ouvert). Les flèches haut/bas naviguent dans la liste et la barre latérale ; Entrée ouvre.
- Anneau de focus système visible partout (3 pt, couleur d'accent) y compris sur les éléments en verre.
- Au changement de section au clavier, le focus va sur le titre de la zone de contenu. À l'ouverture d'une alerte, focus sur Annuler ; à la fermeture, retour à l'élément déclencheur.
- Échap : ferme alerte/menu/inspecteur superposé ; dans la recherche, vide puis rend le focus à la liste.
- Les raccourcis sans modificateur sont interdits dans les champs de texte.

### 8.3 Contraste, couleur, texte, mouvement

- Contrastes cibles : texte >= 4,5:1, grand texte et icônes porteuses de sens >= 3:1, contours de champs >= 3:1. Les jetons ont été choisis dans cet objectif mais les ratios réels sont à mesurer (point QA) ; je n'ai pas calculé de valeurs exactes.
- Le sens ne repose jamais sur la couleur seule : statuts = texte + icône (Valide, Invalide, Non configurée), erreurs = titre + icône, sélection = fond + gras dans la barre latérale, surlignage de recherche = fond + correspondance texte.
- Texte : styles sémantiques uniquement ; mises en page qui se réorganisent (écran 15) ; texte sélectionnable dans le fil.
- Texte sur verre : couleur primaire, pas de gris clair sur verre ; hiérarchie par taille et graisse.
- Reduce Motion : curseur de streaming fixe, spinner statique, squelettes sans pulsation, aucune animation de glissement ; transitions d'inspecteur et de sélection en fondu court ou instantanées ; défilement du fil sans animation.
- Reduce Transparency : barre latérale, saisie flottante, alertes et menus opaques. Increase Contrast : séparateurs et contours renforcés, surlignage souligné. Show Borders : respecter le réglage système pour les boutons.
- Réponses aux animations : aucun mouvement automatique non contrôlable ; le streaming s'arrête avec Arrêter.

## 9. Jetons de conception

### 9.1 Couleurs (valeurs de départ, à ajuster dans le catalogue d'assets)

| Jeton | Clair | Sombre | Usage |
|---|---|---|---|
| `bg.content` | #FFFFFF | #1E1E21 | Zone de conversation, réglages (cartes) |
| `bg.list` | #F6F6F8 | #252528 | Liste, inspecteur, fond réglages |
| `bg.sidebar` | rgba(232,232,238,.72) | rgba(44,44,50,.72) | Barre latérale (verre natif) |
| `bg.glass` | rgba(255,255,255,.62) | rgba(50,50,56,.62) | Saisie flottante, boutons flottants |
| `bg.selection` | rgba(10,95,216,.14) | rgba(90,162,255,.24) | Sélection |
| `bg.bubble.user` | #0A5FD8 | #1F6FE0 | Bulle utilisateur |
| `fg.primary` | #1D1D1F | #F5F5F7 | Texte |
| `fg.secondary` | #55555C | #B4B4BD | Texte secondaire |
| `fg.tertiary` | #6E6E76 | #9A9AA4 | Légendes, aides |
| `accent` | #0A5FD8 | #5AA2FF | Actions principales (en SwiftUI : couleur d'accent du système ou de l'app) |
| `status.ok` | #17703A | #4CD07A | Valide |
| `status.warn` | #8A5300 | #F0B240 | Quota |
| `status.error` | #B3261E | #FF7B72 | Erreur, invalide, destructif |
| `separator` | rgba(0,0,0,.12) | rgba(255,255,255,.14) | Séparateurs |
| `border.field` | rgba(0,0,0,.30) | rgba(255,255,255,.34) | Contour de champ |

En développement, préférer les couleurs sémantiques du système (`.primary`, `.secondary`, `.tint`, `separator`) quand elles existent ; les valeurs ci-dessus décrivent l'intention de la maquette. Texte en bleu d'accent sur fond clair : utiliser `accent.text` (#0A5FD8 / #7DB6FF).

### 9.2 Espacements (grille de 4 pt)

4, 8, 12, 16, 20, 24, 32. Marges de panneau 12 ; padding de carte 16 ; espace entre messages 20 ; hauteur d'en-tête 52 ; hauteur de ligne de barre latérale >= 34 ; cible cliquable mini 28 x 28 (boutons icône 32).

### 9.3 Rayons et élévation

Contrôles 6 ; cartes 10 ; bulles 16 ; saisie flottante 22 (capsule) ; alertes 20 ; fenêtre 16 (système). Ombre flottante : 0 6 24 / 14 % ; aucune ombre sur le contenu.

### 9.4 Typographie (police système SF, styles de texte)

| Rôle | Taille / graisse | Style SwiftUI |
|---|---|---|
| Titre d'écran vide | 17 / semi-gras | `.title2` |
| Titre de panneau, titres de carte | 13 / semi-gras | `.headline` |
| Corps, messages | 13 / normal | `.body` |
| Aperçu, aide, messages de résultat | 12 | `.callout` |
| Heure, modèle, légendes | 11 | `.caption` |
| Code | monospace 12 | `.system(.callout, design: .monospaced)` |

### 9.5 Mouvement

Durées 150 à 250 ms, ressort amorti sans rebond pour l'inspecteur et la sélection ; pas d'animation de contenu en streaming. Reduce Motion : fondu ou instantané.

## 10. Liquid Glass

- Couche fonctionnelle (verre) : barre latérale, barre d'outils/en-têtes, saisie flottante, alertes, menus, boutons flottants. Utiliser les composants système chaque fois que possible (ils adoptent déjà le verre) ; n'ajouter `glassEffect` qu'à la saisie flottante.
- Couche de contenu (jamais de verre) : liste de conversations, bulles, bandeaux d'état, cartes de réglages, inspecteur.
- Jamais verre sur verre : le bouton Envoyer/Arrêter dans la saisie est un remplissage plein, pas un second verre.
- Teinte réservée aux actions principales (Envoyer, Réessayer, Enregistrer et tester).
- Pas de substitution manuelle sous Reduce Transparency : le système givre le verre ; vérifier seulement les fonds personnalisés.
- Zone d'effet de bord de défilement : transition douce entre fil et saisie flottante plutôt qu'un séparateur dur.

## 11. Passation

### 11.1 Développeur (SwiftUI)

- Structure : `NavigationSplitView` à 3 colonnes pour le Chat (sidebar/content/detail), l'inspecteur en `.inspector`. Sélection de section liée à un état persisté (`@SceneStorage` ou équivalent) ; commandes via `Commands` et `CommandGroup` (menu Présentation avec cases cochées).
- Fenêtre : `.defaultSize(width: 1280, height: 800)`, contenu avec `.frame(minWidth: 900, minHeight: 600)` ; restauration automatique du cadre (nom d'autosave de fenêtre). Scène `Settings { }` avec un `TabView`/formulaire.
- Streaming : consommer un flux asynchrone de jetons ; annulation par la tâche ; le bouton Arrêter annule la tâche et conserve le texte partiel ; mises à jour de l'interface regroupées (pas une mise à jour par jeton si le coût est visible) ; défilement collant en bas sauf si l'utilisateur a remonté.
- Erreurs : modèle d'erreur typé (réseau, quota/débit, clé manquante, clé refusée, autre) -> bandeau correspondant ; ne jamais afficher d'erreur brute du fournisseur sans la traduire (conserver le texte brut dans le détail développeur seulement, sans clé).
- Clés : Trousseau uniquement ; l'interface reçoit un modèle de présentation avec `last4` ; jamais le secret. Journaux sans secret ni en-têtes d'autorisation. Test de connexion = requête minimale sans coût significatif (choix de l'API laissé au développeur).
- Accessibilité : `accessibilityLabel`, `accessibilityValue`, `accessibilityElement(children: .combine)` pour les lignes ; `AccessibilityNotification.Announcement` pour les annonces ; `accessibilityReduceMotion`, `accessibilityReduceTransparency` ; focus géré via `@FocusState` et `defaultFocus`.
- Dépendance : le design suppose la liste de modèles dynamique et par conversation (stockée avec la conversation).

### 11.2 QA - scénarios

1. Navigation : cliquer chaque section ; ⌘1 à ⌘4 ; la sélection et le menu coché suivent ; focus sur le titre ; Mails/Notes/Projets affichent l'état « bientôt ».
2. Relancement : changer de section (ex. Notes) + redimensionner + quitter + relancer -> même section, même cadre ; débrancher un écran -> fenêtre recentrée ; taille min respectée.
3. Réglages : ajouter une clé valide -> Valide, 4 derniers caractères seuls ; clé invalide -> Invalide + message ; coupure réseau -> Non vérifiée ; modifier ; supprimer avec annulation puis confirmation ; vérifier que la clé complète n'apparaît nulle part (interface, copier-coller, journaux, arbre d'accessibilité, ressource de la sauvegarde).
4. Chat : créer une conversation, envoyer, observer le streaming, Arrêter, réponse partielle conservée ; changer de modèle par conversation (la conversation A garde son modèle quand on ouvre B) ; supprimer avec confirmation ; recherche avec et sans résultat.
5. Erreurs : couper le réseau en plein flux (05) ; simuler 429 (06) ; simuler 401 (clé refusée) ; Réessayer fonctionne et ne duplique pas le message utilisateur.
6. Double action : double clic sur Envoyer, double Réessayer, ⌘N répété -> une seule action.
7. Accessibilité : VoiceOver (ordre, libellés du tableau 8.1, annonces non verbeuses pendant le streaming) ; accès clavier complet sans souris ; texte à la plus grande taille (écran 15) ; Reduce Motion ; Reduce Transparency ; Increase Contrast ; thèmes clair et sombre ; mesurer les contrastes réels avec l'outil de contraste.
8. Liste réduite : ⌥⌘L et le bouton d'en-tête réduisent/développent la liste (56 pt) ; la conversation sélectionnée reste identifiable ; infobulle du titre complet au survol et au focus ; Rechercher rouvre la liste avec le focus dans le champ ; indicateur de génération/erreur sur la pastille ; relancement -> état conservé ; Reduce Motion ; VoiceOver (libellés du tableau 8.1) ; combinaison avec barre latérale masquée et inspecteur ouvert à 900 pt de large ; 0 et 500 conversations.
9. Données : 0, 1, 500 conversations ; titre de 200 caractères ; réponse de 20 000 caractères ; code très large ; emoji et RTL dans le texte.

## 12. Points ouverts

1. Stockage de la clé si le test échoue au premier ajout : enregistrer avec statut Invalide, ou refuser l'enregistrement (proposé : refuser).
2. Annulation (Undo) pour la suppression de conversation : à décider (proposé : non au lot 1).
3. Renommer une conversation, épingler, dossiers : hors lot 1.
4. Titre automatique de la conversation : règle à définir (début du premier message, ou résumé par le modèle).
5. Modèle par défaut d'une nouvelle conversation : dernier utilisé (proposé) ou réglage global.
6. Source de la liste de modèles (API ou configuration) et fournisseurs sans clé dans le sélecteur.
7. Pastille « Arrêtée » et action « Continuer » après arrêt : non couvertes par une maquette dédiée.
8. Onglet « Général » des Réglages (apparence, comportement) : non spécifié ; la barre d'onglets n'apparaît qu'à partir de 2 onglets.
9. Format des raccourcis ⌃⌘S et ⌥⌘I, ⇧⌘M : à vérifier contre les conflits au moment du développement.
10. Délai de test de connexion (10 s) et seuil d'affichage des squelettes (200 ms) : valeurs de départ à ajuster.
11. Contrastes réels des jetons : non mesurés.
12. Verre : rendu réel (clair, teinté, Reduce Transparency) à valider dans l'app, pas dans HTML (backdrop-filter n'est qu'une approximation).
13. Détail de l'inspecteur au-delà des informations listées (instructions système, paramètres) : non spécifié.
14. Liste des conversations réduite : contenu de la pastille (initiale du titre ou icône du modèle), raccourci ⌥⌘L (conflits à vérifier, voir point 9), largeur de 56 pt (maquette : écran 22) : valeurs de départ à valider.

## 13. Fichiers

`hub.css` (jetons et composants), `hub.js` (maquette : thème et échelle), `index.html`, `01` à `15` et `22-chat-liste-reduite.html` (liste des conversations réduite, voir index), `SPEC.md`.
