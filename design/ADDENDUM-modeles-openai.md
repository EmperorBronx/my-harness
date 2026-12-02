# Luina Harness - Addendum au lot 1 : fournisseur OpenAI et modèles ajoutés manuellement

Statut : proposition de conception, complète `SPEC.md` sans le modifier. Là où cet addendum contredit la SPEC, c'est signalé en section 1 et il prévaut pour ce périmètre. Maquettes : `16` à `21` (ouvrir `index-addendum.html`), styles complémentaires `hub-modeles.css` (à charger après `hub.css`). Les identifiants et noms de modèles dans les maquettes (« claude-exemple-sonnet », « gpt-exemple-1 », « ft-exemple-perso »…) sont fictifs : l'interface ne fige aucun nom réel.

Besoin : « permettre l'ajout de modèle et de clés API Claude, Gemini et OpenAI ».

## 1. Hypothèses, décisions de cadrage et écarts avec la SPEC

Décisions reçues (appliquées telles quelles) :

1. OpenAI est un 3e fournisseur à part entière dans Réglages > Comptes IA, avec le même parcours que les deux autres.
2. L'utilisateur ajoute un modèle à la main par fournisseur (identifiant exact, nom d'affichage facultatif, fournisseur choisi dans une liste), puis le modifie, le masque, le supprime. Il s'ajoute à la liste récupérée auprès du fournisseur et apparaît dans le sélecteur du Chat, marqué « Ajouté manuellement ».
3. Identifiant vide ou en doublon : refusé avec message clair. Identifiant inconnu du fournisseur : non bloqué à la saisie, signalé au premier envoi par l'erreur du fournisseur.
4. Fournisseur sans clé : masqué du sélecteur. Ajout futur d'autres fournisseurs sans refonte.

Hypothèses que j'ajoute (à valider) :

| # | Hypothèse | Pourquoi |
|---|---|---|
| H1 | « Enregistrement refusé si le test échoue » s'applique au premier ajout ; le remplacement d'une clé existante garde la règle de la SPEC (l'ancienne clé est conservée). Premier ajout hors ligne : la clé n'est pas enregistrée (message « Impossible de tester… »). | Cohérence avec la décision 1 ; clôt le point ouvert 1 de la SPEC (« refuser »). |
| H2 | Si le test de clé réussit mais que la liste des modèles échoue, la clé est quand même enregistrée (statut Valide) et la liste affiche « Liste indisponible ». | La validité de la clé et la disponibilité de la liste sont deux faits distincts. |
| H3 | La dernière liste récupérée est conservée localement et réaffichée avec sa date quand l'actualisation échoue. | Évite une liste vide hors ligne. |
| H4 | Masquer s'applique à tous les modèles (récupérés ou manuels) ; modifier et supprimer seulement aux modèles manuels. | La liste récupérée appartient au fournisseur. |
| H5 | Le fournisseur d'un modèle manuel n'est pas modifiable en édition (supprimer puis recréer). | Évite des cas de doublon et de clé croisés. |
| H6 | Un modèle manuel peut être ajouté à un fournisseur sans clé ; il reste hors sélecteur tant qu'aucune clé n'existe. | Permet de préparer la configuration. |
| H7 | Doublon = même fournisseur, même identifiant après suppression des espaces en bordure, sans tenir compte de la casse. Un identifiant contenant un espace est refusé ; limite 200 caractères ; nom d'affichage 60 caractères. | Valeurs de départ, à ajuster. |
| H8 | Les modèles manuels et leurs réglages (masqué, nom) sont stockés en local avec la configuration ; seule la clé va au Trousseau. Un identifiant de modèle n'est pas un secret. | Cohérence avec la SPEC (hypothèse 3). |
| H9 | Une conversation garde l'identifiant de modèle choisi (et son fournisseur) ; masquer ou supprimer un modèle ne la modifie pas. | SPEC 11.1 : modèle par conversation. |

Écarts avec la SPEC (à répercuter par le développeur) :

| SPEC | Addendum |
|---|---|
| §4 `ModelPicker` : fournisseur sans clé = entrées grisées + action « Ajouter une clé… » | Fournisseur sans clé = groupe masqué ; l'accès se fait par l'entrée de pied « Ajouter une clé d'API… » (décision 4). |
| §2 et §6 : « Anthropic, Google Gemini, [futurs] » | Anthropic, Google Gemini, OpenAI, [futurs]. Ordre d'ajout. |
| §4 `ProviderCard` | Ajout d'une section « Modèles » et d'un état de saisie « Ajout en cours » (premier ajout). |
| §7 : chaque action a menu et raccourci | « Ajouter un modèle… » a un menu mais pas de raccourci (voir 6 et point ouvert P5). |
| §6 : liste de modèles « dynamique » | Précisée en 4 (fusion, cache, tri, doublons). |

## 2. Architecture d'information et parcours

```
Réglages > Comptes IA
└─ Bouton d'en-tête « Ajouter un modèle… » (choix du fournisseur dans la feuille)
└─ Bloc fournisseur (Anthropic | Google Gemini | OpenAI | [futurs])
   ├─ En-tête : logo, nom, badge d'état
   ├─ Clé d'API : non configurée / saisie / test / valide / invalide / non vérifiée
   └─ Modèles (section repliable)
      ├─ Résumé + « Actualiser la liste » + « Ajouter un modèle… » (fournisseur présélectionné)
      └─ Lignes : nom, identifiant, étiquettes, interrupteur « Afficher dans le sélecteur », menu « … » (modèles manuels)
Chat > en-tête de conversation > sélecteur de modèle
└─ Groupes par fournisseur avec clé ; pied : « Gérer les modèles… », « Ajouter une clé d'API… »
```

Parcours :

- **P-A. Ajouter la clé OpenAI** : Réglages (⌘,) > bloc OpenAI > « Ajouter une clé… » > saisie masquée > « Enregistrer et tester » > test (10 s max) > valide : clé au Trousseau, 4 derniers caractères, liste récupérée (écran 17C) ; refusée : rien d'enregistré, message sous le champ (17D). Écrans 16, 17.
- **P-B. Ajouter un modèle** : « Ajouter un modèle… » (en-tête ou bloc) > feuille (19A) > « Ajouter » > validation > succès : feuille fermée, ligne focalisée, annonce. Erreurs vide (19B) et doublon (19C) : la feuille reste ouverte.
- **P-C. Modifier** : menu « … » > « Modifier le modèle… » (ou ↩ sur la ligne) > feuille 19D > « Enregistrer ».
- **P-D. Masquer / afficher** : interrupteur de la ligne ; effet immédiat dans le sélecteur ; aucune confirmation (réversible).
- **P-E. Supprimer** (manuels) : menu « … » > « Supprimer le modèle… » (ou ⌘⌫) > alerte (18C), défaut Annuler.
- **P-F. Utiliser** : Chat > sélecteur (⇧⌘M) > choix d'un modèle, manuel ou non (20).
- **P-G. Modèle inconnu** : premier envoi > erreur du fournisseur > bandeau (21) > « Choisir un autre modèle… », « Modifier ce modèle… » ou « Réessayer ».
- **P-H. Fournisseur sans clé** : absent du sélecteur ; « Ajouter une clé d'API… » en pied du menu ouvre Réglages > Comptes IA.

## 3. Modèle de présentation (champs, pas du code)

**Descripteur de fournisseur** (déclaré une fois ; Anthropic, Gemini et OpenAI sont trois instances, un futur fournisseur est une quatrième) :

| Champ | Usage |
|---|---|
| Identifiant interne, nom affiché, lettre ou logo | Bloc, groupes du sélecteur, annonces |
| URL d'aide pour obtenir une clé | Bouton « Où trouver ma clé ? » |
| Indice de format de clé (ex. préfixe) | Aide sous le champ ; jamais bloquant |
| Requête de test de connexion | Parcours clé (minimale, sans coût significatif) |
| Requête de liste des modèles | Section Modèles ; absente = fournisseur à liste manuelle seulement |
| Règles d'identifiant de modèle (longueur, caractères) | Validation de la feuille |
| Traduction des erreurs (401/403, 404 modèle, 429, réseau) | Messages « Clé refusée par {fournisseur} », « Modèle introuvable chez {fournisseur} » |

**Entrée de modèle** : fournisseur, identifiant (clé d'unicité avec le fournisseur), nom d'affichage, origine (récupérée ou manuelle), masquée (booléen), « rejeté au dernier envoi » (booléen, effacé au premier envoi réussi ou à la modification de l'identifiant), date d'ajout.

**Entrée de conversation** : fournisseur + identifiant du modèle (indépendants de l'existence actuelle de l'entrée).

## 4. Règles de liste

- **Fusion** : liste du fournisseur + modèles manuels. Même identifiant des deux côtés (le fournisseur publie plus tard un modèle déjà ajouté à la main) : une seule ligne, l'étiquette « Ajouté manuellement » disparaît, le nom d'affichage choisi par l'utilisateur et l'état masqué sont conservés (point ouvert P3).
- **Ordre** : modèles du fournisseur dans l'ordre reçu, puis modèles manuels par date d'ajout. Même ordre dans les Réglages et le sélecteur.
- **Nom affiché** : nom d'affichage si renseigné, sinon nom fourni par le fournisseur, sinon identifiant. Deux modèles du même fournisseur au même nom affiché : l'identifiant est montré sous chacun dans le sélecteur (20D).
- **Cache et actualisation** : liste récupérée à l'ajout de la clé, à l'ouverture de la fenêtre Réglages si elle date de plus de 24 h (hypothèse) et sur « Actualiser la liste ». Échec : liste précédente conservée avec date et cause (18B). Aucune actualisation ne supprime un modèle manuel.
- **Clé supprimée** : liste récupérée vidée, modèles manuels conservés, étiquette « Non proposé dans le Chat : aucune clé ».
- **Liste longue** : champ « Filtrer les modèles » à partir de 8 lignes ; liste paresseuse ; aucune pagination visible.
- **Modèle de conversation masqué ou supprimé** : reste sélectionné et utilisable ; affiché et coché en tête du sélecteur (20B).

## 5. Composants et états

| Composant | États et variantes | Notes |
|---|---|---|
| `ProviderCard` (étendue) | non configurée, **ajout en cours** (nouveau), modification en cours, test en cours, valide, invalide, non vérifiée ; section Modèles repliée/dépliée | Trois instances ; générée depuis la liste. Maquettes 16, 17. |
| `ModelsSection` | repliée (résumé), dépliée, chargement de liste (squelettes, seulement au-delà de 200 ms), liste à jour, non actualisée (avertissement), indisponible (erreur), vide | Résumé toujours visible : « 4 modèles dont 1 ajouté manuellement, 1 masqué ». 18. |
| `ModelRow` | récupéré, manuel, masqué, rejeté au dernier envoi, hors sélecteur (sans clé), menu ouvert, focus | Interrupteur sur toutes les lignes ; menu « … » sur les manuelles seulement ; zone réservée pour l'alignement. |
| `Switch` « Afficher dans le sélecteur » | activé, désactivé, désactivé (inactif) | Texte « Masqué » porté par l'étiquette, pas par la couleur seule. |
| `ModelForm` (feuille) | ajout, ajout avec fournisseur présélectionné, erreur vide, erreur doublon, erreur espace/longueur, modification | 19. Bouton principal toujours actif. |
| `ModelPicker` (révisé) | fermé, ouvert, entrée cochée, entrée manuelle, entrée masquée de la conversation, aucun fournisseur avec clé, désactivé pendant la génération | 20. |
| `ErrorBanner` variante « modèle inconnu » | avec ou sans « Modifier ce modèle… », détail fermé/ouvert | 21. |
| `ConfirmAlert` (étendue) | suppression de modèle | Titre : « Supprimer le modèle « {nom} » ? » ; défaut Annuler. |

### 5.1 Feuille « Ajouter un modèle »

- Champs : Fournisseur (menu local ; fournisseurs sans clé listés avec « aucune clé »), Identifiant du modèle (obligatoire, police à chasse fixe), Nom d'affichage (facultatif).
- Boutons : Annuler (Échap), Ajouter / Enregistrer (↩, teinté).
- Validation à la soumission, puis en continu après la première erreur. Messages (texte + icône) :

| Cas | Message |
|---|---|
| Identifiant vide | « Saisissez l'identifiant du modèle. » |
| Contient un espace | « L'identifiant ne doit pas contenir d'espace. » |
| Plus de 200 caractères | « L'identifiant est trop long. » |
| Doublon (liste du fournisseur) | « Ce modèle existe déjà dans la liste d'{OpenAI}. Saisissez un autre identifiant. » (article à adapter : « de Google », « d'Anthropic ») |
| Doublon (ajout manuel) | « Vous avez déjà ajouté ce modèle chez {fournisseur}. » |
| Doublon masqué | « Ce modèle existe déjà mais il est masqué. Affichez-le depuis la liste. » |
| Fournisseur sans clé | Information (pas une erreur) : « Ce modèle n'apparaîtra dans le Chat qu'après l'ajout d'une clé. » |

- Identifiant inconnu du fournisseur : **aucune vérification en amont** (décision 3). Pas de test d'existence à la saisie.
- Succès : feuille fermée, ligne focalisée, annonce « Modèle {nom} ajouté à {fournisseur} ».

### 5.2 Messages de clé (OpenAI, mêmes modèles que la SPEC §6)

- Valide : « Connexion réussie. Testée aujourd'hui à HH:MM. {N} modèles récupérés. »
- Refusée au premier ajout : « Clé refusée par OpenAI. Elle n'a pas été enregistrée. Vérifiez que la clé est complète et qu'elle n'a pas été révoquée, puis corrigez-la. »
- Refusée sur clé existante : « Clé refusée par OpenAI. Vérifiez que la clé est complète et qu'elle n'a pas été révoquée, puis modifiez la clé. »
- Réseau, délai, limite atteinte : formulations de la SPEC avec le nom du fournisseur.
- Aide du champ : « Collez la clé complète ; elle commence en général par « sk- ». Une clé d'API OpenAI est distincte d'un abonnement ChatGPT. » (le préfixe est une aide, jamais une règle de blocage).

### 5.3 Erreur « modèle inconnu » (21)

- Titre : « Modèle introuvable chez {fournisseur} ».
- Texte : « {Fournisseur} ne reconnaît pas l'identifiant « {id} », ou votre clé n'y a pas accès. Vérifiez son orthographe dans la documentation de {fournisseur}, ou choisissez un autre modèle. Votre message est conservé. »
- Actions : « Choisir un autre modèle… » (principal), « Modifier ce modèle… » (modèles manuels seulement), « Réessayer ».
- Le message de l'utilisateur reste dans le fil, avec « Non traité par {fournisseur} ». Détail fournisseur dans un bloc replié, sans clé ni en-tête.
- Effet secondaire : étiquette « Rejeté par {fournisseur} au dernier envoi » sur la ligne de Réglages. Aucun masquage ni suppression automatique.
- Je ne suppose pas que l'API distingue « inexistant » et « non autorisé » : d'où la double formulation.

## 6. Menus et raccourcis (ajouts)

| Action | Raccourci | Menu / accès |
|---|---|---|
| Ouvrir le sélecteur de modèle | ⇧⌘M (existant) | Conversation > Changer de modèle |
| Ajouter un modèle… | aucun (P5) | Luina Harness > Réglages > bouton ; menu Fichier > Ajouter un modèle… |
| Modifier le modèle (ligne focalisée) | ↩ | Menu « … » |
| Supprimer le modèle (ligne focalisée) | ⌘⌫ | Menu « … » |
| Afficher / masquer le modèle | Espace sur l'interrupteur | Interrupteur, menu rotor |
| Valider / annuler la feuille | ↩ / Échap | Boutons |

Chaque nouvelle action reste atteignable par menu ou bouton et par le clavier. Pas d'⌘H pour « Masquer » (réservé au système). Les raccourcis sans modificateur (↩, Espace) n'agissent que sur la ligne ou l'interrupteur focalisés, jamais dans un champ de texte.

## 7. Accessibilité

### 7.1 Libellés VoiceOver (s'ajoutent au tableau 8.1 de la SPEC)

| Élément | Libellé (nom accessible) | Rôle / état / valeur | Notes |
|---|---|---|---|
| Bloc OpenAI | « OpenAI » | Région | Comme les autres blocs |
| Statut | « Statut : Valide / Invalide / Non configurée / Ajout en cours » | Texte | Icône masquée |
| Bouton clé | « Ajouter une clé, OpenAI », « Tester la connexion, OpenAI », « Modifier la clé, OpenAI », « Supprimer la clé, OpenAI » | Bouton | Même schéma que SPEC |
| Champ clé | « Clé d'API » | Champ sécurisé | Aide en description ; erreur ajoutée à la description et annoncée |
| Aide de clé | « Où trouver ma clé OpenAI ? » | Bouton | Indice : « Ouvre la page d'aide dans le navigateur » |
| Bouton d'en-tête | « Ajouter un modèle manuellement » | Bouton | |
| Bouton de bloc | « Ajouter un modèle, OpenAI » | Bouton | |
| Section Modèles | « Modèles, OpenAI. 4 modèles dont 1 ajouté manuellement, 1 masqué » | Bouton de déploiement, déplié/replié | |
| Liste | « Modèles OpenAI » | Liste | |
| Ligne | « {nom}, {identifiant si différent}, ajouté manuellement, masqué, rejeté au dernier envoi » | Conteneur (groupe) ; ses contrôles restent atteignables | Les segments absents sont omis |
| Interrupteur | « Afficher dans le sélecteur, {nom} » | Interrupteur, valeur activé/désactivé | Annonce « {nom} masqué » / « affiché » |
| Menu de ligne | « Actions pour {nom} » | Bouton menu | Mêmes actions via le rotor Actions |
| Actualiser | « Actualiser la liste, {fournisseur} » | Bouton | Annonce « Liste actualisée, N modèles » ou l'erreur |
| Feuille | « Ajouter un modèle » / « Modifier le modèle » | Dialogue modal | Focus initial : identifiant (fournisseur présélectionné) ou fournisseur |
| Champs | « Fournisseur », « Identifiant du modèle, obligatoire », « Nom d'affichage, facultatif » | Menu local / champs | Erreur : « invalide » + message |
| Alerte de suppression | « Supprimer le modèle « {nom} » ? » + texte | Alerte modale | Défaut Annuler |
| Entrée du sélecteur | « {nom}, {fournisseur}, ajouté manuellement » | Élément de menu à coche, sélectionné | Étiquette visuelle masquée au lecteur |
| Groupe du sélecteur | « {Fournisseur} » | Groupe | |
| Pied du sélecteur | « Gérer les modèles », « Ajouter une clé d'API » | Éléments de menu | |
| Bandeau modèle inconnu | « Modèle introuvable chez OpenAI. {texte} » | Alerte | Annoncé à l'apparition |

Annonces ponctuelles ajoutées : « OpenAI : connexion réussie, 14 modèles » ; « OpenAI : clé refusée, non enregistrée » ; « Modèle {nom} ajouté à {fournisseur} » ; « Modèle {nom} modifié » ; « Modèle {nom} masqué / affiché » ; « Modèle {nom} supprimé » ; « Liste actualisée » ; « Liste non actualisée, hors ligne ».

### 7.2 Clavier et focus

- Réglages : Tab parcourt blocs puis, dans un bloc, clé, section Modèles (bouton, Actualiser, Ajouter), lignes. Dans la liste, flèches haut/bas changent de ligne ; Tab passe de l'interrupteur au menu « … » puis à la ligne suivante.
- Feuille : ordre Fournisseur, Identifiant, Nom, Annuler, Ajouter ; piège de focus à l'intérieur ; à la fermeture, le focus retourne au déclencheur (ou à la nouvelle ligne en cas de succès).
- Suppression : focus sur la ligne suivante, sinon précédente, sinon « Ajouter un modèle… ».
- Sélecteur : flèches, frappe, ↩, Échap ; focus rendu au bouton.
- Anneau de focus système visible partout, y compris sur les lignes (anneau intérieur) et les interrupteurs.

### 7.3 Contraste, couleur, texte, mouvement, transparence, thèmes

- Aucun statut par la couleur seule : étiquettes « Ajouté manuellement », « Masqué », « Rejeté… » = texte + icône + teinte ; erreurs de champ = texte + icône + contour épaissi ; interrupteur : position de la poignée + état lu.
- Contrastes : mêmes jetons que la SPEC ; la poignée de l'interrupteur et les contours (≥ 3:1) sont à mesurer (point QA) ; je n'ai pas calculé de ratios.
- Texte agrandi (tester jusqu'à ×1,5 dans les maquettes avec `?scale=1.5`, puis plus grandes tailles Accessibilité dans l'app) : lignes de modèle à retour automatique (nom, identifiant, étiquettes, contrôles passent à la ligne), identifiants longs coupés en n'importe quel point (`overflow-wrap: anywhere`), boutons de section sous le résumé, feuille qui s'allonge et défile avec pied de boutons visible, aucune hauteur fixe. Le sélecteur ne tronque pas les noms.
- Reduce Motion : spinners en anneau fixe ; poignée de l'interrupteur sans glissement (changement immédiat) ; déploiement de la section en fondu court ou instantané ; apparition de la feuille en fondu.
- Reduce Transparency : menus, sélecteur et feuilles opaques ; aucune information ne dépend du flou. Increase Contrast : séparateurs et contours renforcés, étiquettes avec contour.
- Clair et sombre : uniquement les jetons de `hub.css` ; vérifier en particulier les étiquettes sur fond teinté et la poignée de l'interrupteur dans les deux thèmes.
- Liquid Glass : couche de contenu sans verre (blocs, lignes, étiquettes, interrupteurs, bandeau). Verre natif uniquement via composants système : sélecteur (menu), menu « … », feuille, alerte. Rien n'est posé sur du verre sauf du texte primaire.

## 8. Extensibilité (futurs fournisseurs)

Ajouter un fournisseur = ajouter un descripteur (section 3) : le bloc, la section Modèles, la feuille d'ajout (liste des fournisseurs), les groupes du sélecteur, les messages d'erreur et le pied « Ajouter une clé d'API… » en découlent sans nouvelle maquette. Le bouton « Ajouter un fournisseur… » (désactivé au lot 1) ouvrira la liste des descripteurs disponibles. Aucun libellé ne doit citer « Claude, Gemini, OpenAI » en dur hors des descripteurs.

## 9. Passation

### 9.1 Développeur (SwiftUI)

- Générer les blocs, la liste du menu local de la feuille et les groupes du sélecteur depuis la même liste de descripteurs (une seule source).
- Clés : Trousseau uniquement, une entrée par fournisseur ; ne jamais journaliser la clé, l'en-tête d'autorisation ni le corps des requêtes de test. Modèles manuels : stockage local ; unicité (fournisseur, identifiant normalisé).
- Section Modèles : `DisclosureGroup` ou équivalent avec état persisté par fournisseur ; lignes en `List` ou `LazyVStack` ; `accessibilityElement(children: .contain)` pour garder interrupteur et menu atteignables ; `accessibilityLabel` composé des segments présents ; `accessibilityAction(named:)` pour Modifier et Supprimer.
- Feuille : `.sheet` attachée à la scène Settings ; `@FocusState` pour déplacer le focus sur le champ fautif ; `.textInputAutocapitalization(.never)`, `.autocorrectionDisabled()`, désactiver le remplacement intelligent des tirets ; limite de longueur sur le nom d'affichage.
- Sélecteur : `Menu` avec `Picker`/`Section` par fournisseur, entrées cochées ; le pied est calculé (fournisseurs sans clé > 0). Ne pas ajouter de `glassEffect` aux menus, feuilles et alertes.
- Erreurs : étendre le modèle d'erreur typé avec « modèle inconnu » (par fournisseur, mappé depuis la réponse du fournisseur) ; ne pas déduire ce cas du texte brut s'il existe un code exploitable ; texte brut seulement dans le détail replié, sans secret.
- Annulation : le test de clé, l'actualisation de liste et l'envoi sont des tâches annulables ; empêcher les doubles soumissions (boutons désactivés, une tâche par fournisseur).
- Aucun nom de modèle codé en dur dans l'interface ; les chaînes sont externalisées.

### 9.2 QA - scénarios

1. **Clé OpenAI** : ajout valide (4 derniers caractères seulement, liste récupérée) ; clé refusée au premier ajout (rien dans le Trousseau, champ avec focus, message) ; hors ligne (rien enregistré, message réseau, badge pas « Invalide ») ; délai de 10 s ; annulation du test ; double clic sur « Enregistrer et tester » (une requête) ; modification d'une clé existante (ancienne conservée si échec) ; suppression avec confirmation et annulation. Chercher la clé complète dans l'interface, l'arbre d'accessibilité, le presse-papiers, les journaux, les sauvegardes.
2. **Ajout de modèle** : valide (apparaît dans Réglages et dans le sélecteur avec « Ajouté manuellement ») ; vide ; espaces seuls ; espace interne ; 201 caractères ; doublon exact ; doublon en autre casse ; doublon avec espaces en bordure ; doublon d'un modèle masqué ; même identifiant chez deux fournisseurs (autorisé) ; fournisseur sans clé (absent du sélecteur) ; collage d'un tiret long ou de guillemets typographiques (non remplacés) ; emoji et RTL dans le nom.
3. **Modification et suppression** : modifier le nom ; modifier l'identifiant (conversations existantes inchangées) ; identifiant édité = son propre doublon (accepté) ; supprimer avec Annuler puis confirmation ; supprimer le modèle de la conversation ouverte (reste coché dans le sélecteur).
4. **Masquage** : masquer un modèle récupéré, un modèle manuel ; relancer l'app (persisté) ; masquer le modèle de la conversation courante ; tout masquer chez un fournisseur (son groupe disparaît du sélecteur, la clé reste valide).
5. **Liste** : actualisation réussie ; hors ligne (liste conservée + date) ; clé refusée ; 0, 1, 14 et 200 modèles (filtre à partir de 8) ; identifiant de 200 caractères ; modèle manuel déjà publié par le fournisseur (fusion).
6. **Sélecteur** : fournisseur sans clé masqué ; pied « Ajouter une clé d'API… » présent seulement s'il manque une clé ; aucun fournisseur avec clé (C) ; deux noms identiques ; désactivé pendant la génération ; la conversation A garde son modèle quand on ouvre B.
7. **Modèle inconnu** : envoyer avec un identifiant faux (bandeau, message conservé, étiquette en Réglages) ; « Choisir un autre modèle… » puis réessai réussi (bandeau retiré, étiquette retirée) ; « Modifier ce modèle… » ; modèle du fournisseur (pas d'action Modifier) ; texte brut du détail sans clé ; l'erreur 401 et 429 gardent leurs bandeaux.
8. **Accessibilité** : VoiceOver (libellés du 7.1, annonces non verbeuses) ; clavier seul pour tout le parcours (ajout, édition, masquage, suppression, sélecteur) ; texte maximal ; Reduce Motion ; Reduce Transparency ; Increase Contrast ; clair et sombre ; mesure des contrastes.
9. **Extensibilité** : ajouter un descripteur factice ; les blocs, la feuille et le sélecteur l'intègrent sans modification d'interface.

## 10. Points ouverts

| # | Point | Proposition |
|---|---|---|
| P1 | Test de clé et liste de modèles : quelle requête minimale par fournisseur ? | À choisir par le développeur (coût nul ou négligeable). |
| P2 | Premier ajout hors ligne : refuser l'enregistrement (proposé, H1) ou enregistrer en « Non vérifiée » ? | Refuser, cohérent avec la décision 1. |
| P3 | Fusion modèle manuel / liste récupérée : retirer l'étiquette (proposé) ou la garder ? | Retirer, conserver le nom choisi. |
| P4 | Modifier l'identifiant d'un modèle manuel : les conversations existantes pointent sur l'ancien identifiant (proposé) ou migrent ? | Ne pas migrer ; avertissement dans la feuille. |
| P5 | Raccourci pour « Ajouter un modèle… » : aucun (proposé) ou à choisir parmi les raccourcis libres ? | Menu seulement tant qu'aucun conflit n'est vérifié. |
| P6 | Dates, durée et seuil : actualisation à 24 h, filtre à 8 lignes, limites 200 et 60 caractères. | Valeurs de départ. |
| P7 | Un modèle manuel peut-il avoir des paramètres propres (fenêtre de contexte, capacités) ? | Hors périmètre. |
| P8 | Liste dans une fenêtre dédiée plutôt que dans les blocs si le nombre de fournisseurs grandit ? | À réévaluer à 5 fournisseurs. |
| P9 | Étiquette « Rejeté… au dernier envoi » : utile ou superflue ? | Garder ; coût faible. |
| P10 | Le modèle d'une conversation passe à « inconnu » après un changement côté fournisseur : proposer un remplacement automatique ? | Non ; l'utilisateur choisit. |
| P11 | Confidentialité : l'identifiant d'un modèle affiné peut contenir un nom de projet ; export ou sauvegarde le contiennent. | À signaler dans la documentation, non secret. |
| P12 | Rendu réel du verre et des contrastes (jetons non mesurés) | À valider dans l'app, comme la SPEC (points 11 et 12). |

## 11. Fichiers

`ADDENDUM-modeles-openai.md` (ce document), `hub-modeles.css`, `index-addendum.html`, `16-reglages-trois-fournisseurs.html`, `17-reglages-openai-cle.html`, `18-reglages-liste-modeles.html`, `19-formulaire-ajout-modele.html`, `20-chat-selecteur-modeles.html`, `21-chat-erreur-modele-inconnu.html`. Aucun fichier existant n'est modifié.
