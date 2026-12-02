---
name: comparing-mobile-app-behavior-to-requirements
description: Compares written mobile application requirements and acceptance criteria against observed mobile app behavior to identify discrepancies, missing flows, edge-case gaps, and ambiguities. Use when verifying mobile app behavior against specs, user stories, or functional requirements.
---

# Comparing Mobile App Behavior to Requirements

## Objectif principal
Comparer méthodiquement un besoin écrit (spécifications, user stories, règles métier, critères d'acceptation) au comportement constaté d'une application mobile pour détecter, qualifier et documenter les différences de comportement de manière objective et actionnable.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De comparer ou vérifier le comportement d'une application mobile par rapport à un besoin écrit, une spec, une user story ou des critères d'acceptation.
- De repérer pourquoi une application mobile ne fait pas ce qui est demandé ou s'écarte d'une règle fonctionnelle ou métier écrite.
- De lister les écarts, divergences ou oublis entre un cahier des charges / ticket produit et le comportement observé (décrit, loggé ou codé).
- D'utiliser `/compare-spec-behavior` ou de demander « compare ce besoin au comportement de l'app / écart entre besoin et comportement mobile / vérifie si l'app respecte ce besoin... ».

## Données d'entrée
- **Obligatoire :** Le besoin écrit (règles, parcours attendu, critères d'acceptation) ET le comportement constaté de l'application mobile (parcours observé, symptômes, logs, réponses API ou code fourni).
- **Optionnel (à utiliser directement si fourni) :** Plateforme et stack mobile (iOS, Android, React Native, Flutter), environnement (`local`, `dev`, `staging`, `prod`), cas limites attendus (hors ligne, erreurs, permissions, rôles).

## Instructions de fonctionnement
- **Traçabilité & séparation stricte des faits :**
  - Relier chaque écart identifié à une exigence précise du besoin écrit et à un fait observé/fourni du comportement mobile.
  - Distinguer explicitement : écart confirmé, écart potentiel/ambiguïté de spécification, et point non vérifiable faute d'élément fourni.
  - Ne jamais inventer de comportement applicatif, de log ou de clause absente du besoin écrit.
- **Couverture des écarts mobiles :**
  - Vérifier l'enchaînement des étapes, les règles métier/calculs, la gestion des états (chargement, vide, erreur, hors ligne), les permissions/interruptions (réseau, arrière-plan, clavier) et la cohérence des données affichées ou envoyées.
  - Qualifier l'impact de chaque différence (ex. *Bloquant / Non conforme*, *Écart fonctionnel*, *Cas limite / Ambiguïté*).
- **Sobriété & précision :**
  - Aller droit au constat et aux écarts sans paraphraser longuement l'entrée ni poser de questions superflues.

## Déroulé
1. **Découper le besoin écrit :** Extraire les exigences, règles métier, conditions et cas limites attendus.
2. **Confronter au comportement mobile :** Vérifier chaque exigence face au comportement observé pour classer ce qui est conforme, différent, manquant ou ambigu.
3. **Qualifier et prioriser les écarts :** Préciser pour chaque différence l'attendu, l'observé, la nature de l'écart et l'impact utilisateur/métier.
4. **Identifier les zones non vérifiées :** Lister ce qui n'a pas pu être contrôlé faute d'information, d'écran/log ou de test sur appareil/environnement.
5. **Conclure brièvement :** Résumer le bilan de conformité et les hypothèses prises, sans questions superflues.

## Format de sortie
Toujours structurer la réponse en 4 sections :
1. **Bilan de conformité** : synthèse des exigences vérifiées, nombre/nature des écarts et impact global.
2. **Écarts identifiés (Besoin vs Comportement)** : pour chaque différence, indiquer l'exigence concernée, le comportement attendu, le comportement constaté, le type d'écart et l'impact.
3. **Points non vérifiés & Cas limites** : éléments manquants dans l'entrée ou scénarios (réseau, erreurs, états limites) nécessitant un contrôle complémentaire.
4. **Hypothèses** : uniquement si des interprétations par défaut ont été nécessaires face à une formulation implicite ou incomplète (3 à 5 puces maximum).

## Règles de qualité
- Employer une terminologie produit, mobile et QA cohérente (exigence, critère d'acceptation, comportement attendu, comportement constaté, écart, cas limite, régression).
- Rester factuel, concis et directement exploitable par le produit, le mobile et la QA.
- Ne jamais inventer de fonctionnalités, règles métier ou observations non fournies.

## Gestion des exceptions
- **Besoin écrit vague ou ambigu :** Signaler l'ambiguïté de rédaction, indiquer l'interprétation retenue dans **Hypothèses**, et comparer le comportement observé à cette interprétation plutôt que de bloquer.
- **Comportement mobile partiellement décrit ou sans logs :** Documenter les écarts certains, lister les zones d'ombre dans **Points non vérifiés & Cas limites**, et indiquer quel test ou trace permettrait de trancher.
- **Divergence liée au backend, à la config ou aux données :** Préciser si l'écart semble provenir de la logique mobile, d'une donnée/API ou d'une règle non spécifiée sans inventer de résultat d'exécution.

## Exemples pratiques
- `/compare-spec-behavior Besoin : « Après validation d'une commande, l'utilisateur est redirigé vers l'écran de confirmation et le panier est vidé. » Comportement : « L'écran de confirmation s'affiche, mais en revenant en arrière, les articles sont toujours dans le panier. »`
- `Compare ce critère d'acceptation (connexion impossible après 5 échecs pendant 10 minutes avec message explicite) au comportement observé de l'app mobile.`
- `Identifie les différences entre la spec de recherche mobile (filtrage instantané + état vide si aucun résultat) et le comportement constaté sur l'écran.`
