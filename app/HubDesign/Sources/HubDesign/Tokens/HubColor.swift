import SwiftUI

/// Couleurs semantiques de la charte (design/charte/tokens.css, SPEC-SwiftUI §1.2), adaptatives clair / sombre.
///
/// Regles d'usage (SPEC §7) : `accent` n'est jamais une couleur de texte ou de lien (`accentText`) ; `amber` est un decor, jamais du
/// texte ni un fond de bouton ; une couleur de fournisseur est toujours accompagnee de son nom.
public enum HubColor {
    // MARK: Surfaces
    /// `--bg-window` : fenetre, conversation, feuilles de formulaire.
    public static let windowBackground = Raw.windowBackground.color
    /// `--bg-content` (meme valeur que `windowBackground`).
    public static let contentBackground = Raw.contentBackground.color
    /// `--bg-list` : liste, inspecteur, Reglages, bloc de code, sortie d'agent.
    public static let listBackground = Raw.listBackground.color
    /// `--bg-elevated` : cartes, pastilles de rail, raccourcis clavier.
    public static let elevated = Raw.elevated.color
    /// `--bg-field` : champs personnalises (recherche).
    public static let fieldBackground = Raw.fieldBackground.color
    /// `--bg-field-muted` : code en ligne, valeur masquee, squelettes.
    public static let fieldMuted = Raw.fieldMuted.color
    /// `--bg-hover`.
    public static let hover = Raw.hover.color
    /// `--bg-active` : piste de progression, envoi desactive, presse.
    public static let active = Raw.active.color
    /// `--bg-sel` : element selectionne.
    public static let selection = Raw.selection.color
    /// `--bg-sel-strong`.
    public static let selectionStrong = Raw.selectionStrong.color

    // MARK: Verre
    /// Repli OPAQUE du verre sous « Reduire la transparence » : composer (`--glass-bg`, bloc `prefers-reduced-transparency`).
    public static let glassOpaque = Raw.glassOpaque.color
    /// Repli opaque renforce : toast (`--glass-bg-strong`, meme bloc).
    public static let glassOpaqueStrong = Raw.glassOpaqueStrong.color
    /// `--glass-stroke` : contour pose sur le composer et le toast.
    public static let glassStroke = Raw.glassStroke.color

    // MARK: Encre
    /// `--fg` : texte principal.
    public static let ink = Raw.ink.color
    /// `--fg-2` : texte secondaire.
    public static let ink2 = Raw.ink2.color
    /// `--fg-3` : metadonnees, aides.
    public static let ink3 = Raw.ink3.color
    /// `--fg-on-accent` : sur `accent` et sur la bulle utilisateur.
    public static let onAccent = Raw.onAccent.color
    /// `--fg-on-err` : sur un fond plein `err`.
    public static let onError = Raw.onError.color
    /// `--prov-on` : initiale sur un avatar de fournisseur.
    public static let onProvider = Raw.onProvider.color

    // MARK: Traits
    public static let separator = Raw.separator.color
    public static let separatorStrong = Raw.separatorStrong.color
    /// `--border-field` : contour des champs PERSONNALISES, au moins 3:1 (WCAG 1.4.11, SPEC §2.6). Les champs natifs ne l'utilisent pas.
    public static let fieldBorder = Raw.fieldBorder.color

    // MARK: Accent prune
    public static let accent = Raw.accent.color
    public static let accentHover = Raw.accentHover.color
    /// `--accent-text` : liens, texte et icones teintes.
    public static let accentText = Raw.accentText.color
    /// `--focus-ring` : anneaux dessines par l'app.
    public static let focusRing = Raw.focusRing.color

    // MARK: Ambre (decor)
    public static let amber = Raw.amber.color
    public static let amberSoft = Raw.amberSoft.color
    public static let amberInk = Raw.amberInk.color

    // MARK: Bulle utilisateur (`--bubble-user-bg`)
    public static let bubbleTop = Raw.bubbleTop.color
    public static let bubbleBottom = Raw.bubbleBottom.color
    /// Degrade vertical de la bulle utilisateur.
    public static var userBubble: LinearGradient {
        LinearGradient(colors: [bubbleTop, bubbleBottom], startPoint: .top, endPoint: .bottom)
    }

    // MARK: Fournisseurs (l'association a un fournisseur reste dans l'app)
    public static let providerAnthropic = Raw.providerAnthropic.color
    public static let providerGemini = Raw.providerGemini.color
    public static let providerOpenAI = Raw.providerOpenAI.color

    // MARK: Coloration du code (`--tok-*`)
    public static let tokenKeyword = Raw.tokenKeyword.color
    public static let tokenType = Raw.tokenType.color
    public static let tokenString = Raw.tokenString.color
    public static let tokenComment = Raw.tokenComment.color

    // MARK: Statuts (toujours doubles d'une icone et d'un libelle)
    public static let ok = Raw.ok.color
    public static let okBackground = Raw.okBackground.color
    public static let warn = Raw.warn.color
    public static let warnBackground = Raw.warnBackground.color
    public static let err = Raw.err.color
    public static let errBackground = Raw.errBackground.color
    public static let info = Raw.info.color
    public static let infoBackground = Raw.infoBackground.color
}

extension HubColor {
    /// Valeurs brutes (une seule table, lisible face au CSS), comparees a tokens.css par les tests.
    enum Raw {
        static let windowBackground = HubColorPair(HubRGBA(0xFBF9FA), HubRGBA(0x19121C))
        static let contentBackground = HubColorPair(HubRGBA(0xFBF9FA), HubRGBA(0x19121C))
        static let listBackground = HubColorPair(HubRGBA(0xF4EFF2), HubRGBA(0x211826))
        static let elevated = HubColorPair(HubRGBA(0xFFFFFF), HubRGBA(0x2A1F30))
        static let fieldBackground = HubColorPair(HubRGBA(0xFFFFFF, 0.96), HubRGBA(0x2A1F30, 0.92))
        static let fieldMuted = HubColorPair(HubRGBA(0x2A1C2D, 0.055), HubRGBA(0xF6EFF5, 0.06))
        static let hover = HubColorPair(HubRGBA(0x2A1C2D, 0.06), HubRGBA(0xF6EFF5, 0.07))
        static let active = HubColorPair(HubRGBA(0x2A1C2D, 0.11), HubRGBA(0xF6EFF5, 0.12))
        static let selection = HubColorPair(HubRGBA(0x7D3F69, 0.13), HubRGBA(0x9E5A87, 0.26))
        static let selectionStrong = HubColorPair(HubRGBA(0x7D3F69, 0.20), HubRGBA(0x9E5A87, 0.34))

        // styles.css, `@media (prefers-reduced-transparency: reduce)` (SPEC §1.2, D2).
        static let glassOpaque = HubColorPair(HubRGBA(0xFBF9FA), HubRGBA(0x251A2A))
        static let glassOpaqueStrong = HubColorPair(HubRGBA(0xFFFFFF), HubRGBA(0x2A1F30))
        static let glassStroke = HubColorPair(HubRGBA(0x2A1C2D, 0.12), HubRGBA(0xF6EFF5, 0.13))

        static let ink = HubColorPair(HubRGBA(0x2A1C2D), HubRGBA(0xF6EFF5))
        static let ink2 = HubColorPair(HubRGBA(0x5A465D), HubRGBA(0xCDBCCD))
        static let ink3 = HubColorPair(HubRGBA(0x6B566E), HubRGBA(0xB7A3BA))
        static let onAccent = HubColorPair(HubRGBA(0xFFFFFF), HubRGBA(0xFFFFFF))
        static let onError = HubColorPair(HubRGBA(0xFFFFFF), HubRGBA(0x1D1220))
        static let onProvider = HubColorPair(HubRGBA(0xFFFFFF), HubRGBA(0x1D1220))

        static let separator = HubColorPair(HubRGBA(0x2A1C2D, 0.10), HubRGBA(0xF6EFF5, 0.10))
        static let separatorStrong = HubColorPair(HubRGBA(0x2A1C2D, 0.18), HubRGBA(0xF6EFF5, 0.18))
        static let fieldBorder = HubColorPair(HubRGBA(0x2A1C2D, 0.55), HubRGBA(0xF6EFF5, 0.43))

        static let accent = HubColorPair(HubRGBA(0x7D3F69), HubRGBA(0x9E5A87))
        static let accentHover = HubColorPair(HubRGBA(0x6A3258), HubRGBA(0x8F4E7B))
        static let accentText = HubColorPair(HubRGBA(0x6F3260), HubRGBA(0xE8B0D2))
        static let focusRing = HubColorPair(HubRGBA(0x7D3F69), HubRGBA(0xE8B0D2))

        static let amber = HubColorPair(HubRGBA(0xB36A00), HubRGBA(0xE8A02C))
        static let amberSoft = HubColorPair(HubRGBA(0xD98E1F, 0.18), HubRGBA(0xE8A02C, 0.18))
        static let amberInk = HubColorPair(HubRGBA(0x7A4A00), HubRGBA(0xF4C97E))

        static let bubbleTop = HubColorPair(HubRGBA(0x3A2440), HubRGBA(0x7F4570))
        static let bubbleBottom = HubColorPair(HubRGBA(0x2A1C2D), HubRGBA(0x6A3560))

        static let providerAnthropic = HubColorPair(HubRGBA(0xB4532F), HubRGBA(0xF0A37E))
        static let providerGemini = HubColorPair(HubRGBA(0x3D6A96), HubRGBA(0x8EC0EE))
        static let providerOpenAI = HubColorPair(HubRGBA(0x3D7355), HubRGBA(0x86D0A4))

        static let tokenKeyword = HubColorPair(HubRGBA(0x6F3260), HubRGBA(0xE8B0D2))
        static let tokenType = HubColorPair(HubRGBA(0x8A4F00), HubRGBA(0xF4C97E))
        static let tokenString = HubColorPair(HubRGBA(0x1F6648), HubRGBA(0x6FD1A0))
        static let tokenComment = HubColorPair(HubRGBA(0x6B566E), HubRGBA(0xB7A3BA))

        static let ok = HubColorPair(HubRGBA(0x1F6648), HubRGBA(0x6FD1A0))
        static let okBackground = HubColorPair(HubRGBA(0x1F6648, 0.12), HubRGBA(0x6FD1A0, 0.15))
        static let warn = HubColorPair(HubRGBA(0x7A4A00), HubRGBA(0xF4C97E))
        static let warnBackground = HubColorPair(HubRGBA(0xD98E1F, 0.18), HubRGBA(0xE8A02C, 0.18))
        static let err = HubColorPair(HubRGBA(0xA63232), HubRGBA(0xF28A8A))
        static let errBackground = HubColorPair(HubRGBA(0xA63232, 0.11), HubRGBA(0xF28A8A, 0.15))
        static let info = HubColorPair(HubRGBA(0x5A465D), HubRGBA(0xCDBCCD))
        static let infoBackground = HubColorPair(HubRGBA(0x7D3F69, 0.10), HubRGBA(0x9E5A87, 0.18))
    }
}
