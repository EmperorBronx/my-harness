import SwiftUI

/// Bloc de code (SPEC C20) : en-tete (langage, action) et corps en chasse fixe a defilement horizontal. Couche de contenu.
///
/// Recoit un texte DEJA colore : la coloration reste dans l'app, ainsi que le bouton Copier (libelles, identifiant), auquel
/// s'applique `HubCodeCopyButtonStyle`. `isTextAccessibilityHidden` : le conteneur lit deja le code, seul le bouton reste expose.
public struct HubCodeCard<Action: View>: View {
    @Environment(\.colorSchemeContrast) private var contrast
    private let language: Text
    private let code: AttributedString
    private let codeSize: CGFloat
    private let isTextAccessibilityHidden: Bool
    private let action: Action

    /// - Parameter codeSize: taille deja mise a l'echelle par l'appelant (les plages colorees doivent employer la meme).
    public init(language: Text, code: AttributedString, codeSize: CGFloat = HubFont.code.size,
                isTextAccessibilityHidden: Bool = false, @ViewBuilder action: () -> Action) {
        self.language = language
        self.code = code
        self.codeSize = codeSize
        self.isTextAccessibilityHidden = isTextAccessibilityHidden
        self.action = action()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: HubRadius.large, style: .continuous)
        let line = contrast == .increased ? HubColor.separatorStrong : HubColor.separator
        VStack(spacing: 0) {
            HStack(spacing: HubSpace.s2) {
                language
                    .hubFont(HubFont.codeMeta)
                    .foregroundStyle(HubColor.ink3)
                    .accessibilityHidden(isTextAccessibilityHidden)
                Spacer(minLength: 0)
                action
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .overlay(alignment: .bottom) { Rectangle().fill(line).frame(height: 1) }

            ScrollView(.horizontal) {
                Text(code)
                    .font(HubFont.font(HubFont.code, size: codeSize))
                    .lineSpacing(HubFont.code.lineSpacing * codeSize / HubFont.code.size)
                    .foregroundStyle(HubColor.ink)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(12)
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityHidden(isTextAccessibilityHidden)
        }
        .background(HubColor.listBackground, in: shape)
        .clipShape(shape)
        .overlay { shape.strokeBorder(line).allowsHitTesting(false) }
        .accessibilityElement(children: .contain)
    }
}

/// Bouton « Copier » d'un bloc de code : au moins 28 pt de haut, fond eleve, survol, appui, etat « copie » en `ok`.
public struct HubCodeCopyButtonStyle: ButtonStyle {
    private let isCopied: Bool

    public init(isCopied: Bool) {
        self.isCopied = isCopied
    }

    public func makeBody(configuration: Configuration) -> some View {
        HubCodeCopyButtonBody(isCopied: isCopied, configuration: configuration)
    }
}

private struct HubCodeCopyButtonBody: View {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var hovering = false
    let isCopied: Bool
    let configuration: ButtonStyleConfiguration

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: HubRadius.small, style: .continuous)
        configuration.label
            .labelStyle(.titleAndIcon)
            .hubFont(HubFont.caption.proportional())
            .foregroundStyle(isCopied ? HubColor.ok : HubColor.ink2)
            .padding(.horizontal, HubSpace.s2)
            .frame(minHeight: HubMetrics.minHitTarget)
            .background {
                shape.fill(HubColor.elevated)
                if hovering && isEnabled { shape.fill(HubColor.hover) }
            }
            .overlay { shape.strokeBorder(contrast == .increased ? HubColor.separatorStrong : HubColor.separator) }
            .contentShape(shape)
            .opacity(isEnabled ? 1 : HubMetrics.disabledOpacity)
            .scaleEffect(HubMotion.pressScale(isPressed: configuration.isPressed, reduceMotion: reduceMotion))
            .animation(HubMotion.animation(HubMotion.easeOut(duration: HubMotion.press), reduceMotion: reduceMotion),
                       value: configuration.isPressed)
            .onHover { hovering = $0 }
    }
}
