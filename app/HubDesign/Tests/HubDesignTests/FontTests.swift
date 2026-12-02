import AppKit
import CoreText
import CryptoKit
import SwiftUI
import Testing
@testable import HubDesign

/// Glyphes produits par la mise en forme (CoreText applique les fonctionnalites OpenType de la police).
private func shaped(_ text: String, _ font: CTFont) -> [CGGlyph] {
    let attributed = NSAttributedString(string: text, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font])
    let runs = CTLineGetGlyphRuns(CTLineCreateWithAttributedString(attributed)) as! [CTRun]
    return runs.flatMap { run -> [CGGlyph] in
        var glyphs = [CGGlyph](repeating: 0, count: CTRunGetGlyphCount(run))
        CTRunGetGlyphs(run, CFRange(location: 0, length: 0), &glyphs)
        return glyphs
    }
}

/// Glyphes nominaux (table `cmap`), sans aucune substitution.
private func nominal(_ text: String, _ font: CTFont) -> [CGGlyph] {
    let characters = Array(text.utf16)
    var glyphs = [CGGlyph](repeating: 0, count: characters.count)
    _ = CTFontGetGlyphsForCharacters(font, characters, &glyphs, characters.count)
    return glyphs
}

private func width(_ text: String, _ font: CTFont) -> Double {
    let attributed = NSAttributedString(string: text, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font])
    return CTLineGetTypographicBounds(CTLineCreateWithAttributedString(attributed), nil, nil, nil)
}

private func spread(_ values: [Double]) -> Double { (values.max() ?? 0) - (values.min() ?? 0) }

/// Police HubDesign telle que resolue (reglages OpenType compris).
private func hubCTFont(_ family: HubFont.Family, weight: HubFont.Weight = .regular, italic: Bool = false, tabular: Bool = false) throws -> CTFont {
    let resolution = HubFont.resolve(family, size: 40, weight: weight, italic: italic, tabular: tabular)
    guard case .bundled(let font) = resolution else { throw CSS.Failure(description: "repli systeme inattendu pour \(family)") }
    return font
}

/// Meme face SANS aucun reglage : temoin.
private func plainCTFont(_ postScriptName: String) -> CTFont {
    CTFontCreateWithName(postScriptName as CFString, 40, nil)
}

private func sha256(_ url: URL) throws -> String {
    SHA256.hash(data: try Data(contentsOf: url)).map { String(format: "%02x", $0) }.joined()
}

@Suite("Polices : enregistrement, resolution, repli, reglages")
struct FontTests {
    @Test("Les 13 polices s'enregistrent pour le processus ; un second appel est sans effet")
    func registration() {
        let report = HubFont.registerBundledFonts()
        #expect(report.failed.isEmpty)
        #expect(report.registered.sorted() == HubFont.bundledFaces.map { "\($0.postScriptName).ttf" }.sorted())
        #expect(HubFont.bundledFaces.count == 13)
        #expect(HubFont.registerBundledFonts() == report)
        for family in HubFont.Family.allCases { #expect(HubFont.isBundled(family), "\(family)") }
    }

    @Test("Chaque face se resout par son nom PostScript, depuis la bonne famille et le bundle du package")
    func faces() throws {
        HubFont.registerBundledFonts()
        let directory = try #require(HubFont.fontsDirectory).resolvingSymlinksInPath().path
        for face in HubFont.bundledFaces {
            let font = try #require(HubFont.makeCTFont(postScriptName: face.postScriptName, size: 12, features: [:]), "\(face.postScriptName)")
            #expect(CTFontCopyFamilyName(font) as String == face.family.familyName, "\(face.postScriptName)")
            #expect(CTFontGetSymbolicTraits(font).contains(.traitItalic) == face.isItalic, "\(face.postScriptName)")
            let url = try #require(CTFontCopyAttribute(font, kCTFontURLAttribute) as? URL)
            // Une police du meme nom installee sur le Mac l'emporterait : le test le signalerait.
            #expect(url.resolvingSymlinksInPath().path.hasPrefix(directory), "\(face.postScriptName) servi hors du package")
        }
    }

    @Test("Polices et licences du bundle : memes octets que design/charte/fonts, une licence par famille")
    func resourcesAreUnmodified() throws {
        let bundled = try #require(HubFont.fontsDirectory)
        let expected = [
            "Inter": ["LICENSE.txt"], "JetBrainsMono": ["OFL.txt"], "PlusJakartaSans": ["OFL.txt"]
        ]
        var fontCount = 0
        for (folder, licences) in expected {
            let source = RepositoryFiles.fontSources.appending(path: folder, directoryHint: .isDirectory)
            let names = try FileManager.default.contentsOfDirectory(atPath: source.path).filter { !$0.hasPrefix(".") }.sorted()
            let copies = try FileManager.default.contentsOfDirectory(atPath: bundled.appending(path: folder).path).filter { !$0.hasPrefix(".") }.sorted()
            #expect(copies == names, "\(folder)")
            for licence in licences {
                #expect(copies.contains(licence), "\(folder)/\(licence)")
                #expect(try String(contentsOf: bundled.appending(path: "\(folder)/\(licence)"), encoding: .utf8).contains("SIL OPEN FONT LICENSE"))
            }
            for name in names {
                #expect(try sha256(bundled.appending(path: "\(folder)/\(name)")) == sha256(source.appending(path: name)), "\(folder)/\(name)")
            }
            fontCount += names.filter { $0.hasSuffix(".ttf") }.count
        }
        #expect(fontCount == HubFont.bundledFaces.count)
        #expect(HubFont.bundledFontFiles().count == HubFont.bundledFaces.count)
    }

    @Test("Choix de la face : regle de graisse CSS, aucune synthese", arguments: [
        (HubFont.Family.ui, HubFont.Weight.regular, false, "Inter-Regular"), (.ui, .medium, false, "Inter-Medium"),
        (.ui, .semibold, false, "Inter-SemiBold"), (.ui, .bold, false, "Inter-Bold"), (.ui, .regular, true, "Inter-Italic"),
        (.ui, .medium, true, "Inter-Italic"), (.ui, .semibold, true, "Inter-SemiBoldItalic"), (.ui, .bold, true, "Inter-SemiBoldItalic"),
        (.display, .regular, false, "PlusJakartaSans-Medium"), (.display, .semibold, false, "PlusJakartaSans-SemiBold"),
        (.display, .bold, false, "PlusJakartaSans-Bold"), (.display, .bold, true, "PlusJakartaSans-Bold"),
        (.mono, .regular, false, "JetBrainsMono-Regular"), (.mono, .medium, false, "JetBrainsMono-Medium"),
        (.mono, .bold, false, "JetBrainsMono-SemiBold"), (.mono, .regular, true, "JetBrainsMono-Italic")
    ])
    func faceSelection(family: HubFont.Family, weight: HubFont.Weight, italic: Bool, expected: String) {
        #expect(HubFont.face(family, weight: weight, italic: italic)?.postScriptName == expected)
    }

    @Test("Echec simule (enregistrement ou nom PostScript) : TOUTE la famille bascule, les autres restent")
    func familyWideFailure() {
        #expect(HubFont.usableFamilies(failedFiles: [], resolves: { _ in true }) == Set(HubFont.Family.allCases))
        #expect(HubFont.usableFamilies(failedFiles: ["Inter-Italic.ttf"], resolves: { _ in true }) == [.display, .mono])
        #expect(HubFont.usableFamilies(failedFiles: [], resolves: { $0 != "JetBrainsMono-Medium" }) == [.display, .ui])
        #expect(HubFont.usableFamilies(failedFiles: [], resolves: { _ in false }).isEmpty)
        #expect(HubFont.makeCTFont(postScriptName: "HubDesignAbsente-Regular", size: 12, features: [:]) == nil)
    }

    @Test("Repli systeme : meme taille, meme graisse, chasse fixe pour la mono, jamais une substitution silencieuse")
    func systemFallback() {
        guard case .system(let mono) = HubFont.resolve(.mono, size: 12, weight: .semibold, italic: false, tabular: false, usableOverride: []) else {
            Issue.record("repli attendu")
            return
        }
        #expect(mono == Font.system(size: 12, weight: .semibold, design: .monospaced))
        guard case .system(let text) = HubFont.resolve(.ui, size: 11, weight: .medium, italic: true, tabular: true, usableOverride: [.mono]) else {
            Issue.record("repli attendu")
            return
        }
        #expect(text == Font.system(size: 11, weight: .medium, design: .default).italic().monospacedDigit())
        // Sans echec simule, la meme demande donne la police embarquee.
        guard case .bundled = HubFont.resolve(.ui, size: 11, weight: .medium, italic: true, tabular: true) else {
            Issue.record("police embarquee attendue")
            return
        }
    }

    @Test("cv02 cv03 cv04 cv11 : appliquees a Inter")
    func stylisticVariantsOnInter() throws {
        for weight in HubFont.Weight.allCases {
            let font = try hubCTFont(.ui, weight: weight)
            for character in ["4", "6", "9", "a"] {
                #expect(shaped(character, font) != nominal(character, font), "\(character) \(weight)")
            }
        }
        let italic = try hubCTFont(.ui, italic: true)
        for character in ["4", "6", "9"] { #expect(shaped(character, italic) != nominal(character, italic), "\(character) italique") }
    }

    @Test("cv02 cv03 cv04 cv11 : jamais appliquees aux autres familles")
    func noVariantElsewhere() throws {
        for family in [HubFont.Family.display, .mono] {
            let font = try hubCTFont(family, weight: .medium)
            for character in ["4", "6", "9", "a", "t", "g", "j", "y"] {
                #expect(shaped(character, font) == nominal(character, font), "\(family) \(character)")
            }
        }
        #expect(HubFont.featureSettings(.display, tabular: false).isEmpty)
        #expect(HubFont.featureSettings(.mono, tabular: true).keys.allSatisfy { !$0.hasPrefix("cv") })
    }

    @Test("JetBrains Mono : ligatures de code desactivees (le temoin sans reglage, lui, en forme)")
    func noLigatureInMono() throws {
        let samples = ["->", "=>", "!=", "==", "//", "--", "<=", ">=", "===", "::", "&&"]
        for (weight, italic, name) in [
            (HubFont.Weight.regular, false, "JetBrainsMono-Regular"), (.medium, false, "JetBrainsMono-Medium"),
            (.semibold, false, "JetBrainsMono-SemiBold"), (.regular, true, "JetBrainsMono-Italic")
        ] {
            let font = try hubCTFont(.mono, weight: weight, italic: italic)
            let plain = plainCTFont(name)
            for sample in samples { #expect(shaped(sample, font) == nominal(sample, font), "\(name) \(sample)") }
            #expect(samples.contains { shaped($0, plain) != nominal($0, plain) }, "temoin sans ligature : le test ne prouverait rien (\(name))")
        }
    }

    @Test("Chiffres tabulaires : meme chasse pour tous les chiffres sur Inter et Plus Jakarta Sans")
    func tabularDigits() throws {
        for family in [HubFont.Family.ui, .display] {
            let tabular = try hubCTFont(family, weight: .medium, tabular: true)
            let proportional = try hubCTFont(family, weight: .medium)
            let fixed = (0...9).map { width(String(repeating: "\($0)", count: 8), tabular) }
            let free = (0...9).map { width(String(repeating: "\($0)", count: 8), proportional) }
            // Tolerance : les chasses cumulees different seulement par l'arrondi flottant (de l'ordre de 1e-13 pt).
            #expect(spread(fixed) < 0.001, "\(family) : \(fixed)")
            #expect(spread(free) > 1, "\(family) temoin : \(free)")
        }
    }

    @Test("Roles typographiques : tailles et graisses de la SPEC §1.6")
    func roles() {
        let expected: [(HubFont.Style, HubFont.Family, CGFloat, HubFont.Weight)] = [
            (HubFont.largeTitle, .display, 28, .bold), (HubFont.title1, .display, 22, .semibold), (HubFont.title2, .display, 18, .semibold),
            (HubFont.title3, .display, 15, .semibold), (HubFont.headline, .ui, 13, .semibold), (HubFont.body, .ui, 13, .regular),
            (HubFont.prose, .ui, 14, .regular), (HubFont.callout, .ui, 12, .regular), (HubFont.caption, .ui, 11, .medium),
            (HubFont.bubble, .ui, 13.5, .regular), (HubFont.composerInput, .ui, 13.5, .regular), (HubFont.bannerBody, .ui, 12.5, .regular),
            (HubFont.help, .ui, 11.5, .regular), (HubFont.badge, .ui, 11.5, .semibold), (HubFont.miniTag, .ui, 10.5, .semibold),
            (HubFont.alertTitle, .display, 14.5, .semibold), (HubFont.avatarInitial, .display, 13, .bold), (HubFont.keyCap, .ui, 11, .medium),
            (HubFont.code, .mono, 12, .regular), (HubFont.codeMeta, .mono, 11, .regular), (HubFont.sectionLabel, .ui, 11, .semibold),
            (HubFont.wordmark, .display, 28, .bold)
        ]
        for (style, family, size, weight) in expected {
            #expect(style.family == family && style.size == size && style.weight == weight, "\(style)")
        }
        #expect(HubFont.caption.isTabular && !HubFont.body.isTabular)
        #expect(HubFont.sectionLabel.isUppercase && HubFont.sectionLabel.tracking == 0.66)
        #expect(HubFont.largeTitle.tracking == -0.84 && HubFont.title2.tracking == -0.36)
        #expect(HubFont.prose.lineSpacing == 6 && HubFont.code.lineSpacing == 4 && HubFont.body.lineSpacing == 3)
        #expect(HubFont.body.weight(.medium).weight == .medium && HubFont.code.italic().isItalic && HubFont.body.tabular().isTabular)
        #expect(HubFont.inlineCodeRatio == 0.92)
    }
}

/// Verifie que SwiftUI RESPECTE les reglages portes par la `CTFont` (rendu hors ecran, sans fenetre).
@MainActor
@Suite("Polices : rendu SwiftUI")
struct FontRenderingTests {
    private func render(_ text: String, _ font: Font) throws -> (pixels: Data, width: Int) {
        let renderer = ImageRenderer(content: Text(verbatim: text).font(font).foregroundStyle(Color.black).fixedSize())
        renderer.scale = 2
        let image = try #require(renderer.cgImage)
        return (try #require(image.dataProvider?.data) as Data, image.width)
    }

    @Test("Variantes Inter et absence de ligature visibles dans le rendu de Text")
    func featuresReachSwiftUI() throws {
        let inter = HubFont.font(.ui, size: 40)
        #expect(try render("4", inter).pixels != render("4", Font(plainCTFont("Inter-Regular"))).pixels)
        let mono = HubFont.font(.mono, size: 40)
        #expect(try render("!=", mono).pixels != render("!=", Font(plainCTFont("JetBrainsMono-Regular"))).pixels)
        // Temoin : le rendu est deterministe.
        #expect(try render("!=", mono).pixels == render("!=", mono).pixels)
    }

    private func render(_ view: some View) throws -> Data {
        let renderer = ImageRenderer(content: view.foregroundStyle(Color.black).fixedSize())
        renderer.scale = 2
        let image = try #require(renderer.cgImage)
        return try #require(image.dataProvider?.data) as Data
    }

    @Test(".hubFont applique la police du role, ses majuscules, et n'efface pas un reglage de casse herite")
    func hubFontModifier() throws {
        let sample = "Ag 469"
        let applied = try render(Text(verbatim: sample).hubFont(HubFont.headline))
        #expect(applied == (try render(Text(verbatim: sample).font(HubFont.font(HubFont.headline)))))
        #expect(applied != (try render(Text(verbatim: sample).font(.system(size: 13, weight: .semibold)))))
        let label = try render(Text(sample.lowercased()).hubFont(HubFont.sectionLabel))
        #expect(label == (try render(Text(sample.uppercased()).hubFont(HubFont.sectionLabel))))
        let inherited = try render(Text(sample.lowercased()).hubFont(HubFont.headline).textCase(.uppercase))
        #expect(inherited == (try render(Text(sample.uppercased()).hubFont(HubFont.headline))))
    }

    @Test("Chiffres tabulaires dans le rendu : par le role et par hubTabular()")
    func tabularReachesSwiftUI() throws {
        let tabular = HubFont.font(.ui, size: 40, tabular: true)
        #expect(try render("11111111", tabular).width == render("00000000", tabular).width)
        let proportional = HubFont.font(.ui, size: 40)
        #expect(try render("11111111", proportional).width != render("00000000", proportional).width)
        #expect(try render("11111111", proportional.monospacedDigit()).width == render("00000000", proportional.monospacedDigit()).width)
    }
}
