import SwiftUI
import Testing
@testable import HubDesign

/// Conformite des jetons avec design/charte/tokens.css : chaque propriete est mappee sur un jeton Swift ou exclue avec un motif.
@Suite("Jetons : conformite avec tokens.css")
struct TokensConformanceTests {
    static let primitives: [String: HubRGBA] = [
        "--plum-50": HubPalette.plum50, "--plum-100": HubPalette.plum100, "--plum-150": HubPalette.plum150,
        "--plum-200": HubPalette.plum200, "--plum-300": HubPalette.plum300, "--plum-400": HubPalette.plum400,
        "--plum-500": HubPalette.plum500, "--plum-600": HubPalette.plum600, "--plum-700": HubPalette.plum700,
        "--plum-800": HubPalette.plum800, "--plum-900": HubPalette.plum900, "--plum-925": HubPalette.plum925,
        "--plum-950": HubPalette.plum950,
        "--amber-50": HubPalette.amber50, "--amber-100": HubPalette.amber100, "--amber-200": HubPalette.amber200,
        "--amber-300": HubPalette.amber300, "--amber-400": HubPalette.amber400, "--amber-500": HubPalette.amber500,
        "--amber-600": HubPalette.amber600, "--amber-700": HubPalette.amber700, "--amber-800": HubPalette.amber800
    ]

    static let colors: [String: HubColorPair] = {
        typealias Raw = HubColor.Raw
        return [
            "--bg-window": Raw.windowBackground, "--bg-content": Raw.contentBackground, "--bg-list": Raw.listBackground,
            "--bg-elevated": Raw.elevated, "--bg-field": Raw.fieldBackground, "--bg-field-muted": Raw.fieldMuted,
            "--bg-hover": Raw.hover, "--bg-active": Raw.active, "--bg-sel": Raw.selection, "--bg-sel-strong": Raw.selectionStrong,
            "--glass-stroke": Raw.glassStroke,
            "--fg": Raw.ink, "--fg-2": Raw.ink2, "--fg-3": Raw.ink3, "--fg-on-accent": Raw.onAccent, "--fg-on-err": Raw.onError,
            "--prov-on": Raw.onProvider,
            "--sep": Raw.separator, "--sep-strong": Raw.separatorStrong, "--border-field": Raw.fieldBorder,
            "--accent": Raw.accent, "--accent-hover": Raw.accentHover, "--accent-text": Raw.accentText, "--focus-ring": Raw.focusRing,
            "--amber": Raw.amber, "--amber-soft": Raw.amberSoft, "--amber-ink": Raw.amberInk,
            "--prov-anthropic": Raw.providerAnthropic, "--prov-gemini": Raw.providerGemini, "--prov-openai": Raw.providerOpenAI,
            "--tok-kw": Raw.tokenKeyword, "--tok-ty": Raw.tokenType, "--tok-str": Raw.tokenString, "--tok-cmt": Raw.tokenComment,
            "--ok": Raw.ok, "--ok-bg": Raw.okBackground, "--warn": Raw.warn, "--warn-bg": Raw.warnBackground,
            "--err": Raw.err, "--err-bg": Raw.errBackground, "--info": Raw.info, "--info-bg": Raw.infoBackground
        ]
    }()

    static let gradientName = "--bubble-user-bg"

    static let spaces: [String: CGFloat] = [
        "--s-1": HubSpace.s1, "--s-2": HubSpace.s2, "--s-3": HubSpace.s3, "--s-4": HubSpace.s4,
        "--s-5": HubSpace.s5, "--s-6": HubSpace.s6, "--s-8": HubSpace.s8, "--s-10": HubSpace.s10
    ]

    static let radii: [String: CGFloat] = [
        "--r-sm": HubRadius.small, "--r-md": HubRadius.medium, "--r-lg": HubRadius.large,
        "--r-bubble": HubRadius.bubble, "--r-capsule": HubRadius.capsule
    ]

    static let typeSizes: [String: [HubFont.Style]] = [
        "--t-caption": [HubFont.caption], "--t-callout": [HubFont.callout], "--t-body": [HubFont.body, HubFont.headline],
        "--t-prose": [HubFont.prose], "--t-title3": [HubFont.title3], "--t-title2": [HubFont.title2],
        "--t-title1": [HubFont.title1], "--t-large": [HubFont.largeTitle]
    ]

    static let families: [String: HubFont.Family] = ["--font-display": .display, "--font-ui": .ui, "--font-mono": .mono]

    static let curves: [String: HubMotion.Curve] = ["--ease-out": HubMotion.easeOutCurve, "--ease-in-out": HubMotion.easeInOutCurve]

    static let durations: [String: TimeInterval] = [
        "--dur-press": HubMotion.press, "--dur-ui": HubMotion.ui, "--dur-panel": HubMotion.panel
    ]

    static let shadows: [String: HubShadow] = [
        "--shadow-glass": .glass, "--shadow-popover": .popover, "--shadow-card": .card
    ]

    static let excluded: [String: String] = [
        "--bg-desktop": "simule le fond d'ecran macOS de la maquette : l'app ne le peint pas",
        "--bg-sidebar": "NavigationSplitView fournit le verre systeme de la barre laterale",
        "--scrim": "le systeme assombrit lui-meme sous les feuilles et les alertes",
        "--glass-bg": "matiere native glassEffect ; seul le repli opaque de styles.css est un jeton (glassOpaque, teste a part)",
        "--glass-bg-strong": "matiere native ; seul le repli opaque de styles.css est un jeton (glassOpaqueStrong, teste a part)",
        "--glass-border": "lisere dessine par le verre systeme",
        "--glass-specular": "reflet speculaire fourni par le systeme",
        "--shadow-window": "ombre de fenetre systeme",
        "--r-window": "rayon de fenetre dessine par le systeme",
        "--r-alert": "la confirmation reste une feuille systeme",
        "--r-pill": "Capsule() : aucune constante"
    ]

    @Test("Chaque propriete CSS est mappee ou exclue avec motif, et rien n'est mappe sans exister")
    func everyPropertyIsMappedOrExcluded() throws {
        let tokens = try CharterTokens.load()
        var mapped = Set(Self.primitives.keys)
        mapped.formUnion(Self.colors.keys)
        mapped.insert(Self.gradientName)
        mapped.formUnion(Self.spaces.keys)
        mapped.formUnion(Self.radii.keys)
        mapped.formUnion(Self.typeSizes.keys)
        mapped.formUnion(Self.families.keys)
        mapped.formUnion(Self.curves.keys)
        mapped.formUnion(Self.durations.keys)
        mapped.formUnion(Self.shadows.keys)
        let excluded = Set(Self.excluded.keys)
        #expect(mapped.isDisjoint(with: excluded))
        #expect(Self.excluded.values.allSatisfy { !$0.isEmpty })
        #expect(tokens.names.subtracting(mapped).subtracting(excluded) == [], "proprietes sans correspondance")
        #expect(mapped.union(excluded).subtracting(tokens.names) == [], "correspondances sans propriete")
        #expect(tokens.names.count == mapped.count + excluded.count)
    }

    @Test("Echelles primitives : memes valeurs en clair et en sombre")
    func primitivesMatch() throws {
        let tokens = try CharterTokens.load()
        for (name, expected) in Self.primitives {
            #expect(tokens.light[name].flatMap(CSS.color) == expected, "\(name) (clair)")
            #expect(tokens.dark(name).flatMap(CSS.color) == expected, "\(name) (sombre)")
        }
    }

    @Test("Couleurs semantiques : valeurs claire et sombre")
    func colorsMatch() throws {
        let tokens = try CharterTokens.load()
        for (name, pair) in Self.colors {
            #expect(tokens.light[name].flatMap(CSS.color) == pair.light, "\(name) (clair) : \(tokens.light[name] ?? "absente")")
            #expect(tokens.dark(name).flatMap(CSS.color) == pair.dark, "\(name) (sombre) : \(tokens.dark(name) ?? "absente")")
        }
    }

    @Test("Degrade de la bulle utilisateur : vertical, haut puis bas")
    func bubbleGradientMatches() throws {
        let tokens = try CharterTokens.load()
        for (value, top, bottom) in [
            (tokens.light[Self.gradientName], HubColor.Raw.bubbleTop.light, HubColor.Raw.bubbleBottom.light),
            (tokens.dark(Self.gradientName), HubColor.Raw.bubbleTop.dark, HubColor.Raw.bubbleBottom.dark)
        ] {
            let value = try #require(value)
            let match = try #require(value.wholeMatch(of: /linear-gradient\(180deg, (#[0-9a-f]{6}) 0%, (#[0-9a-f]{6}) 100%\)/))
            #expect(CSS.color(String(match.1)) == top)
            #expect(CSS.color(String(match.2)) == bottom)
        }
    }

    @Test("Espacements et rayons")
    func spacesAndRadiiMatch() throws {
        let tokens = try CharterTokens.load()
        for (name, value) in Self.spaces.merging(Self.radii, uniquingKeysWith: { first, _ in first }) {
            #expect(tokens.light[name] == "\(Int(value))px", "\(name)")
            #expect(tokens.dark(name) == tokens.light[name])
        }
    }

    @Test("Typographie : tailles et familles")
    func typographyMatches() throws {
        let tokens = try CharterTokens.load()
        for (name, styles) in Self.typeSizes {
            for style in styles { #expect(tokens.light[name] == "\(Int(style.size))px", "\(name)") }
        }
        for (name, family) in Self.families {
            let first = try #require(tokens.light[name].map(CSS.list)?.first)
            #expect(first == "\"\(family.familyName)\"", "\(name)")
        }
    }

    @Test("Mouvement : courbes et durees")
    func motionMatches() throws {
        let tokens = try CharterTokens.load()
        for (name, curve) in Self.curves {
            let value = try #require(tokens.light[name])
            let match = try #require(value.wholeMatch(of: /cubic-bezier\(([0-9.]+), ([0-9.]+), ([0-9.]+), ([0-9.]+)\)/), "\(name)")
            #expect([Double(match.1), Double(match.2), Double(match.3), Double(match.4)] == [curve.x1, curve.y1, curve.x2, curve.y2], "\(name)")
        }
        for (name, duration) in Self.durations {
            #expect(tokens.light[name] == "\(Int((duration * 1000).rounded()))ms", "\(name)")
        }
    }

    @Test("Ombres : couches (radius = (flou + spread) / 2) et anneau d'1 pt")
    func shadowsMatch() throws {
        let tokens = try CharterTokens.load()
        for (name, shadow) in Self.shadows {
            for scheme in [ColorScheme.light, .dark] {
                let isDark = scheme == .dark
                let value = try #require(isDark ? tokens.dark(name) : tokens.light[name], "\(name)")
                var layers: [HubShadow.Layer] = []
                var rings: [HubRGBA] = []
                for item in CSS.list(value) {
                    let match = try #require(item.wholeMatch(of: /((?:-?[0-9.]+(?:px)? )+)(rgba\(.*\)|var\(--[a-z0-9-]+\))/), "\(name) : \(item)")
                    let lengths = match.1.split(separator: " ").compactMap { Double($0.replacing("px", with: "")) }
                    var colorText = String(match.2)
                    if let reference = colorText.wholeMatch(of: /var\((--[a-z0-9-]+)\)/) {
                        let referenced = String(reference.1)
                        colorText = try #require(isDark ? tokens.dark(referenced) : tokens.light[referenced])
                    }
                    let color = try #require(CSS.color(colorText), "\(name) : \(colorText)")
                    try #require(lengths.count == 3 || lengths.count == 4, "\(name) : \(item)")
                    let (x, y, blur) = (lengths[0], lengths[1], lengths[2])
                    let spread = lengths.count == 4 ? lengths[3] : 0
                    #expect(x == 0)
                    if y == 0, blur == 0, spread == 1 {
                        rings.append(color)
                    } else {
                        layers.append(HubShadow.Layer(CGFloat(y), CGFloat((blur + spread) / 2), color))
                    }
                }
                #expect(shadow.layers(for: scheme) == layers, "\(name) \(isDark ? "sombre" : "clair")")
                #expect(rings == [isDark ? shadow.ringPair.dark : shadow.ringPair.light], "\(name) anneau")
            }
        }
    }

    @Test("Repli opaque du verre : bloc prefers-reduced-transparency de styles.css")
    func opaqueGlassMatchesStyles() throws {
        let blocks = try CSS.blocks(try RepositoryFiles.text(RepositoryFiles.stylesCSS))
        let media = try #require(blocks.first { $0.selector == "@media (prefers-reduced-transparency: reduce)" })
        let inner = try CSS.blocks(media.body)
        let light = try CSS.customProperties(try #require(inner.first { $0.selector == #":root, [data-theme="light"]"# }).body)
        let dark = try CSS.customProperties(try #require(inner.first { $0.selector == #"[data-theme="dark"]"# }).body)
        for (name, pair) in [("--glass-bg", HubColor.Raw.glassOpaque), ("--glass-bg-strong", HubColor.Raw.glassOpaqueStrong)] {
            #expect(light[name].flatMap(CSS.color) == pair.light, "\(name) (clair)")
            #expect(dark[name].flatMap(CSS.color) == pair.dark, "\(name) (sombre)")
            #expect(pair.light.alpha == 1 && pair.dark.alpha == 1)
        }
    }

    /// `@MainActor` obligatoire : `Color.resolve(in:)` d'une couleur adossee a AppKit attend le fil principal (interblocage sinon).
    @MainActor
    @Test("Les couleurs PUBLIQUES suivent l'apparence et resolvent aux valeurs brutes")
    func publicColorsResolve() {
        let published: [(String, Color, HubColorPair)] = {
            typealias Raw = HubColor.Raw
            return [
                ("windowBackground", HubColor.windowBackground, Raw.windowBackground),
                ("contentBackground", HubColor.contentBackground, Raw.contentBackground),
                ("listBackground", HubColor.listBackground, Raw.listBackground), ("elevated", HubColor.elevated, Raw.elevated),
                ("fieldBackground", HubColor.fieldBackground, Raw.fieldBackground), ("fieldMuted", HubColor.fieldMuted, Raw.fieldMuted),
                ("hover", HubColor.hover, Raw.hover), ("active", HubColor.active, Raw.active),
                ("selection", HubColor.selection, Raw.selection), ("selectionStrong", HubColor.selectionStrong, Raw.selectionStrong),
                ("glassOpaque", HubColor.glassOpaque, Raw.glassOpaque),
                ("glassOpaqueStrong", HubColor.glassOpaqueStrong, Raw.glassOpaqueStrong),
                ("glassStroke", HubColor.glassStroke, Raw.glassStroke),
                ("ink", HubColor.ink, Raw.ink), ("ink2", HubColor.ink2, Raw.ink2), ("ink3", HubColor.ink3, Raw.ink3),
                ("onAccent", HubColor.onAccent, Raw.onAccent), ("onError", HubColor.onError, Raw.onError),
                ("onProvider", HubColor.onProvider, Raw.onProvider),
                ("separator", HubColor.separator, Raw.separator), ("separatorStrong", HubColor.separatorStrong, Raw.separatorStrong),
                ("fieldBorder", HubColor.fieldBorder, Raw.fieldBorder),
                ("accent", HubColor.accent, Raw.accent), ("accentHover", HubColor.accentHover, Raw.accentHover),
                ("accentText", HubColor.accentText, Raw.accentText), ("focusRing", HubColor.focusRing, Raw.focusRing),
                ("amber", HubColor.amber, Raw.amber), ("amberSoft", HubColor.amberSoft, Raw.amberSoft),
                ("amberInk", HubColor.amberInk, Raw.amberInk),
                ("bubbleTop", HubColor.bubbleTop, Raw.bubbleTop), ("bubbleBottom", HubColor.bubbleBottom, Raw.bubbleBottom),
                ("providerAnthropic", HubColor.providerAnthropic, Raw.providerAnthropic),
                ("providerGemini", HubColor.providerGemini, Raw.providerGemini),
                ("providerOpenAI", HubColor.providerOpenAI, Raw.providerOpenAI),
                ("tokenKeyword", HubColor.tokenKeyword, Raw.tokenKeyword), ("tokenType", HubColor.tokenType, Raw.tokenType),
                ("tokenString", HubColor.tokenString, Raw.tokenString), ("tokenComment", HubColor.tokenComment, Raw.tokenComment),
                ("ok", HubColor.ok, Raw.ok), ("okBackground", HubColor.okBackground, Raw.okBackground),
                ("warn", HubColor.warn, Raw.warn), ("warnBackground", HubColor.warnBackground, Raw.warnBackground),
                ("err", HubColor.err, Raw.err), ("errBackground", HubColor.errBackground, Raw.errBackground),
                ("info", HubColor.info, Raw.info), ("infoBackground", HubColor.infoBackground, Raw.infoBackground)
            ]
        }()
        for scheme in [ColorScheme.light, .dark] {
            var environment = EnvironmentValues()
            environment.colorScheme = scheme
            for (name, color, pair) in published {
                let expected = scheme == .dark ? pair.dark : pair.light
                let resolved = color.resolve(in: environment)
                let channels = [resolved.red, resolved.green, resolved.blue].map { Int(($0 * 255).rounded()) }
                #expect(channels == [expected.red, expected.green, expected.blue], "\(name) \(scheme == .dark ? "sombre" : "clair")")
                #expect(abs(Double(resolved.opacity) - expected.alpha) < 0.003, "\(name) opacite")
            }
        }
    }

    @Test("Reduce Motion : aucune animation, ou un fondu d'au plus 180 ms")
    func reducedMotion() {
        let move = HubMotion.panelSpring
        #expect(HubMotion.animation(move, reduceMotion: false) == move)
        #expect(HubMotion.animation(move, reduceMotion: true) == nil)
        #expect(HubMotion.animation(move, reduceMotion: true, fadeWhenReduced: true) == HubMotion.easeOut(duration: HubMotion.ui))
        #expect(HubMotion.ui <= 0.18)
        #expect(HubMotion.panelSpringDamping == 1.0 && HubMotion.panelSpringResponse == 0.35 && HubMotion.pressScale == 0.97)
    }
}
