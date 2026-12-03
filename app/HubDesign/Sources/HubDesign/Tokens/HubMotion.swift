import SwiftUI

/// Durees et courbes (`--ease-*`, `--dur-*`, SPEC-SwiftUI §1.9). Toute animation d'un composant passe par
/// `animation(_:reduceMotion:fadeWhenReduced:)`.
public enum HubMotion {
    /// Appui, survol.
    public static let press: TimeInterval = 0.11
    /// Transitions d'interface, fondus.
    public static let ui: TimeInterval = 0.18
    /// Panneaux, inspecteur.
    public static let panel: TimeInterval = 0.24
    /// Echelle d'un element personnalise presse.
    public static let pressScale: CGFloat = 0.97
    /// Demi-periode de la pulsation « en cours » et opacite basse (SPEC C25).
    public static let pulse: TimeInterval = 0.9
    public static let pulseOpacity: Double = 0.45
    /// Clignotement du curseur de reponse, par paliers (SPEC C19) : periode complete et opacite du palier bas.
    public static let caretBlinkPeriod: TimeInterval = 1.1
    public static let caretDimOpacity: Double = 0.15

    /// Echelle d'un element personnalise : 0,97 a l'appui, jamais sous « Reduire les animations » (SPEC R-M1, R-M2).
    public static func pressScale(isPressed: Bool, reduceMotion: Bool) -> CGFloat {
        isPressed && !reduceMotion ? pressScale : 1
    }

    /// Points de controle d'une courbe de Bezier cubique.
    struct Curve: Sendable, Hashable {
        let x1, y1, x2, y2: Double

        func animation(duration: TimeInterval) -> Animation {
            .timingCurve(x1, y1, x2, y2, duration: duration)
        }
    }

    static let easeOutCurve = Curve(x1: 0.23, y1: 1, x2: 0.32, y2: 1)
    static let easeInOutCurve = Curve(x1: 0.77, y1: 0, x2: 0.175, y2: 1)
    static let panelSpringResponse: TimeInterval = 0.35
    static let panelSpringDamping: Double = 1.0

    /// Appui, transitions d'interface.
    public static func easeOut(duration: TimeInterval = ui) -> Animation {
        easeOutCurve.animation(duration: duration)
    }

    public static func easeInOut(duration: TimeInterval = ui) -> Animation {
        easeInOutCurve.animation(duration: duration)
    }

    /// Panneaux, inspecteur, reduction de liste : ressort sans rebond.
    public static var panelSpring: Animation {
        .spring(response: panelSpringResponse, dampingFraction: panelSpringDamping)
    }

    /// Sous « Reduire les animations » : aucune animation, ou un fondu d'au plus 180 ms si `fadeWhenReduced` (opacite seule : a
    /// l'appelant de ne rien deplacer ni mettre a l'echelle).
    public static func animation(_ animation: Animation, reduceMotion: Bool, fadeWhenReduced: Bool = false) -> Animation? {
        guard reduceMotion else { return animation }
        return fadeWhenReduced ? easeOut(duration: ui) : nil
    }
}
