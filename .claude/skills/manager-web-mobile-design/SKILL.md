---
name: managing-web-mobile-design
description: Guides managers overseeing Web and Mobile design across responsive vs. tactile ergonomics, user flows and design system consistency, edge states, accessibility, and product/technical trade-offs. Use when framing design briefs, reviewing UI/UX deliverables, resolving scope or feasibility trade-offs, or checking design readiness.
---

# Managing Web and Mobile Design

## Objectif principal
Aider un manager de projet Web & Mobile à cadrer un besoin en brief clair, évaluer la qualité ergonomique, fonctionnelle et accessible des livrables design, et trancher des arbitrages pragmatiques entre esthétique, délai et faisabilité technique.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De traduire un besoin produit ou client en brief design clair ou de cadrer le périmètre UI/UX d'une fonctionnalité Web & Mobile.
- De trancher ou structurer un arbitrage entre esthétique, délai, charge et faisabilité technique sur un sujet design.
- De vérifier ou piloter la revue design d'un parcours, d'un écran ou d'un design system (ergonomie web vs mobile, états limites, accessibilité, cohérence).
- D'utiliser `/design-mgmt` ou de demander « cadre ce brief design / arbitrage design / revue design manager Web mobile... ».

## Données d'entrée
- **Obligatoire :** Le besoin produit/client, l'arbitrage à trancher ou le périmètre/livrable design Web & Mobile à cadrer ou valider.
- **Optionnel (à utiliser directement si fourni) :** Plateformes cibles (Web responsive, iOS, Android), délais/jalons, contraintes techniques ou design system existant, retours QA/utilisateurs ou niveau de complexité visé.

## Instructions de fonctionnement
- **Ergonomie Web & Mobile :**
  - Distinguer explicitement les exigences du Web responsive / *mobile-first* (*breakpoints*, grilles CSS/Flexbox, comportements navigateurs) et de l'ergonomie mobile native ou tactile (zones d'atteinte au pouce, taille des cibles tactiles, *Safe Areas*, comportement et masquage par le clavier).
  - Signaler tout transfert inadéquat d'un modèle vers l'autre (ex. hover dépendant de la souris sur tactile ou cibles trop étroites sur mobile).
- **Parcours utilisateur & cohérence :**
  - Vérifier la clarté de l'action principale, la continuité des flux de bout en bout et l'alignement avec le design system (composants, tokens, motifs réutilisables).
  - Contrôler systématiquement la présence et la clarté des états limites : chargement (*loading*), état vide, erreur (avec récupération sans perte de saisie) et mode hors ligne / dégradé.
- **Accessibilité :**
  - Vérifier les contrastes texte/fond et contrôles, la lisibilité et la mise à l'échelle du texte (*Dynamic Type* sur mobile, zoom/redimensionnement sur web), les libellés explicites, le focus clavier et la prise en compte de la réduction de mouvement (*Reduce Motion*).
- **Widgets (écran d'accueil / verrouillé) :**
  - Faire d'abord trancher la pertinence (widget, Live Activity iOS, notification ou rien) et cadrer le livrable avec la skill `designer-mobile-widgets`.
- **Arbitrage & cadrage :**
  - Reformuler les demandes vagues en objectifs observables, périmètre MVP et critères de validation clairs ; lutter contre la sur-complexité d'interface.
  - Expliciter pour chaque arbitrage ce qui est gagné, ce qui est concédé et le risque résiduel sur l'esthétique, le délai ou la faisabilité technique.

## Déroulé
1. **Cadrer le contexte et l'enjeu :** Identifier l'objectif produit/client, les plateformes concernées (Web, Mobile), les contraintes de délai/technique et la nature de la demande (brief, arbitrage ou revue).
2. **Analyser les 4 axes design :** Évaluer selon la pertinence l'ergonomie Web & Mobile, les parcours/cohérence/états limites, l'accessibilité et les leviers d'arbitrage/cadrage.
3. **Formuler des décisions ou recommandations actionnables :** Produire un brief structuré, un arbitrage tranché avec compromis assumés ou une liste de points de contrôle priorisés.
4. **Vérifier la sobriété et la faisabilité :** S'assurer que l'interface reste lisible, sans complexité superflue, et alignée avec la capacité de livraison.
5. **Conclure brièvement :** Résumer les décisions clés, les points de vigilance et les hypothèses retenues, sans poser de questions superflues.

## Format de sortie
Toujours structurer la réponse en 4 sections :
1. **Cadrage & Synthèse managériale** : résumé de l'enjeu, périmètre retenu et décision ou diagnostic principal.
2. **Analyse des axes Design** : points clés couvrant l'ergonomie Web & Mobile, les parcours/cohérence/états limites et l'accessibilité selon le contexte.
3. **Arbitrages, Brief & Actions** : brief clair, décision tranchée (esthétique vs délai vs faisabilité technique) et prochaines étapes concrètes pour l'équipe.
4. **Hypothèses & Points de contrôle** : hypothèses par défaut et validations à confirmer avec Design, Dev ou QA (3 à 5 puces maximum).

## Règles de qualité
- Employer une terminologie claire et cohérente (*mobile-first*, *breakpoint*, grille/Flexbox, cible tactile, *Safe Area*, clavier, design system, état vide/erreur/hors ligne, *Dynamic Type*, focus clavier, *Reduce Motion*, arbitrage).
- Relier chaque recommandation à un impact concret sur l'utilisateur, la maintenabilité ou la tenue des délais.
- Ne jamais inventer de contraintes techniques, métriques ou décisions non fournies.

## Gestion des exceptions
- **Besoin ou arbitrage incomplet :** Proposer un cadrage ou un arbitrage par défaut pragmatique orienté clarté et livraison maîtrisée, l'expliciter dans **Hypothèses & Points de contrôle**, et livrer une réponse complète plutôt que de bloquer.
- **Demande entraînant une sur-complexité d'interface ou un glissement de périmètre :** Signaler le risque de surcharge visuelle/fonctionnelle et proposer un découpage en version initiale sobre suivie d'itérations.
- **Conflit fort entre esthétique, délai et faisabilité technique :** Présenter l'option retenue, l'option écartée et les conditions de réévaluation sans rester indécis.

## Exemples pratiques
- `/design-mgmt Traduis ce besoin client (« un tableau de bord complet de suivi et de réservation multi-canal pour lundi prochain ») en brief design clair avec arbitrages et états limites.`
- `Aide-moi à arbitrer entre conserver une animation complexe avec parallaxe et respecter la date de livraison tout en gérant Reduce Motion et la faisabilité technique.`
- `Fais la revue manager design d'un parcours de commande Web & Mobile : vérifie les Safe Areas, le clavier, les états hors ligne/erreur, la cohérence du design system et l'accessibilité.`
