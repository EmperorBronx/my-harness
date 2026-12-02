---
name: deciding-and-managing-security-audits
description: Helps managers decide when a security audit is necessary, scope it by risk, order it within the delivery plan, delegate it to the security agent and act on findings through developer agents with a clear go/no-go gate. Use when a feature touches authentication, payments, personal data or secrets, before a major release, after dependency or infrastructure changes, or after a security incident.
---

# Deciding and Managing Security Audits

## Objectif principal
Aider le manager à déclencher un audit de sécurité au bon moment et avec le bon périmètre, à l'intégrer au plan de livraison, à traiter les constats par les agents concernés et à décider du go/no-go.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- Si un audit de sécurité est nécessaire pour une fonctionnalité, une release ou un changement.
- De planifier, cadrer ou arbitrer un audit et ses corrections.
- D'utiliser `/sec-gate` ou de demander « faut-il auditer la sécurité avant de livrer ? ».

## Données d'entrée
- **Obligatoire :** La fonctionnalité, le changement ou la release concernés.
- **Optionnel (à utiliser directement si fourni) :** Plateformes touchées, données manipulées, échéance, audits précédents, incidents connus.

## Instructions de fonctionnement
- **Audit à déclencher (au moins un critère) :**
  - Authentification, autorisation, gestion de session ou de comptes, rôles et permissions.
  - Paiement, données personnelles ou sensibles, upload de fichiers, partage de contenu, nouvelle API publique.
  - Secrets, clés, configuration d'environnement ou de CI/CD, nouveau service tiers, nouvelle infrastructure.
  - Ajout ou mise à jour majeure de dépendances, changement de schéma touchant des données sensibles.
  - Première mise en production, release majeure, ou après un incident de sécurité.
- **Audit non nécessaire :** changement purement cosmétique, texte, style sans nouvelle entrée utilisateur ; l'indiquer et passer.
- **Périmètre proportionné :** auditer le delta et sa surface d'attaque plutôt que tout le projet, sauf première release ou incident.
- **Intégration au plan :** l'audit se place après l'implémentation et avant la livraison (design → base de données → API → implémentation → tests → **audit de sécurité** → livraison) ; les audits indépendants (supply chain, API, mobile, front) se lancent en parallèle.
- **Traitement des constats :** Critique/Élevée = correctif et ré-audit ciblé avant livraison (no-go) ; Moyenne = planifiée, acceptée explicitement avec échéance ; Faible/Info = backlog. Un risque n'est accepté que par décision explicite de l'utilisateur.
- **Boucle de correction :** les constats sont délégués aux agents `developer-*` avec un brief autonome (constat, preuve, correctif attendu, critère de vérification), puis l'agent `security` vérifie la correction.

## Déroulé
1. **Évaluer le risque** du changement au regard des critères.
2. **Décider** : audit nécessaire ou non, avec justification.
3. **Cadrer** le périmètre et les skills `security-*` (voir `selecting-security-audit-skills`).
4. **Planifier** l'audit dans la séquence de livraison.
5. **Déléguer** les corrections puis demander la vérification.
6. **Statuer** go/no-go avec les risques résiduels.

## Format de sortie
Structurer la réponse en 4 sections :
1. **Décision** : audit nécessaire ou non, critères déclencheurs.
2. **Périmètre & plan** : skills `security-*`, ordre, place dans la livraison.
3. **Traitement des constats** : corrections déléguées, agents, critères de vérification.
4. **Go/No-go & risques résiduels** : statut et décisions à faire valider par l'utilisateur (3 à 5 puces maximum).

## Règles de qualité
- Ne jamais déclarer un système « sécurisé » : seulement l'absence de constat dans le périmètre audité, avec ses limites.
- Ne jamais lancer de test actif ou d'exploitation sans cadre d'autorisation explicite de l'utilisateur.
- Ne jamais accepter un risque Critique ou Élevé à la place de l'utilisateur.

## Gestion des exceptions
- **Échéance serrée :** réduire le périmètre aux zones à plus fort risque et consigner ce qui n'est pas audité.
- **Secret exposé découvert :** traiter immédiatement (révocation, rotation) avant le reste du plan.
- **Besoin d'un pentest dynamique ou d'une certification :** le signaler comme hors périmètre de l'agent.

## Exemples pratiques
- `/sec-gate Nous ajoutons la connexion par e-mail et le partage de documents : audit nécessaire ?`
- `Planifie l'audit de sécurité avant la première mise en production de l'API et des apps.`
- `Voici 3 constats élevés : organise leur correction et le ré-audit.`
