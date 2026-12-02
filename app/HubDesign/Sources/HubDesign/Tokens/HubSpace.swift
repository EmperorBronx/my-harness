import CoreGraphics

/// Espacements de mise en page, grille de 4 pt (`--s-*`).
public enum HubSpace {
    public static let s1: CGFloat = 4
    public static let s2: CGFloat = 8
    public static let s3: CGFloat = 12
    public static let s4: CGFloat = 16
    public static let s5: CGFloat = 20
    public static let s6: CGFloat = 24
    public static let s8: CGFloat = 32
    public static let s10: CGFloat = 40
}

/// Rayons (`--r-*`), a utiliser avec `style: .continuous` dans les composants. Fenetre et alerte : dessinees par le systeme.
/// Pastilles (`--r-pill`) : `Capsule()`.
public enum HubRadius {
    /// Controles, champs, badges rectangulaires.
    public static let small: CGFloat = 6
    /// Cartes, lignes, bandeaux.
    public static let medium: CGFloat = 10
    /// Popovers et feuilles personnalises, blocs de code, cartes fournisseur, toast.
    public static let large: CGFloat = 14
    /// Bulle utilisateur (coin bas droit : `HubMetrics.bubbleTail`).
    public static let bubble: CGFloat = 16
    /// Composer.
    public static let capsule: CGFloat = 22
}
