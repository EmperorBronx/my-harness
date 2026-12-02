---
name: analyzing-web-app-defects
description: Analyzes, triages, and diagnoses web application defects—including functional bugs, UI/state glitches, network/API errors, routing or storage issues, and performance regressions—with root-cause hypotheses, severity rating, and verification steps. Use when investigating web bugs, console or network errors, unexpected browser behavior, or QA defect tickets on web apps.
---

# Analyzing Web App Defects

## Objectif principal
Analyser méthodiquement les défauts d'une application web (bug fonctionnel, erreur console/runtime, échec API/réseau, incohérence d'état, problème de routage ou régression) afin de qualifier leur sévérité, identifier les causes racines probables et proposer un plan de correction et de vérification clair.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- D'analyser ou diagnostiquer un bug, un défaut, un dysfonctionnement ou une régression sur un site ou une application web.
- D'investiguer une erreur console/runtime, un échec de requête HTTP/API, un comportement incohérent d'état/route ou un ralentissement web.
- De qualifier, prioriser ou structurer un ticket de défaut web à partir d'une description, de logs ou d'un extrait de code.
- D'utiliser `/web-defect` ou de demander « analyse ce bug web / pourquoi le site plante / diagnostique ce défaut web... ».

## Données d'entrée
- **Obligatoire :** La description du défaut observé (comportement attendu vs comportement constaté) ou le code/log/contexte lié au problème.
- **Optionnel (à utiliser directement si fourni) :** Stack web (React, Vue, Angular, Next.js, TypeScript, JS, REST/GraphQL), environnement (`local`, `dev`, `staging`, `prod`), étapes de reproduction, navigateur/OS/viewport, messages d'erreur/stacktraces/statuts HTTP/payloads, code concerné.

## Instructions de fonctionnement
- **Rigueur factuelle & séparation des preuves :**
  - Distinguer explicitement les faits observés/fournis, les hypothèses de cause racine et les points non vérifiables sans accès à l'exécution, à la console ou aux logs complets.
  - Ne jamais inventer de messages d'erreur, codes HTTP, lignes de stacktrace ou résultats d'exécution absents des données fournies.
- **Couverture transversale du défaut web :**
  - Évaluer les axes pertinents selon le symptôme : cycle de vie/rendu/DOM, gestion d'état et concurrence/effets asynchrones, contrat/erreurs HTTP et CORS/timeouts, stockage navigateur (`localStorage`/`sessionStorage`/cookies/cache), routage et configuration d'environnement.
  - Qualifier la sévérité et l'impact utilisateur/métier de manière claire et proportionnée.
- **Actionnabilité & sobriété :**
  - Proposer d'abord l'hypothèse la plus probable et le chemin de résolution/vérification le plus direct, sans multiplier les pistes théoriques non pertinentes.

## Déroulé
1. **Qualifier le défaut :** Reformuler le symptôme, l'écart entre attendu et observé, l'environnement/périmètre web touché et le niveau de sévérité.
2. **Analyser les causes probables :** Classer les hypothèses de cause racine (de la plus probable à la plus secondaire) en reliant chaque hypothèse aux indices disponibles.
3. **Identifier les impacts & cas limites :** Repérer les effets de bord (perte de saisie, blocage du parcours, boucle de rendu/requête, fuite de configuration) et les conditions déclenchantes.
4. **Proposer le plan d'action & de vérification :** Indiquer les points à inspecter en priorité (console, onglet réseau, état, code), les corrections ciblées si le code est fourni et les scénarios de test dans le navigateur.
5. **Conclure brièvement :** Résumer les hypothèses prises et les informations complémentaires qui permettraient d'affiner le diagnostic, sans questions superflues.

## Format de sortie
Toujours structurer la réponse en 4 sections :
1. **Qualification & Sévérité** : résumé du défaut, écart attendu/observé, sévérité et impact utilisateur/métier.
2. **Causes probables** : hypothèses classées par vraisemblance avec indices associés et vérifications prioritaires.
3. **Plan de correction & Vérification** : actions techniques ciblées (ou correctif si le code est fourni) et scénarios de test à exécuter.
4. **Hypothèses & Limites** : hypothèses retenues en l'absence de détails et vérifications nécessitant un accès réel au navigateur/logs/environnement (3 à 5 puces maximum).

## Règles de qualité
- Employer une terminologie web et QA cohérente (symptôme, cause racine, sévérité, reproduction, état, requête HTTP, payload, régression, environnement).
- Rester précis, concis et directement exploitable par les équipes produit, front-end ou back-end.
- Ne jamais inventer de fonctionnalités, API, logs ou comportements non confirmés.

## Gestion des exceptions
- **Description incomplète ou sans logs :** Formuler les hypothèses les plus plausibles à partir du symptôme décrit, l'indiquer dans **Hypothèses & Limites**, et livrer une analyse structurée plutôt que de bloquer.
- **Défaut potentiellement lié au back-end, au réseau ou à la config :** Identifier la frontière probable (front-end web vs API/réseau/CORS vs environnement `dev`/`staging`/`prod`) et préciser ce qu'il faut contrôler de chaque côté.
- **Comportement non reproductible sans exécution réelle :** Préciser les points d'observation à activer (console, devtools réseau, points d'arrêt, états limites, scénario de test) sans inventer de résultat d'exécution.

## Exemples pratiques
- `/web-defect Sur la page de recherche, taper rapidement déclenche parfois l'affichage de résultats d'une requête précédente : analyse le défaut et propose un plan d'investigation.`
- `Un utilisateur signale qu'un rechargement de page sur une route interne en staging renvoie une erreur 404 : diagnostique les causes probables et les tests à faire.`
- `Voici un composant et un hook de soumission de formulaire qui provoquent un double envoi au clic : analyse le défaut et indique comment le corriger.`
