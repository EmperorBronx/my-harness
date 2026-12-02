---
name: using-contacts-in-swift
description: Guides the use of the native Contacts and ContactsUI frameworks in Swift 6 and SwiftUI—CNContactStore authorization (including limited access on iOS 18), fetching with keysToFetch, CNSaveRequest, CNContactPickerViewController without permission, ContactAccessButton and contactAccessPicker. Use when a feature reads, picks or creates contacts on iOS 17+.
---

# Utiliser Contacts en Swift 6

## Objectif principal
Fournir à `developer-swift` l'accès au carnet d'adresses avec le moindre privilège : sélecteur système d'abord, accès limité ensuite, accès complet en dernier recours, en Swift 6 strict.

## Déclencheurs
- Choisir un contact (inviter, partager), rechercher dans les contacts, créer/modifier un contact.
- Accès limité aux contacts introduit par iOS 18 (`CNAuthorizationStatus.limited`).

## Données d'entrée
- **Obligatoire :** lecture ciblée ou globale, écriture ou non.
- **Optionnel :** champs nécessaires (nom, téléphone, e-mail), iOS minimal (défaut : 17).

## Disponibilité
- `import Contacts` (+ `import ContactsUI`) ; `CNContactStore` iOS 9.0 ; `CNAuthorizationStatus.limited` **iOS 18.0** ; `ContactAccessButton` (ContactsUI) et `contactAccessPicker(isPresented:completionHandler:)` (SwiftUI) **iOS 18.0** (confirmés).
- **Info.plist :** `NSContactsUsageDescription` (confirmé). Entitlement `com.apple.developer.contacts.notes` pour lire le champ notes (confirmé, accès soumis à approbation Apple).
- `CNContactPickerViewController` (iOS 9) : permet de choisir un contact **sans demander l'accès au carnet complet** (comportement à confirmer dans la doc).

## Instructions de fonctionnement
- **Moindre privilège :** préférer `CNContactPickerViewController` (via `UIViewControllerRepresentable`), sinon sur iOS 18 `ContactAccessButton`/`contactAccessPicker`, sinon `requestAccess(for: .contacts)` (confirmé, `async` généré, à vérifier).
- **État :** `CNContactStore.authorizationStatus(for: .contacts)` (confirmé) ; gérer `.limited` : seuls les contacts partagés sont visibles.
- **Lecture :** `unifiedContacts(matching:keysToFetch:)` ou `enumerateContacts(with:usingBlock:)` avec `CNContactFetchRequest` (confirmés) ; **déclarer toutes les clés nécessaires** (`CNContactGivenNameKey`, `CNContactPhoneNumbersKey`… ; accéder à une clé non demandée lève une exception). Formater avec `CNContactFormatter` (confirmé).
- **Écriture :** `CNMutableContact` + `CNSaveRequest` (`add(_:toContainerWithIdentifier:)`) puis `store.execute(_:)` (noms à vérifier).
- **Swift 6 :** `CNContact` est immuable (sendabilité non confirmée) : convertir en `struct ContactSummary: Sendable`. Le parcours de milliers de contacts est lent : hors `@MainActor`, dans un acteur. `CNContactStore` : créer par usage ou conserver dans l'acteur.
- **Accessibilité :** libellés de contacts lisibles par VoiceOver, tri/regroupement localisés, Dynamic Type dans les listes.
- **Confidentialité :** ne lire que les champs nécessaires ; ne jamais envoyer le carnet au serveur sans consentement explicite (RGPD, audit `security-data-privacy`) ; ne pas journaliser noms, numéros, e-mails ; hacher côté client avant tout appariement serveur n'est pas une garantie suffisante (décision serveur/juridique).

## Déroulé
1. Choisir l'approche la plus restrictive (sélecteur → accès limité → complet).
2. Déclarer `NSContactsUsageDescription` si accès direct.
3. Récupérer uniquement les clés utiles, convertir en `Sendable`.
4. Tester `.limited`, `.denied`, `.restricted` ; refus : repli sur saisie manuelle.

## Format de sortie
Code Swift 6 (acteur + modèle `Sendable` + vue SwiftUI) + clés d'usage.

## Règles de qualité
- Règles métier (qui peut inviter qui) côté serveur ; le client ne fait que sélectionner.
- Liste de contacts locale en cache limité et chiffré si nécessaire (`developer-front-cache`) ; jamais d'envoi silencieux.
- Aucun secret en dur. Textes dans `Localizable.xcstrings`. Swift 6 strict, aucune API inventée.

## Gestion des exceptions
- **Accès refusé/restreint :** saisie manuelle, lien Réglages.
- **Accès limité (iOS 18) :** inviter à ajouter des contacts avec `ContactAccessButton`.
- **Clé non récupérée :** erreur `CNErrorCode` (nom à vérifier) → corriger `keysToFetch`.
- **Dépréciations :** aucune confirmée pour `CNContactStore`.

## Exemples pratiques (non compilés)
```swift
import Contacts

struct ContactSummary: Sendable { let id: String; let name: String }

actor ContactsService {
    func search(_ query: String) async throws -> [ContactSummary] {
        let store = CNContactStore()
        let keys = [CNContactFormatter.descriptorForRequiredKeys(for: .fullName)]
        let predicate = CNContact.predicateForContacts(matchingName: query)
        return try store.unifiedContacts(matching: predicate, keysToFetch: keys)
            .map { ContactSummary(id: $0.identifier,
                                  name: CNContactFormatter.string(from: $0, style: .fullName) ?? "") }
    }
}
```
Signatures de `descriptorForRequiredKeys(for:)` et `predicateForContacts(matchingName:)` : à valider à la compilation.

## Sources (consultées le 2026-11-28, API JSON de developer.apple.com/documentation)
- https://developer.apple.com/documentation/contacts (+ `/cncontactstore`, `/cncontactstore/authorizationstatus(for:)`, `/cncontactstore/requestaccess(for:completionhandler:)`, `/cncontactstore/unifiedcontacts(matching:keystofetch:)`, `/cncontactfetchrequest`, `/cnsaverequest`, `/cnauthorizationstatus/limited`, `/cncontactformatter`)
- https://developer.apple.com/documentation/contactsui (+ `/cncontactpickerviewcontroller`, `/contactaccessbutton`) ; https://developer.apple.com/documentation/swiftui/view/contactaccesspicker(ispresented:completionhandler:)
- https://developer.apple.com/documentation/bundleresources/information-property-list/nscontactsusagedescription (+ entitlement `com.apple.developer.contacts.notes`)
- Référence : iOS 17 cible, doc iOS 26 ; Xcode non vérifié.
