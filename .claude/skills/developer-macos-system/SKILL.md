---
name: integrating-macos-system-features
description: Integrates macOS system features and manages platform constraints—App Sandbox and entitlements, security-scoped bookmarks, Hardened Runtime, TCC privacy permissions, login items with SMAppService, launch agents and daemons, XPC services, menu bar apps and activation policy, URL schemes and Services, Finder and Share extensions, Shortcuts and AppleScript, Keychain on macOS, and Apple silicon/Intel concerns. Use when a Mac app needs OS-level capabilities or permissions.
---

# Intégration système macOS

## Objectif principal
Donner à l'app Mac l'accès aux capacités du système (fichiers, démarrage, processus auxiliaires, extensions) avec le minimum de privilèges, en respectant le sandbox et les contrôles de confidentialité.

## Déclencheurs
Active cette skill lorsque l'utilisateur demande :
- Entitlements, App Sandbox, Hardened Runtime, accès à des fichiers hors conteneur, permissions TCC (accès complet au disque, accessibilité, enregistrement d'écran, caméra/micro, automatisation).
- Lancement à la connexion, agent/daemon d'arrière-plan, service XPC, helper privilégié.
- App de barre de menus sans icône dans le Dock, URL scheme, Services, extension Finder/Partage/Aperçu rapide, raccourcis globaux, AppleScript/Shortcuts.
- Keychain macOS, `Info.plist`, différences Apple silicon/Intel.

## Données d'entrée attendues
- **Obligatoire :** La capacité système visée et le mode de distribution (Mac App Store → sandbox obligatoire ; Developer ID → sandbox recommandé).
- **Optionnel :** Version macOS minimale, besoin de privilèges élevés, fichiers/dossiers concernés.

## Déroulé d'exécution
1. **Fixer le périmètre de privilèges :** partir du sandbox (`com.apple.security.app-sandbox`) et n'ajouter que les entitlements nécessaires (`network.client`, `files.user-selected.read-write`, `device.camera`, groupes d'apps `application-groups`…). Documenter chaque entitlement et sa raison.
2. **Accès fichiers :** `NSOpenPanel`/`.fileImporter` → URL sélectionnée ; persister l'accès avec un *security-scoped bookmark* (`bookmarkData(options: .withSecurityScope)`, résolution, `startAccessingSecurityScopedResource()` / `stop…` appariés, gestion du bookmark périmé).
3. **Permissions TCC :** déclarer les clés `NS…UsageDescription` (localisées), vérifier l'état avant d'agir, guider l'utilisateur vers Réglages Système > Confidentialité et sécurité ; ne jamais supposer l'octroi.
4. **Démarrage et arrière-plan :** `SMAppService.mainApp.register()` (élément de connexion), `SMAppService.agent(plistName:)` / `.daemon(plistName:)` ; gérer `status` (`.requiresApproval` → ouvrir `SMAppService.openSystemSettingsLoginItems()`). Pas d'API dépréciée (`SMLoginItemSetEnabled`).
5. **Processus auxiliaires :** service XPC (`NSXPCConnection`, protocole `@objc` minimal, validation du client par signature de code) ; tout helper privilégié est justifié et audité.
6. **App de barre de menus :** `MenuBarExtra` (voir `developer-macos-ui`), `LSUIElement` pour masquer le Dock, ou `NSApp.setActivationPolicy(.accessory)` ; gérer l'activation (`NSApp.activate`).
7. **Intégrations :** `CFBundleURLTypes` + `onOpenURL`, Services (`NSServices`), extensions (Finder Sync, Share, Quick Look) avec leurs propres entitlements et App Group pour partager les données ; App Intents pour Shortcuts (`developer-swift-lib-appintents`).
8. **Secrets :** Keychain avec `kSecUseDataProtectionKeychain: true` (voir `developer-swift-lib-keychain`) ; aucun secret dans le bundle ni dans `UserDefaults`.

## Format de sortie standard
1. **Configuration et code** : fichier `.entitlements`, clés `Info.plist`, code Swift associé.
2. **Points d'intégration** : réglages Xcode (Signing & Capabilities), permissions à demander, tests manuels (3 à 5 puces).
3. **Hypothèses & limites** : mode de distribution supposé, éléments à valider sur un Mac réel (TCC, approbation utilisateur).

## Règles de qualité
- Principe du moindre privilège ; pas de `com.apple.security.cs.disable-library-validation` ni d'exception Hardened Runtime sans justification écrite.
- Chaque message de permission est localisé et explique l'usage concret.
- Accès aux ressources protégées toujours refermé (`defer` sur `stopAccessing…`).
- Aucune règle métier dupliquée côté client ; les données sensibles restent validées côté serveur.
- Ne jamais inventer une clé d'entitlement ou d'`Info.plist` ; en cas de doute, consulter la documentation officielle.

## Gestion des exceptions
- **Sandbox bloquant pour la fonctionnalité :** proposer d'abord une alternative sandbox-compatible (panneau utilisateur, XPC, extension) ; sinon signaler que la fonction impose une distribution Developer ID hors Mac App Store.
- **Framework natif Apple non couvert :** le signaler au manager pour déclencher l'agent bibliothécaire `developer-swift-libs-<type>` concerné.
