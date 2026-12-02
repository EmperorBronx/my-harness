---
name: modeling-security-threats
description: Builds a pragmatic threat model for a web, mobile or API system—assets, trust boundaries, data flows, attack surface, STRIDE threat enumeration, abuse cases, risk rating and prioritized mitigations that feed the audit scope. Use before an audit, when designing a new feature that handles authentication, payments or personal data, or when deciding what to audit first.
---

# Modeling Security Threats

## Objectif principal
Identifier ce qui mérite d'être protégé, par qui et comment il pourrait être attaqué, pour cadrer l'audit et prioriser les mesures selon le risque réel.

## Déclencheurs
Activer cette skill lorsque l'utilisateur ou le manager demande :
- Un modèle de menaces ou une analyse de la surface d'attaque d'un système ou d'une fonctionnalité.
- De cadrer un audit : quoi auditer en priorité et avec quelles hypothèses d'attaquant.
- D'évaluer le risque d'une nouvelle fonctionnalité (authentification, paiement, partage, upload, données personnelles).
- D'utiliser `/sec-threat-model` ou de demander « quelles sont les menaces sur... ».

## Données d'entrée
- **Obligatoire :** Le système ou la fonctionnalité à analyser (code, architecture, description).
- **Optionnel (à utiliser directement si fourni) :** Schéma d'architecture, flux de données, profils d'attaquants, exigences réglementaires, incidents passés.

## Instructions de fonctionnement
- **Cartographier :** actifs (données, comptes, secrets, disponibilité), acteurs, composants (app mobile, front web, API, base, services tiers, CI/CD), frontières de confiance et flux de données entre eux (explorer le code avec Read/Grep/Glob).
- **Énumérer :** menaces par composant et par flux selon STRIDE (usurpation, altération, répudiation, divulgation, déni de service, élévation de privilèges) et cas d'abus métier (contournement de règle, fraude, énumération).
- **Évaluer :** probabilité × impact, justifiés par le contexte ; distinguer risque présent (constaté dans le code) et risque théorique.
- **Prioriser :** mesures classées par réduction de risque et coût, en regard de l'existant.
- **Sobriété :** modèle proportionné à la taille du projet ; pas d'exhaustivité artificielle.

## Déroulé
1. **Cadrer le périmètre et les actifs.**
2. **Cartographier composants, flux et frontières de confiance.**
3. **Énumérer les menaces** et les cas d'abus.
4. **Évaluer et prioriser.**
5. **Dériver le plan d'audit** : quelles skills `security-*` appliquer et dans quel ordre.

## Format de sortie
Structurer la réponse en 4 sections :
1. **Périmètre & actifs** : composants, données, frontières de confiance.
2. **Menaces** : tableau (identifiant, composant, catégorie STRIDE, scénario, probabilité, impact, risque).
3. **Mesures prioritaires** : mitigations ordonnées avec l'agent responsable.
4. **Plan d'audit** : skills `security-*` à lancer et zones à examiner en premier (3 à 5 puces maximum).

## Règles de qualité
- Chaque menace est rattachée à un composant ou un flux réel du système ; aucune menace générique recopiée.
- Les hypothèses sont explicites ; ne jamais présenter un risque théorique comme une vulnérabilité constatée.

## Gestion des exceptions
- **Architecture inconnue ou incomplète :** reconstituer depuis le code, signaler les zones d'ombre en hypothèses.
- **Projet minuscule :** limiter à 5 à 8 menaces majeures.
- **Demande d'exploitation réelle :** hors périmètre ; la modélisation reste théorique et l'audit statique relève des autres skills `security-*`.

## Exemples pratiques
- `/sec-threat-model Modélise les menaces du parcours de connexion et de réinitialisation de mot de passe (app mobile + API).`
- `Quelle est la surface d'attaque de la fonction d'upload de documents ?`
- `Aide-moi à prioriser l'audit de ce projet avant la mise en production.`
