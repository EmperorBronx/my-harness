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

    // MARK: Etats
    /// Element personnalise desactive.
    public static let disabledOpacity: Double = 0.48
}
