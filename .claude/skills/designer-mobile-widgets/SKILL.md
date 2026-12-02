---
name: designing-mobile-widgets
description: Designs mobile widgets for iOS (WidgetKit, Lock Screen accessories, Live Activities) and Android (Glance app widgets, Material You)—deciding whether a widget is justified, choosing sizes and content hierarchy, deep links, data freshness and refresh limits, all states (placeholder, empty, offline, error, signed-out, sensitive data), accessibility, and a testable Dev/QA spec. Use when deciding on, designing, specifying or reviewing a Home Screen or Lock Screen widget, a Live Activity alternative, or the cross-platform adaptation of a widget.
---

# Designing Mobile Widgets

## Objectif principal
Concevoir (sans coder) des widgets mobiles iOS et Android utiles, lisibles et fiables : décider d'abord si un widget se justifie, puis spécifier tailles, hiérarchie du contenu, deep links, fraîcheur des données, états, accessibilité et critères d'acceptation, en respectant les conventions de chaque plateforme (HIG sur iOS, Material 3 sur Android) plutôt qu'en copiant l'une sur l'autre.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De décider si une fonctionnalité mérite un widget, une Live Activity (iOS) ou une notification.
- De concevoir ou spécifier un widget d'écran d'accueil, un widget d'écran verrouillé (accessoires iOS) ou un widget Android redimensionnable.
- D'adapter un même widget à iOS et Android, ou d'auditer un widget existant (hiérarchie, états, fraîcheur, accessibilité, confidentialité).
- De produire la spécification de passation Dev/QA d'un widget (tailles x états, deep links, règles de rafraîchissement).
- D'utiliser `/mobile-widgets` ou de demander « widget iOS / widget Android / widget écran verrouillé / Live Activity / spec widget... ».

## Données d'entrée
- **Obligatoire :** La fonctionnalité ou l'information que le widget pourrait porter, et l'objectif de l'utilisateur à l'instant où il regarde son écran d'accueil ou verrouillé.
- **Optionnel (à utiliser directement si fourni) :** Plateformes visées (iOS, Android, les deux) et versions minimales, source et fréquence de changement de la donnée, sensibilité de la donnée, besoin de configuration par l'utilisateur, charte et jetons de design, écran de l'app à ouvrir au tap.

## Instructions de fonctionnement
- **Décider si un widget se justifie (étape bloquante) :**
  - Un widget se justifie si la valeur est perçue **en un coup d'œil**, sans ouvrir l'app, et si la donnée change assez pour mériter d'être consultée souvent. Il est **informatif d'abord** ; une action n'est admise que si elle est simple, à un seul tap, sans saisie complexe (sinon, deep link vers l'app).
  - **Ne pas faire de widget** si : la valeur exige une saisie, un formulaire ou une navigation ; la donnée change rarement ; elle est trop sensible pour un écran visible sans déverrouillage et sans repli sobre ; ou le widget dupliquerait simplement l'écran d'accueil de l'app. Le dire clairement et proposer l'alternative.
  - **Widget vs Live Activity (iOS) vs notification :** widget = information de fond, consultée à la demande, durable ; Live Activity = suivi d'un événement borné dans le temps (commande, trajet, match) avec mise à jour en direct, limites de durée et de taille à lire dans `developer-swift-lib-widgetkit` ; notification = événement ponctuel à signaler (voir `developer-android-lib-notifications` côté Android). Sur Android, il n'existe pas d'équivalent direct de la Live Activity : ne pas la transposer, choisir widget ou notification (à vérifier si une notification persistante suffit).
- **Familles et tailles :**
  - **iOS :** `systemSmall`, `systemMedium`, `systemLarge` pour l'écran d'accueil ; accessoires d'écran verrouillé `accessoryCircular`, `accessoryRectangular`, `accessoryInline` (`systemExtraLarge` existe aussi, surtout sur iPad ; périmètre à confirmer). Ne proposer que les familles qui ont un sens pour le contenu ; chaque famille est une composition distincte, pas une mise à l'échelle. Dimensions exactes en points : **à vérifier** (dépendent de l'appareil, HIG).
  - **Android :** widget **redimensionnable** posé sur une **grille** de cellules ; spécifier une taille minimale et une taille cible en cellules, et plusieurs compositions selon la taille (mode responsive de Glance recommandé par `developer-android-lib-glance`). Dimensions en dp et nombre de cellules : **à vérifier** (dépendent du lanceur et de l'appareil).
  - **Couleurs :** iOS : fond via le conteneur de widget, prise en compte des modes de rendu `fullColor`, `accented`, `vibrant` (contraste à valider dans chacun, notamment sur écran verrouillé) ; Android : thème **Material You / couleurs dynamiques** (`GlanceTheme`), sans supposer que les couleurs de marque s'appliquent ; prévoir clair et sombre.
  - **Adaptation inter-plateformes :** partager l'intention, les données et le deep link ; adapter composition, typographie, coins, densité et interactions à la plateforme (HIG vs Material 3). Ne pas reproduire un widget iOS pixel pour pixel sur Android, ni l'inverse. Renvoyer aux skills `designer-ios-design` et `designer-android-design` pour les conventions d'écran.
- **Hiérarchie du contenu :**
  - **Une seule information principale**, la plus grande et la plus contrastée ; au plus quelques informations secondaires, réduites à mesure que la taille diminue. Le petit format ne contient pas « tout en plus petit » : il contient **moins**.
  - **Zone de tap claire :** soit tout le widget mène à un même écran, soit des zones distinctes mènent à des écrans distincts (nettement séparées, cibles tactiles suffisantes). Chaque zone a un **deep link vers l'écran exact** de l'app (jamais l'écran d'accueil par défaut si un écran précis existe), avec repli défini si la ressource n'existe plus.
  - **Aucune saisie complexe** dans le widget (pas de champ texte, pas de formulaire, pas de parcours multi-étapes).
- **Fraîcheur des données et limites :**
  - Le widget **affiche le cache local** ; le **serveur reste la source de vérité**. **Aucune règle métier** dans le widget (calculs, éligibilité, tarifs : valeurs déjà calculées côté serveur). Voir `developer-front-cache`.
  - **iOS :** le rafraîchissement est budgété par le système (d'après `developer-swift-lib-widgetkit` : budget quotidien par widget, de l'ordre de quelques dizaines de rechargements par 24 h pour un widget très consulté, entrées espacées d'au moins quelques minutes ; chiffres de la documentation Apple, **à revérifier** avant de les figer dans une spec). Concevoir pour un contenu qui reste juste entre deux rechargements (dates relatives, compteurs dynamiques : détail à vérifier) et ne jamais promettre le temps réel.
  - **Android :** fréquence minimale contrainte (d'après `developer-android-lib-glance` : `updatePeriodMillis` de l'ordre de 30 min au plus fréquent, 15 min minimum via WorkManager, une fois par heure recommandé ; **à vérifier** selon l'OS et l'économie d'énergie). Ne pas concevoir pour une mise à jour à la minute.
  - **Heure de dernière mise à jour :** l'afficher si une donnée périmée peut induire en erreur (ex. valeur qui évolue vite) ; l'omettre si elle encombre un petit format et n'apporte rien. Décision à justifier par widget.
- **États à spécifier (pour chaque taille) :**
  - **Placeholder / chargement :** silhouette neutre, sans fausse valeur trompeuse ; utilisé aussi dans la galerie / le sélecteur de widgets.
  - **Vide :** pas de donnée à afficher (aucun élément) ; message court et tap vers l'app pour agir.
  - **Hors ligne / données périmées :** dernière valeur connue **avec indication de fraîcheur** ; jamais de valeur affichée comme à jour quand elle ne l'est pas.
  - **Erreur :** message sobre et tap pour ouvrir l'app ; pas de détail technique ; conserver la dernière valeur valide si elle existe.
  - **Non connecté :** invitation à se connecter (tap vers l'écran de connexion) ; aucune donnée personnelle affichée.
  - **Donnée sensible :** décider ce qui est visible sans déverrouillage (écran verrouillé iOS, écran d'accueil Android visible sans ouvrir l'app) ; proposer un affichage masqué ou générique par défaut pour les données sensibles, avec option utilisateur si pertinent ; la mécanique exacte de masquage est **à vérifier** auprès des skills bibliothèque et de `security-mobile-audit`.
- **Accessibilité (intégrée dès la conception, voir `designer-mobile-accessibility`) :**
  - **Taille de texte :** typographie adaptative (Dynamic Type sur iOS, `sp` et échelle de police sur Android) ; définir le comportement à très grande taille (réduire le contenu secondaire, tronquer proprement, basculer sur une composition plus simple) plutôt que de laisser déborder.
  - **Contraste :** suffisant en clair, en sombre et dans les modes de rendu teintés iOS ; ne jamais coder un statut par la couleur seule.
  - **Lecteurs d'écran :** VoiceOver et TalkBack lisent le widget comme un tout cohérent (valeur principale, libellé, fraîcheur, action), avec libellé localisé sur chaque image ou icône et rôle d'action explicite ; ordre de lecture défini.
  - **Zones tactiles :** cibles suffisantes et espacées (tailles exactes : **à vérifier** selon HIG et Material 3, voir `designer-mobile-touch-ergonomics`).
  - **Reduce Motion :** pas d'animation décorative ; transitions réduites à des fondus ou supprimées.
  - **Textes localisés :** tous les textes (contenu, nom, description de galerie / sélecteur) externalisés ; prévoir l'allongement des traductions (le français est souvent plus long).
- **Bibliothèques :** `developer-swift-lib-widgetkit` (WidgetKit, ActivityKit : familles, timelines, budget, Live Activity) et `developer-android-lib-glance` (Glance : tailles responsives, actions, mise à jour). Cette skill ne les remplace pas : elle fixe le **quoi** et le **pourquoi** ; elles fixent le **comment**.

## Déroulé
1. **Qualifier le besoin :** objectif utilisateur, donnée, fréquence de changement, sensibilité, plateformes.
2. **Décider :** widget, Live Activity (iOS), notification ou rien ; formuler la justification en une phrase. Si la réponse est « pas de widget », s'arrêter et recommander l'alternative.
3. **Choisir les familles et tailles** par plateforme, en justifiant chaque taille retenue (et celles écartées).
4. **Définir la hiérarchie par taille :** information principale, secondaires, zones de tap et deep links.
5. **Définir la fraîcheur :** source (cache local), cadence souhaitée vs limites plateforme, affichage de l'heure de mise à jour.
6. **Spécifier les états** pour chaque taille (tableau tailles x états) et les règles de confidentialité.
7. **Spécifier l'accessibilité** et les textes localisés.
8. **Rédiger les critères d'acceptation testables** et les points à vérifier, puis conclure brièvement.

## Format de sortie
Toujours structurer la réponse en 6 sections :
1. **Décision & Justification** : widget / Live Activity / notification / aucun, avec la valeur « en un coup d'œil » et l'alternative si refus.
2. **Plateformes, Familles & Tailles** : tailles retenues par plateforme, adaptations HIG / Material 3, couleurs (modes de rendu iOS, couleurs dynamiques Android).
3. **Contenu par Taille & Deep Links** : tableau taille, information principale, informations secondaires, zone(s) de tap, deep link cible, repli.
4. **Données, Fraîcheur & Rafraîchissement** : source (cache local), règles de rafraîchissement et limites plateforme, heure de dernière mise à jour, absence de règle métier.
5. **États, Confidentialité & Accessibilité** : tableau tailles x états (placeholder, vide, hors ligne / périmé, erreur, non connecté, donnée sensible) et règles d'accessibilité et de localisation.
6. **Passation Dev/QA** : critères d'acceptation testables (format Étant donné / Quand / Alors), points « à vérifier », hypothèses (3 à 5 puces), renvois vers `developer-swift-lib-widgetkit`, `developer-android-lib-glance`, `designer-developer-qa`.

## Règles de qualité
- **Ne jamais inventer de chiffres** (budgets de rafraîchissement, tailles en points ou dp, nombre de cellules, durées). Reprendre uniquement ce que confirment `developer-swift-lib-widgetkit`, `developer-android-lib-glance` ou la documentation officielle, et marquer **« à vérifier »** tout le reste.
- Une information principale par widget et par taille ; moins de contenu quand la taille diminue.
- Chaque zone de tap a un deep link précis et un repli défini.
- Aucune règle métier ni saisie complexe dans le widget ; le cache local est affiché, le serveur reste la source de vérité.
- Tous les états sont spécifiés pour chaque taille retenue, y compris donnée sensible et non connecté.
- Les critères d'acceptation sont observables et testables (jamais « le widget est fluide »).
- Une proposition principale par défaut ; ne pas multiplier les variantes.
- Ne rien inventer sur le produit ou la marque ; déclarer les hypothèses.

## Gestion des exceptions
- **Le widget n'apporte pas de valeur en un coup d'œil :** recommander explicitement de ne pas en faire, expliquer pourquoi, proposer l'alternative (notification, raccourci, Live Activity sur iOS, meilleur écran d'accueil dans l'app).
- **Donnée très sensible :** par défaut, widget générique sans valeur (« Ouvrir l'application ») ou masqué ; documenter l'arbitrage et le faire valider par la sécurité (`security-mobile-audit`).
- **Donnée très volatile (quasi temps réel) :** ne pas promettre le temps réel ; réorienter vers Live Activity (iOS) ou notification, ou réduire l'ambition et afficher l'heure de mise à jour.
- **Une seule plateforme demandée :** livrer pour cette plateforme et signaler en hypothèse ce qui devrait être adapté sur l'autre.
- **Chiffre de plateforme non confirmé :** l'écrire « à vérifier » dans la spec et dans la liste finale, sans l'estimer.
- **Comportement non vérifiable sans appareil :** préciser les contrôles à exécuter (appareil réel, taille de police maximale, mode sombre, écran verrouillé, mode avion), sans inventer de résultat.

## Exemples pratiques
- `/mobile-widgets Un widget est-il pertinent pour afficher le prochain rendez-vous de l'utilisateur ? Si oui, spécifie-le pour iOS et Android.`
- `Spécifie un widget de suivi de commande : widget d'accueil, Live Activity iOS ou notification, états, deep link vers le détail de la commande et confidentialité sur écran verrouillé.`
- `Audite ce widget iOS et Android affichant un solde : hiérarchie, données périmées hors ligne, donnée sensible, accessibilité à grande taille de police, et livre le tableau tailles x états pour Dev/QA.`

## Sources
- Skills du dépôt : `developer-swift-lib-widgetkit` (familles, timelines, budget de rechargement, Live Activity, confidentialité), `developer-android-lib-glance` (tailles responsives, fréquences de mise à jour, actions, accessibilité), `designer-mobile-accessibility`, `designer-mobile-ux-flow`, `designer-developer-qa`, `designer-ios-design`, `designer-android-design`, `designer-mobile-touch-ergonomics`.
- Documentation officielle de référence à consulter pour tout chiffre : Apple Human Interface Guidelines (Widgets) et documentation WidgetKit ; Android Developers (app widgets, Glance) et Material Design 3. Aucune valeur numérique de cette skill n'est issue d'une source non confirmée ; les autres sont marquées « à vérifier ».
