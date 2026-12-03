import CoreGraphics

/// Dimensions et constantes de la charte (SPEC-SwiftUI §1.5, §3.1, D4), en points.
public enum HubMetrics {
    // MARK: Mise en page
    /// Hauteur MINIMALE d'un en-tete de panneau.
    public static let paneHeaderHeight: CGFloat = 52
    public static let sidebarRowMinHeight: CGFloat = 34
    /// Cote d'une cible cliquable minimale.
    public static let minHitTarget: CGFloat = 28
    public static let iconButtonSize: CGFloat = 32
    public static let buttonMinHeight: CGFloat = 28
    public static let fieldMinHeight: CGFloat = 32
    /// 46 rem a 13 pt.
    public static let readingWidth: CGFloat = 598
    public static let bubbleMaxWidthRatio: CGFloat = 0.78
    public static let inspectorWidth: CGFloat = 280
    public static let inspectorMinWidth: CGFloat = 260
    public static let inspectorMaxWidth: CGFloat = 320
    public static let railWidth: CGFloat = 56
    public static let railPillSize: CGFloat = 32
    /// Largeur MINIMALE d'un popover.
    public static let popoverWidth: CGFloat = 276

    // MARK: Elements
    public static let activeBarWidth: CGFloat = 3
    public static let activeBarSidebarInset: CGFloat = 7
    public static let activeBarRowInset: CGFloat = 9
    public static let focusRingWidth: CGFloat = 3
    public static let focusRingOffset: CGFloat = 2
    public static let focusRingFieldOffset: CGFloat = 1
    public static let composerSendSize: CGFloat = 30
    public static let providerAvatarSize: CGFloat = 30
    public static let providerDotSize: CGFloat = 7
    public static let runningDotSize: CGFloat = 7
    /// Curseur de reponse en cours.
    public static let caretSize = CGSize(width: 2.5, height: 15)
    public static let caretRadius: CGFloat = 2
    public static let progressHeight: CGFloat = 5
    public static let warningBarWidth: CGFloat = 4
    public static let errorStrokeWidth: CGFloat = 1.5

    // MARK: Rayons hors echelle (SPEC D4)
    public static let providerAvatarRadius: CGFloat = 8
    public static let pickerRowRadius: CGFloat = 7
    /// Code en ligne, raccourci clavier.
    public static let detailRadius: CGFloat = 5
    public static let bubbleTail: CGFloat = 5

    // MARK: Conversation (SPEC C10, C18, C19)
    /// Pastille du fournisseur en tete d'une reponse.
    public static let messageAvatarSize: CGFloat = 18
    /// Part du curseur situee sous la ligne de base (`vertical-align: -2px`).
    public static let caretBaselineDrop: CGFloat = 2

    // MARK: Etats vides et confirmation (SPEC C29, C30)
    public static let emptyStateBrandSize: CGFloat = 44
    public static let emptyStateDiscSize: CGFloat = 68
    public static let emptyStateCompactDiscSize: CGFloat = 48
    public static let emptyStateTextWidth: CGFloat = 420
    public static let confirmBrandSize: CGFloat = 48
    /// Largeur de la charte, portee a `confirmWideWidth` pour un message long.
    public static let confirmWidth: CGFloat = 300
    public static let confirmWideWidth: CGFloat = 380
    /// Au-dela de ce nombre de caracteres (titre et message), la confirmation prend sa grande largeur.
    public static let confirmLongTextLength = 140

    // MARK: Marque (SPEC C32)
    /// Rayon du masque du symbole, rapporte a son cote.
    public static let brandCornerRatio: CGFloat = 0.2237

    // MARK: Coque et listes (SPEC C2, C6, C12 a C15, C25, C31) : marges internes exactes de styles.css (D5)
    /// Glyphe d'un bouton icone, puis d'un bouton icone reduit a la cible minimale.
    public static let iconGlyphSize: CGFloat = 15
    public static let iconCompactGlyphSize: CGFloat = 13
    public static let paneHeaderSpacing: CGFloat = 8
    /// Champ de recherche : marge horizontale et espacement.
    public static let searchFieldPadding: CGFloat = 10
    public static let searchFieldSpacing: CGFloat = 7
    public static let sidebarRowPadding: CGFloat = 10
    public static let sidebarRowSpacing: CGFloat = 8
    /// Colonne des icones de la barre latérale : les libelles restent alignes quelle que soit la largeur du symbole.
    public static let sidebarIconWidth: CGFloat = 18
    /// Glyphe d'une ligne pour les trois tailles du reglage macOS (rapports constates sur les icones natives de macOS 26).
    public static let sidebarIconSizeSmall: CGFloat = 12
    public static let sidebarIconSize: CGFloat = 14
    public static let sidebarIconSizeLarge: CGFloat = 16
    /// Libelle d'une ligne en « petit » et « grand » (tailles des libelles natifs sur macOS 26) ; « moyen » : celle de `HubFont.body`.
    public static let sidebarTextSizeSmall: CGFloat = 11
    public static let sidebarTextSizeLarge: CGFloat = 15
    /// Ligne de liste (`.row-item`) : marges et espacements.
    public static let rowPaddingVertical: CGFloat = 10
    public static let rowPaddingHorizontal: CGFloat = 12
    public static let rowSpacing: CGFloat = 3
    public static let rowColumnSpacing: CGFloat = 8
    /// Pied d'une ligne (point, modele, etiquette) : espacement et marge haute (index.html, `.row-meta`).
    public static let rowFooterSpacing: CGFloat = 6
    public static let rowFooterTopPadding: CGFloat = 2
    /// Cible d'une pastille de rail.
    public static let railTargetSize = CGSize(width: 44, height: 40)
    public static let railStrokeWidth: CGFloat = 1
    public static let railSelectedStrokeWidth: CGFloat = 1.5
    /// Contour de la pastille selectionnee sous « Augmenter le contraste ».
    public static let railContrastStrokeWidth: CGFloat = 2
    /// Point « en cours » du rail, detourage compris.
    public static let railDotSize: CGFloat = 10
    public static let listFooterMinHeight: CGFloat = 28
    public static let skeletonRadius: CGFloat = 4
    public static let toastPaddingVertical: CGFloat = 10
    public static let toastPaddingHorizontal: CGFloat = 14
    public static let toastSpacing: CGFloat = 10

    // MARK: Retraits natifs de `List` (constates au rendu sur macOS 26 ; a reverifier a chaque version majeure)
    /// Liste `.plain` : retrait que le systeme ajoute autour du contenu d'une ligne.
    public static let listNativeInsetHorizontal: CGFloat = 8
    public static let listNativeInsetVertical: CGFloat = 4
    /// Barre latérale : retrait horizontal du contenu, et hauteur ajoutee autour de lui.
    public static let sidebarNativeInsetHorizontal: CGFloat = 16
    public static let sidebarNativeInsetVertical: CGFloat = 4
    /// Retrait horizontal de la selection douce par rapport au bord de la liste, puis de la barre latérale.
    public static let listSelectionInset: CGFloat = 4
    public static let sidebarSelectionInset: CGFloat = sidebarNativeInsetHorizontal - sidebarRowPadding
    /// Hauteur minimale du contenu d'une ligne de barre latérale : 34 pt une fois le retrait natif ajoute.
    public static let sidebarRowContentMinHeight: CGFloat = sidebarRowMinHeight - 2 * sidebarNativeInsetVertical

    // MARK: Reglages et Projets (SPEC C7, C8, C26) : marges internes exactes de styles.css (D5)
    /// Libelle, champ, aide ou erreur d'un champ de formulaire (`.field-wrap`).
    public static let formFieldSpacing: CGFloat = 5
    /// Contour d'un champ en erreur sous « Augmenter le contraste » (celui du cadre d'erreur des bandeaux).
    public static let errorContrastStrokeWidth: CGFloat = 2.5
    /// Valeur en lecture seule (secret masque, chemin) : marges internes.
    public static let valuePaddingHorizontal: CGFloat = 10
    public static let valuePaddingVertical: CGFloat = 4
    /// En-tete d'une carte de fournisseur (`.prov-head`) : avatar, nom, statut.
    public static let cardHeaderSpacing: CGFloat = 10
    /// Colonne du repere d'une etape : les libelles restent alignes.
    public static let stepMarkerWidth: CGFloat = 18
    /// Retrait du fond de survol d'une ligne dans une carte.
    public static let rowHoverInset: CGFloat = 2

    // MARK: Etats
    /// Element personnalise desactive.
    public static let disabledOpacity: Double = 0.48
}
