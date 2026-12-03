import SwiftUI

/// Verre flottant de la couche fonctionnelle (SPEC §1.8, §3.1, D2). SEUL point du projet qui applique `glassEffect` (R-G1) :
/// composer et toast. Jamais de verre dans le contenu, jamais de verre sur verre.
///
/// Sous « Reduire la transparence » : pas de verre, fond opaque de repli et contour renforce, ombre conservee.
public struct HubGlassSurface<S: InsettableShape>: ViewModifier {
    public enum Role: Sendable, Hashable, CaseIterable {
        case composer
        case toast
    }

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    private let role: Role
    private let shape: S

    public init(_ role: Role, in shape: S) {
        self.role = role
        self.shape = shape
    }

    public func body(content: Content) -> some View {
        let appearance = HubGlassAppearance(
            toast: role == .toast, reduceTransparency: reduceTransparency, increasedContrast: contrast == .increased)
        Group {
            if appearance.usesGlass {
                content
                    .glassEffect(.regular, in: shape)
                    .background { HubOuterShadow(shape: shape) }
            } else {
                content
                    .background { shape.fill(appearance.opaqueFill).hubShadow(.glass) }
            }
        }
        .overlay { shape.strokeBorder(appearance.stroke).allowsHitTesting(false) }
    }
}

/// Decision d'apparence, separee de la vue pour etre verifiee sans les reglages systeme.
struct HubGlassAppearance: Equatable {
    let usesGlass: Bool
    /// Fond de repli (sans objet tant que le verre est utilise).
    let opaqueFill: Color
    let stroke: Color

    init(toast: Bool, reduceTransparency: Bool, increasedContrast: Bool) {
        usesGlass = !reduceTransparency
        opaqueFill = toast ? HubColor.glassOpaqueStrong : HubColor.glassOpaque
        stroke = reduceTransparency || increasedContrast ? HubColor.fieldBorder : HubColor.glassStroke
    }
}

/// Ombre de la charte posee AUTOUR d'une surface en verre : l'interieur est evide, pour que le verre echantillonne le contenu
/// qui defile et non l'ombre (ni la forme opaque qui la projette).
private struct HubOuterShadow<S: InsettableShape>: View {
    let shape: S

    var body: some View {
        shape.fill(Color.black)
            .hubShadow(.glass)
            .mask {
                Rectangle()
                    .padding(-64)
                    // Decoupe d'un demi-point de plus que la forme : sinon son bord anti-crenele laisse un lisere noir.
                    .overlay { shape.inset(by: -0.5).blendMode(.destinationOut) }
                    .compositingGroup()
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

extension View {
    /// Surface flottante en verre (composer, toast) avec contour, ombre et repli opaque.
    public func hubGlassSurface<S: InsettableShape>(_ role: HubGlassSurface<S>.Role, in shape: S) -> some View {
        modifier(HubGlassSurface(role, in: shape))
    }
}
