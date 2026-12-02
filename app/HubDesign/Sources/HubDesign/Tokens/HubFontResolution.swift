import CoreText
import Foundation
import SwiftUI
import os

extension HubFont {
    // MARK: - Faces embarquees

    /// Face fournie dans `Resources/Fonts` (voir design/charte/fonts/PROVENANCE.md).
    struct Face: Sendable, Hashable {
        let family: Family
        let postScriptName: String
        let weight: Weight
        let isItalic: Bool
    }

    static let bundledFaces: [Face] = [
        Face(family: .display, postScriptName: "PlusJakartaSans-Medium", weight: .medium, isItalic: false),
        Face(family: .display, postScriptName: "PlusJakartaSans-SemiBold", weight: .semibold, isItalic: false),
        Face(family: .display, postScriptName: "PlusJakartaSans-Bold", weight: .bold, isItalic: false),
        Face(family: .ui, postScriptName: "Inter-Regular", weight: .regular, isItalic: false),
        Face(family: .ui, postScriptName: "Inter-Medium", weight: .medium, isItalic: false),
        Face(family: .ui, postScriptName: "Inter-SemiBold", weight: .semibold, isItalic: false),
        Face(family: .ui, postScriptName: "Inter-Bold", weight: .bold, isItalic: false),
        Face(family: .ui, postScriptName: "Inter-Italic", weight: .regular, isItalic: true),
        Face(family: .ui, postScriptName: "Inter-SemiBoldItalic", weight: .semibold, isItalic: true),
        Face(family: .mono, postScriptName: "JetBrainsMono-Regular", weight: .regular, isItalic: false),
        Face(family: .mono, postScriptName: "JetBrainsMono-Medium", weight: .medium, isItalic: false),
        Face(family: .mono, postScriptName: "JetBrainsMono-SemiBold", weight: .semibold, isItalic: false),
        Face(family: .mono, postScriptName: "JetBrainsMono-Italic", weight: .regular, isItalic: true)
    ]

    /// Face la plus proche, selon la regle de CSS `font-weight` (aucune graisse ni italique synthetique). Sans italique dans la
    /// famille (display), les romaines sont retenues.
    static func face(_ family: Family, weight: Weight, italic: Bool) -> Face? {
        let inFamily = bundledFaces.filter { $0.family == family }
        let styled = inFamily.filter { $0.isItalic == italic }
        let candidates = styled.isEmpty ? inFamily.filter { !$0.isItalic } : styled
        let target = weight.rawValue
        func rank(_ face: Face) -> (Int, Int) {
            let value = face.weight.rawValue
            if value == target { return (0, 0) }
            if (400...500).contains(target) {
                if value > target, value <= 500 { return (1, value - target) }
                if value < target { return (2, target - value) }
                return (3, value - target)
            }
            if target < 400 { return value < target ? (1, target - value) : (2, value - target) }
            return value > target ? (1, value - target) : (2, target - value)
        }
        return candidates.min { rank($0) < rank($1) }
    }

    // MARK: - Enregistrement (portee processus)

    /// Bilan de l'enregistrement : noms de fichiers seulement (aucun chemin).
    public struct RegistrationReport: Sendable, Equatable {
        public let registered: [String]
        public let failed: [String]
    }

    /// Enregistre les polices embarquees pour CE processus uniquement (rien n'est installe sur le Mac). Idempotent : execute une
    /// seule fois. A appeler au lancement ; la resolution l'appelle aussi (apercus, tests).
    @discardableResult
    public static func registerBundledFonts() -> RegistrationReport { registration }

    private static let registration: RegistrationReport = {
        var registered: [String] = []
        var failed: [String] = []
        for url in bundledFontFiles() {
            var error: Unmanaged<CFError>?
            if CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error) {
                registered.append(url.lastPathComponent)
            } else if let failure = error?.takeRetainedValue(), CFErrorGetCode(failure) == CTFontManagerError.alreadyRegistered.rawValue {
                registered.append(url.lastPathComponent)
            } else {
                failed.append(url.lastPathComponent)
            }
        }
        return RegistrationReport(registered: registered, failed: failed)
    }()

    /// Dossier des polices dans le bundle de ressources du package.
    static var fontsDirectory: URL? { Bundle.module.url(forResource: "Fonts", withExtension: nil) }

    static func bundledFontFiles() -> [URL] {
        guard let directory = fontsDirectory,
              let enumerator = FileManager.default.enumerator(at: directory, includingPropertiesForKeys: nil) else { return [] }
        return enumerator.compactMap { $0 as? URL }
            .filter { $0.pathExtension.lowercased() == "ttf" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    // MARK: - Reglages OpenType

    /// Inter : variantes de la charte (`cv02 cv03 cv04 cv11`), a elle seule (dans JetBrains Mono les memes etiquettes designent
    /// d'autres glyphes). JetBrains Mono : ligatures de code desactivees. Chiffres tabulaires : `tnum` (la mono l'est deja).
    static func featureSettings(_ family: Family, tabular: Bool) -> [String: Int] {
        var features: [String: Int] = [:]
        switch family {
        case .ui: features = ["cv02": 1, "cv03": 1, "cv04": 1, "cv11": 1]
        case .mono: features = ["calt": 0, "liga": 0, "clig": 0]
        case .display: break
        }
        if tabular, family != .mono { features["tnum"] = 1 }
        return features
    }

    /// `nil` si la face n'est pas disponible : CoreText substituerait sinon une autre police en silence.
    static func makeCTFont(postScriptName: String, size: CGFloat, features: [String: Int]) -> CTFont? {
        let settings: [[String: Any]] = features.sorted { $0.key < $1.key }.map {
            [kCTFontOpenTypeFeatureTag as String: $0.key, kCTFontOpenTypeFeatureValue as String: $0.value]
        }
        let attributes: [String: Any] = [
            kCTFontNameAttribute as String: postScriptName,
            kCTFontFeatureSettingsAttribute as String: settings
        ]
        let descriptor = CTFontDescriptorCreateWithAttributes(attributes as CFDictionary)
        let font = CTFontCreateWithFontDescriptor(descriptor, size, nil)
        guard CTFontCopyPostScriptName(font) as String == postScriptName else { return nil }
        return font
    }

    // MARK: - Familles utilisables

    /// Une famille n'est utilisee que si TOUTES ses faces sont enregistrees et se resolvent par leur nom PostScript ; sinon toute la
    /// famille bascule sur le repli systeme (SPEC §1.6, point 3 : jamais un melange de polices au sein d'une famille).
    static func usableFamilies(failedFiles: [String], resolves: (String) -> Bool) -> Set<Family> {
        Set(Family.allCases.filter { family in
            bundledFaces.filter { $0.family == family }
                .allSatisfy { !failedFiles.contains("\($0.postScriptName).ttf") && resolves($0.postScriptName) }
        })
    }

    /// Calcule une fois par processus ; l'echec est journalise, jamais presente a l'utilisateur.
    private static let usable: Set<Family> = {
        let families = usableFamilies(failedFiles: registerBundledFonts().failed) {
            makeCTFont(postScriptName: $0, size: 12, features: [:]) != nil
        }
        let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "HubDesign", category: "HubDesign.fonts")
        for family in Family.allCases where !families.contains(family) {
            logger.error("Police de la charte indisponible (\(family.familyName, privacy: .public)) : repli systeme.")
        }
        return families
    }()

    /// Vrai si la police de la charte est utilisee pour cette famille (faux : repli systeme).
    public static func isBundled(_ family: Family) -> Bool { usable.contains(family) }

    // MARK: - Resolution

    enum Resolution {
        case bundled(CTFont)
        /// Repli systeme : la chasse fixe, la graisse et l'italique demandes sont conserves.
        case system(Font)
    }

    /// `usableOverride` : simulation d'un echec par les tests.
    static func resolve(_ family: Family, size: CGFloat, weight: Weight, italic: Bool, tabular: Bool,
                        usableOverride: Set<Family>? = nil) -> Resolution {
        if (usableOverride ?? usable).contains(family),
           let face = face(family, weight: weight, italic: italic),
           let font = makeCTFont(postScriptName: face.postScriptName, size: size, features: featureSettings(family, tabular: tabular)) {
            return .bundled(font)
        }
        var font = Font.system(size: size, weight: weight.system, design: family == .mono ? .monospaced : .default)
        if italic { font = font.italic() }
        if tabular { font = font.monospacedDigit() }
        return .system(font)
    }

    /// Police de la charte a taille FIXE ; pour suivre la mise a l'echelle, passer une taille `@ScaledMetric` ou utiliser `.hubFont`.
    public static func font(_ family: Family, size: CGFloat, weight: Weight = .regular, italic: Bool = false, tabular: Bool = false) -> Font {
        switch resolve(family, size: size, weight: weight, italic: italic, tabular: tabular) {
        case .bundled(let font): Font(font)
        case .system(let font): font
        }
    }

    /// Police d'un role. `size` : taille deja mise a l'echelle par l'appelant (defaut : taille de la charte).
    public static func font(_ style: Style, size: CGFloat? = nil) -> Font {
        font(style.family, size: size ?? style.size, weight: style.weight, italic: style.isItalic, tabular: style.isTabular)
    }
}
