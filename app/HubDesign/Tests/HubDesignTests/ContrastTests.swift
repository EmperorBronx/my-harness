import Foundation
import Testing
@testable import HubDesign

/// Calcul WCAG 2.x, composition alpha en sRGB, canaux arrondis a l'entier (hypothese H5 de la SPEC).
private struct Opaque {
    let red, green, blue: Double

    init(_ color: HubRGBA) {
        red = Double(color.red)
        green = Double(color.green)
        blue = Double(color.blue)
    }

    private init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    func under(_ top: HubRGBA) -> Opaque {
        func mix(_ over: Int, _ under: Double) -> Double { (Double(over) * top.alpha + under * (1 - top.alpha)).rounded() }
        return Opaque(red: mix(top.red, red), green: mix(top.green, green), blue: mix(top.blue, blue))
    }

    var luminance: Double {
        func linear(_ channel: Double) -> Double {
            let value = channel / 255
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }

    func contrast(with other: Opaque) -> Double {
        let (high, low) = (max(luminance, other.luminance), min(luminance, other.luminance))
        return (high + 0.05) / (low + 0.05)
    }
}

private enum Appearance: String, CaseIterable {
    case light, dark
    func value(_ pair: HubColorPair) -> HubRGBA { self == .light ? pair.light : pair.dark }
}

private typealias Raw = HubColor.Raw

/// Fonds de reference de la SPEC §2.3 : F (fenetre), L (liste), E (eleve).
private let window = Raw.windowBackground
private let list = Raw.listBackground
private let elevated = Raw.elevated
private let all = [window, list, elevated]

private struct Pair: CustomTestStringConvertible {
    let testDescription: String
    let foreground: HubColorPair
    /// Fonds poses, dans l'ordre, sur la surface.
    let fills: [HubColorPair]
    let surfaces: [HubColorPair]
    let light: [Double]
    let dark: [Double]
    let minimum: Double

    init(_ name: String, _ foreground: HubColorPair, on fills: [HubColorPair] = [], over surfaces: [HubColorPair],
         light: [Double], dark: [Double], minimum: Double = 4.5) {
        testDescription = name
        self.foreground = foreground
        self.fills = fills
        self.surfaces = surfaces
        self.light = light
        self.dark = dark
        self.minimum = minimum
    }

    func ratios(_ appearance: Appearance) -> [Double] {
        surfaces.map { surface in
            var background = Opaque(appearance.value(surface))
            for fill in fills { background = background.under(appearance.value(fill)) }
            return background.under(appearance.value(foreground)).contrast(with: background)
        }
    }
}

/// SPEC §2.3 (paires modifiees ou ajoutees) et §2.5 (paires de base). Le contour de champ est teste a part.
private let conformingPairs: [Pair] = [
    Pair("ok sur okBackground", Raw.ok, on: [Raw.okBackground], over: all, light: [5.49, 5.11, 5.76], dark: [7.38, 6.81, 6.19]),
    Pair("warn sur warnBackground", Raw.warn, on: [Raw.warnBackground], over: all, light: [6.11, 5.70, 6.36], dark: [8.52, 7.92, 7.20]),
    Pair("err sur errBackground", Raw.err, on: [Raw.errBackground], over: all, light: [5.40, 5.00, 5.63], dark: [5.97, 5.53, 5.01]),
    Pair("ink sur errBackground", Raw.ink, on: [Raw.errBackground], over: [window], light: [12.96], dark: [12.64]),
    Pair("ink sur warnBackground", Raw.ink, on: [Raw.warnBackground], over: [window], light: [13.16], dark: [11.73]),
    Pair("ink2 sur errBackground", Raw.ink2, on: [Raw.errBackground], over: all, light: [6.84, 6.32, 7.12], dark: [7.94, 7.36, 6.66]),
    Pair("ink2 sur warnBackground", Raw.ink2, on: [Raw.warnBackground], over: all, light: [6.94, 6.48, 7.23], dark: [7.36, 6.84, 6.22]),
    Pair("info sur infoBackground", Raw.info, on: [Raw.infoBackground], over: all, light: [6.95, 6.44, 7.30], dark: [8.53, 7.91, 7.22]),
    Pair("ink sur hover", Raw.ink, on: [Raw.hover], over: all, light: [13.72, 12.63, 14.31], dark: [13.84, 12.68, 11.41]),
    Pair("ink3 sur hover (liste)", Raw.ink3, on: [Raw.hover], over: [list], light: [5.17], dark: [6.12]),
    Pair("ink2 sur hover", Raw.ink2, on: [Raw.hover], over: [window], light: [7.24], dark: [8.69]),
    Pair("onError sur err", Raw.onError, on: [Raw.err], over: [window], light: [6.72], dark: [7.57]),
    Pair("ink3 sur active", Raw.ink3, on: [Raw.active], over: [window], light: [5.09], dark: [5.69]),
    Pair("tokenString sur liste", Raw.tokenString, over: [list], light: [6.05], dark: [9.24]),
    Pair("accentText", Raw.accentText, over: all, light: [8.71, 8.03, 9.13], dark: [10.11, 9.46, 8.65]),
    Pair("ink2 sur eleve", Raw.ink2, over: [elevated], light: [8.51], dark: [8.73]),
    Pair("accentText sur selection", Raw.accentText, on: [Raw.selection], over: [window, list], light: [7.15, 6.62], dark: [7.64, 7.14]),
    Pair("ink", Raw.ink, over: all, light: [15.38, 14.19, 16.12], dark: [16.24, 15.19, 13.90]),
    Pair("ink2", Raw.ink2, over: all, light: [8.11, 7.48, 8.51], dark: [10.20, 9.54, 8.73]),
    Pair("ink3", Raw.ink3, over: all, light: [6.30, 5.81, 6.60], dark: [7.83, 7.33, 6.70]),
    Pair("warn sans fond", Raw.warn, over: all, light: [7.14, 6.58, 7.48], dark: [11.80, 11.04, 10.10]),
    Pair("err sans fond", Raw.err, over: all, light: [6.41, 5.91, 6.72], dark: [7.67, 7.18, 6.56]),
    Pair("ok sans fond", Raw.ok, over: all, light: [6.56, 6.05, 6.88], dark: [9.88, 9.24, 8.45]),
    Pair("onAccent sur accent", Raw.onAccent, on: [Raw.accent], over: [window], light: [7.53], dark: [4.92]),
    Pair("onAccent sur accentHover", Raw.onAccent, on: [Raw.accentHover], over: [window], light: [9.50], dark: [5.93]),
    Pair("onAccent sur bulle (haut)", Raw.onAccent, on: [Raw.bubbleTop], over: [window], light: [13.94], dark: [7.03]),
    Pair("onAccent sur bulle (bas)", Raw.onAccent, on: [Raw.bubbleBottom], over: [window], light: [16.12], dark: [9.17]),
    Pair("onProvider sur Anthropic", Raw.onProvider, on: [Raw.providerAnthropic], over: [window], light: [4.98], dark: [8.83]),
    Pair("onProvider sur Gemini", Raw.onProvider, on: [Raw.providerGemini], over: [window], light: [5.68], dark: [9.42]),
    Pair("onProvider sur OpenAI", Raw.onProvider, on: [Raw.providerOpenAI], over: [window], light: [5.55], dark: [9.98]),
    Pair("code : mot-cle", Raw.tokenKeyword, over: [list], light: [8.03], dark: [9.46]),
    Pair("code : type", Raw.tokenType, over: [list], light: [5.78], dark: [11.04]),
    Pair("code : commentaire", Raw.tokenComment, over: [list], light: [5.81], dark: [7.33]),
    Pair("amberInk sur amberSoft", Raw.amberInk, on: [Raw.amberSoft], over: all, light: [6.11, 5.70, 6.36], dark: [8.52, 7.92, 7.20]),
    Pair("anneau focusRing (non textuel)", Raw.focusRing, over: all, light: [7.19, 6.63, 7.53], dark: [10.11, 9.46, 8.65], minimum: 3),
    Pair("ambre (non textuel)", Raw.amber, over: all, light: [4.02, 3.71, 4.22], dark: [8.30, 7.76, 7.10], minimum: 3)
]

@Suite("Contrastes WCAG")
struct ContrastTests {
    @Test("Paires de la SPEC §2.3 et §2.5 : ratio annonce (0,1 pres) et seuil atteint", arguments: conformingPairs)
    private func conforming(pair: Pair) {
        for appearance in Appearance.allCases {
            let expected = appearance == .light ? pair.light : pair.dark
            let measured = pair.ratios(appearance)
            #expect(measured.count == expected.count)
            for (measured, expected) in zip(measured, expected) {
                #expect(abs(measured - expected) <= 0.1, "\(appearance.rawValue) : \(measured) au lieu de \(expected)")
                #expect(measured >= pair.minimum, "\(appearance.rawValue) : \(measured) < \(pair.minimum)")
            }
        }
    }

    /// Ratios d'un champ pose sur `surface` : (contour contre l'interieur, contour contre la surface). Methode de la SPEC §2.6.
    private func fieldRatios(on surface: Opaque, _ appearance: Appearance) -> (inside: Double, outside: Double) {
        let fill = surface.under(appearance.value(Raw.fieldBackground))
        let border = fill.under(appearance.value(Raw.fieldBorder))
        return (border.contrast(with: fill), border.contrast(with: surface))
    }

    @Test("Contour de champ : au moins 3:1 contre le champ ET contre la surface (WCAG 1.4.11), ratios annonces en §2.3")
    private func fieldBorder() {
        for appearance in Appearance.allCases {
            let light = appearance == .light
            let announced: [(inside: Double, outside: Double)] = light
                ? [(3.72, 3.54), (3.69, 3.27), (3.72, 3.72)]
                : [(3.75, 4.33), (3.75, 4.05), (3.72, 3.72)]
            for (surface, expected) in zip(all, announced) {
                let measured = fieldRatios(on: Opaque(appearance.value(surface)), appearance)
                #expect(measured.inside >= 3 && measured.outside >= 3, "\(appearance.rawValue) : \(measured)")
                #expect(abs(measured.inside - expected.inside) <= 0.1, "\(appearance.rawValue) : \(measured.inside)")
                #expect(abs(measured.outside - expected.outside) <= 0.1, "\(appearance.rawValue) : \(measured.outside)")
            }
        }
    }

    @Test("Contour de champ dans un popover (verre --glass-bg-strong, sur la fenetre et au pire cas) : au moins 3:1")
    private func fieldBorderInPopover() throws {
        let tokens = try CharterTokens.load()
        for appearance in Appearance.allCases {
            let isDark = appearance == .dark
            let glass = try #require((isDark ? tokens.dark("--glass-bg-strong") : tokens.light["--glass-bg-strong"]).flatMap(CSS.color))
            let behind = [Opaque(appearance.value(window)), Opaque(HubRGBA(isDark ? 0xFFFFFF : 0x000000))]
            for ground in behind {
                let measured = fieldRatios(on: ground.under(glass), appearance)
                #expect(measured.inside >= 3 && measured.outside >= 3, "\(appearance.rawValue) : \(measured)")
            }
        }
    }

    @Test("Contour fieldBorder du repli opaque du composer : au moins 3:1 contre glassOpaque")
    private func fieldBorderOnOpaqueGlass() {
        for appearance in Appearance.allCases {
            let ground = Opaque(appearance.value(Raw.glassOpaque))
            #expect(ground.under(appearance.value(Raw.fieldBorder)).contrast(with: ground) >= 3)
        }
    }

    @Test("Replis opaques du verre (Reduce Transparency) : texte lisible")
    private func opaqueGlass() {
        for appearance in Appearance.allCases {
            for background in [Raw.glassOpaque, Raw.glassOpaqueStrong] {
                for text in [Raw.ink, Raw.ink2, Raw.ink3, Raw.accentText] {
                    let ground = Opaque(appearance.value(background))
                    #expect(ground.under(appearance.value(text)).contrast(with: ground) >= 4.5)
                }
            }
        }
    }

    /// SPEC §2.4 : valeurs SOUS le seuil, interdites par usage (regles R-C2, R-C3) ou contournees. Si l'une repasse au-dessus, la
    /// documentation est a revoir. (A2, A4, A5 supposent un verre simule : a mesurer au rendu.)
    @Test("Paires documentees sous le seuil : A3, A6, A7")
    private func documentedBelowThreshold() {
        let accentOnTrack = Pair("A3", Raw.accent, on: [Raw.active], over: all, light: [], dark: []).ratios(.dark)
        #expect(accentOnTrack.allSatisfy { $0 < 3 })
        let accentAsText = Pair("A6", Raw.accent, over: all, light: [], dark: []).ratios(.dark)
        for (measured, expected) in zip(accentAsText, [3.73, 3.49, 3.19]) {
            #expect(abs(measured - expected) <= 0.1 && measured < 4.5)
        }
        let amberAsText = Pair("A7", Raw.amber, over: all, light: [], dark: []).ratios(.light)
        for (measured, expected) in zip(amberAsText, [4.02, 3.71, 4.22]) {
            #expect(abs(measured - expected) <= 0.1 && measured < 4.5)
        }
    }
}
