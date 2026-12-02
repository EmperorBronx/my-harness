import SwiftUI
import AppKit
import HubCore
import HubDesign

/// Relais PROVISOIRE vers les jetons de `HubDesign` (charte design/charte, SPEC-SwiftUI §2.1) : les vues existantes gardent leurs noms
/// pendant la migration par ecran, apres laquelle ce type disparaitra (SPEC §8.1). Aucune valeur n'est definie ici, sauf `shadowColor`.
/// Le nouveau code utilise directement `HubColor`, `HubSpace`, `HubRadius`, `HubFont`.
enum Theme {
    // MARK: Surfaces
    static let contentBackground = HubColor.contentBackground
    static let listBackground = HubColor.listBackground
    static let elevated = HubColor.elevated
    static let fieldMuted = HubColor.fieldMuted
    static let hover = HubColor.hover
    static let selection = HubColor.selection
    static let selectionStrong = HubColor.selectionStrong
    /// Fonds opaques de repli du verre (Reduce Transparency) : composer, puis toast.
    static let glassOpaque = HubColor.glassOpaque
    static let glassOpaqueStrong = HubColor.glassOpaqueStrong

    // MARK: Encre
    static let ink = HubColor.ink
    static let ink2 = HubColor.ink2
    static let ink3 = HubColor.ink3
    static let onAccent = HubColor.onAccent

    // MARK: Traits
    static let separator = HubColor.separator
    static let separatorStrong = HubColor.separatorStrong
    static let fieldBorder = HubColor.fieldBorder
    static let glassStroke = HubColor.glassStroke

    // MARK: Accent prune
    static let accent = HubColor.accent
    static let accentHover = HubColor.accentHover
    static let accentText = HubColor.accentText
    static let focusRing = HubColor.focusRing
    static let bubbleTop = HubColor.bubbleTop
    static let bubbleBottom = HubColor.bubbleBottom
    static var userBubble: LinearGradient { HubColor.userBubble }

    // MARK: Ambre (decor : curseur, point « en cours », barre d'element actif ; jamais fond de bouton principal)
    static let amber = HubColor.amber
    static let amberSoft = HubColor.amberSoft
    static let amberInk = HubColor.amberInk

    // MARK: Coloration du code
    static let tokenKeyword = HubColor.tokenKeyword
    static let tokenType = HubColor.tokenType
    static let tokenComment = HubColor.tokenComment

    // MARK: Statuts (toujours doubles d'une icone ou d'un libelle)
    static let ok = HubColor.ok
    static let okBackground = HubColor.okBackground
    static let warn = HubColor.warn
    static let warnBackground = HubColor.warnBackground
    static let err = HubColor.err
    static let errBackground = HubColor.errBackground

    // MARK: Ombres
    /// Ombre simplifiee d'origine : ne sert plus qu'au composer, qui passera a `HubShadow.glass` a sa migration.
    static let shadowColor = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.55)
            : NSColor(srgbRed: 0x2A / 255, green: 0x1C / 255, blue: 0x2D / 255, alpha: 0.20)
    })

    // MARK: Rayons
    enum Radius {
        static let small = HubRadius.small
        static let medium = HubRadius.medium
        static let large = HubRadius.large
        static let bubble = HubRadius.bubble
        static let capsule = HubRadius.capsule
    }

    // MARK: Espacements
    enum Space {
        static let s1 = HubSpace.s1
        static let s2 = HubSpace.s2
        static let s3 = HubSpace.s3
        static let s4 = HubSpace.s4
        static let s5 = HubSpace.s5
        static let s6 = HubSpace.s6
        static let s8 = HubSpace.s8
        static let s10 = HubSpace.s10
    }

    // MARK: Typographie (police systeme jusqu'a la migration vers `.hubFont`)
    static let proseSize = HubFont.prose.size
    static let readingLineSpacing = HubFont.prose.lineSpacing
    static let codeSize = HubFont.code.size
    static let codeLineSpacing = HubFont.code.lineSpacing

    static let readingWidth = HubMetrics.readingWidth
}

extension View {
    /// Bouton principal (rempli, prune) ou secondaire (bordure) selon le contexte.
    @ViewBuilder
    func prominent(_ isProminent: Bool) -> some View {
        if isProminent { buttonStyle(.borderedProminent) } else { buttonStyle(.bordered) }
    }

    /// Teinte prune pour que les controles systeme (interrupteurs, boutons par defaut, selection, focus) suivent l'accent.
    func hubTint() -> some View { tint(Theme.accent) }
}

/// Traduction d'un fournisseur metier vers son identite visuelle (`HubDesign` ne connait pas `ProviderID`) : neutre pour un
/// fournisseur inconnu. La couleur n'est jamais seule : le nom reste affiche.
extension HubProviderKind {
    init(_ id: ProviderID) {
        switch id.rawValue {
        case "anthropic": self = .anthropic
        case "gemini": self = .gemini
        case "openai": self = .openai
        default: self = .other
        }
    }
}
