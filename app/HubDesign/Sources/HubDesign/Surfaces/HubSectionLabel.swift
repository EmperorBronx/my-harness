import SwiftUI

/// Intertitre de section (SPEC C16) : majuscules appliquees a l'affichage seulement (VoiceOver lit le texte d'origine), trait
/// « en-tete ».
public struct HubSectionLabel: View {
    private let title: Text

    public init(_ title: Text) {
        self.title = title
    }

    public var body: some View {
        title
            .hubFont(HubFont.sectionLabel)
            .foregroundStyle(HubColor.ink3)
            // `textCase` transforme aussi le texte expose a VoiceOver : lui est rendu le texte d'origine (C16).
            .accessibilityRepresentation { title.textCase(nil).accessibilityAddTraits(.isHeader) }
    }
}
