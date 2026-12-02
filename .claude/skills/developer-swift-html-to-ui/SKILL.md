---
name: converting-html-design-to-swiftui
description: Converts HTML/CSS screen or component designs into clean, modular, accessible SwiftUI views with realistic Xcode previews. Use when translating HTML templates, markup, or web UI layouts into SwiftUI View structs.
---

# Converting HTML Design to SwiftUI

## Objectif principal
Traduire fidèlement un design HTML (et son CSS/styles associés si fournis) en une vue SwiftUI modulaire, idiomatique et prête à être collée dans Xcode, adaptée aux conventions iOS et accompagnée d'une `#Preview` fonctionnelle.

## Déclencheurs
Activer cette skill lorsque l'utilisateur demande :
- De convertir ou porter un fichier HTML, un extrait HTML/CSS ou une maquette web en vue SwiftUI (`View`).
- D'adapter un composant ou un écran HTML (carte, formulaire, liste, barre, modale, en-tête) vers SwiftUI.
- D'utiliser `/html-to-swiftui` ou de demander « transforme ce HTML en SwiftUI / convertis ce design HTML en vue SwiftUI... ».

## Données d'entrée
- **Obligatoire :** Le code ou fichier HTML du design à convertir (avec son CSS/styles inline ou externe s'il est disponible).
- **Optionnel (à utiliser directement si fourni) :** Version iOS cible (ex. iOS 17+), composants/tokens SwiftUI existants du projet, comportements interactifs attendus, données réelles ou règles d'accessibilité.

## Instructions de fonctionnement
- **Traduction structurelle & layout :**
  - Mapper la hiérarchie HTML et les conteneurs flex/grid/blocs vers des conteneurs SwiftUI natifs (`VStack`, `HStack`, `ZStack`, `ScrollView`, `LazyVStack`, `LazyVGrid`, `Form`) en respectant les *Safe Areas*.
  - Convertir les espacements, alignements, bordures, coins arrondis et ombres de manière cohérente sans reproduire aveuglément des largeurs fixes rigides qui casseraient sur iPhone.
- **Modularité & état SwiftUI :**
  - Découper les sections répétitives ou complexes (cartes, en-têtes, barres d'action) en sous-vues `private` ou composants dédiés pour garder `body` lisible.
  - Isoler l'état d'interface local (`@State`, `@Binding`, `@FocusState`) et exposer les actions utilisateur via des closures/callbacks ou paramètres propres.
  - Remplacer les icônes HTML/SVG génériques ou textes d'icônes par des `SF Symbols` pertinents lorsque le contexte s'y prête, ou signaler les assets image/SVG à intégrer.
- **Accessibilité & qualité iOS :**
  - Utiliser une hiérarchie typographique compatible *Dynamic Type* (éviter les tailles fixes non justifiées) et ajouter des libellés d'accessibilité (`accessibilityLabel`) sur les contrôles interactifs.
  - Ne jamais laisser de balises, classes CSS ou commentaires HTML dans le code Swift final.

## Déroulé
1. **Analyser le design HTML :** Repérer les zones fonctionnelles, la hiérarchie visuelle, les éléments répétitifs, les états interactifs et les ressources visuelles (images, icônes).
2. **Concevoir l'architecture SwiftUI :** Choisir les conteneurs, sous-vues, propriétés d'entrée et états locaux appropriés.
3. **Écrire la vue et la preview :** Rédiger le code SwiftUI complet avec une `#Preview` peuplée de données d'exemple réalistes reflétant le HTML.
4. **Vérifier les écarts et points critiques :** Contrôler le layout responsif iPhone, les *Safe Areas*, l'accessibilité et les éléments web non transposables directement.
5. **Conclure brièvement :** Résumer les choix de traduction, les points d'intégration et les hypothèses retenues, sans questions superflues.

## Format de sortie
Toujours structurer la réponse en 3 sections :
1. **Vue SwiftUI** : code Swift complet prêt à copier-coller avec `#Preview`.
2. **Mapping & Intégration** : correspondances clés HTML → SwiftUI et paramètres/actions à connecter depuis la vue parente (3 à 5 puces maximum).
3. **Hypothèses & écarts** : uniquement si des choix par défaut ont été pris (styles CSS manquants, assets externes, version iOS ou adaptations ergonomiques iPhone).

## Règles de qualité
- Ne pas recopier en dur les textes du HTML dans les vues : les extraire dans le String Catalog `Localizable.xcstrings` et les utiliser par clé.
- Employer une terminologie SwiftUI cohérente (`View`, `body`, sous-vue, état d'UI, `#Preview`, *Safe Area*, *Dynamic Type*).
- Produire un code Swift propre, idiomatique et sans code mort ni commentaire superflu.
- Ne jamais inventer de propriétés, composants ou méthodes inexistantes dans le projet ou dans SwiftUI.

## Gestion des exceptions
- **HTML partiel ou CSS externe absent :** Déduire une mise en page et un style iOS cohérents à partir de la structure HTML, l'indiquer dans **Hypothèses & écarts**, et livrer une vue complète plutôt que de bloquer.
- **HTML invalide ou mal structuré :** Nettoyer et interpréter la hiérarchie visuelle probable pour produire une vue SwiftUI fonctionnelle, puis signaler les ambiguïtés dans **Hypothèses & écarts**.
- **Éléments web non natifs (SVG complexes, animations CSS avancées, styles externes) :** Fournir l'équivalent SwiftUI le plus fidèle ou un placeholder clair, et préciser ce qui doit être vérifié dans Xcode / Simulateur sans inventer de rendu.

## Exemples pratiques
- `/html-to-swiftui Convertis ce fichier HTML de carte produit (image, badge promo, titre, prix, bouton ajouter au panier) en vue SwiftUI.`
- `Transforme cet écran de connexion HTML/CSS en vue SwiftUI avec champs email/mot de passe, état de chargement et preview.`
- `Adapte ce formulaire d'inscription HTML en vue SwiftUI modulaire pour iPhone avec validation locale.`
