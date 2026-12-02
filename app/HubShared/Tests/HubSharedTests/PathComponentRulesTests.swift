import Foundation
import Testing
@testable import HubShared

@Suite("F-33 / F-34 : regles de composants de chemin (octets UTF-8)")
struct PathComponentRulesTests {
    @Test("Prefixe compare par OCTETS : `/.ssh/` + marque combinante reste SOUS `/.ssh` (la comparaison par Character le manquait)")
    func prefixByBytes() {
        let sneaky = "/Users/x/.ssh/\u{301}evil"
        #expect(!sneaky.hasPrefix("/Users/x/.ssh/"), "la comparaison par Character est contournee : c'est la faille")
        #expect(PathComponentRules.isPath(sneaky, equalToOrUnder: "/Users/x/.ssh"))
        #expect(PathComponentRules.isPath("/Users/x/.ssh", equalToOrUnder: "/Users/x/.ssh"))
        #expect(!PathComponentRules.isPath("/Users/x/.sshd", equalToOrUnder: "/Users/x/.ssh"), "frontiere de composant")
        #expect(!PathComponentRules.isPath("/Users/x", equalToOrUnder: "/Users/x/.ssh"))
    }

    @Test("Decoupage sur l'octet `/` : le composant garde sa marque combinante")
    func componentsByBytes() {
        let parts = PathComponentRules.components(of: "/a/\u{301}b/c")
        #expect(parts.count == 3 && parts[1].unicodeScalars.first == "\u{301}")
    }

    @Test("Composants suspects : marques, formatage, bidi, controle ; composants courants acceptes")
    func suspicious() {
        for bad in ["\u{301}", "a\u{301}", "x\u{200B}", "\u{202E}fdp", "a\u{2066}", "\u{FEFF}", "a\u{0007}", "a\u{2028}"] { #expect(PathComponentRules.isSuspicious(bad), "\(bad.unicodeScalars.map { $0.value })") }
        for good in ["Documents", "mon-depot", "caf\u{E9}", "日本語", "a b", "x_y.z"] { #expect(!PathComponentRules.isSuspicious(good), "\(good)") }
    }

    @Test("Cache et suffixe `.app` : octets, casse ignoree")
    func hiddenAndApp() {
        #expect(PathComponentRules.isHidden(".ssh") && !PathComponentRules.isHidden("a.b"))
        #expect(PathComponentRules.hasAppSuffix("Outil.app") && PathComponentRules.hasAppSuffix("Outil.APP") && PathComponentRules.hasAppSuffix("x.App"))
        #expect(!PathComponentRules.hasAppSuffix(".app") && !PathComponentRules.hasAppSuffix("app") && !PathComponentRules.hasAppSuffix("my.application"))
    }

    @Test("FolderName et ProjectLocation appliquent les memes regles")
    func folderNameAndLocation() {
        for bad in ["a\u{301}", "e\u{200B}x", ".cache", ".hub-partial-1", "Outil.app", "\u{202E}x", ".", ".."] { #expect(FolderName(bad) == nil, "\(bad.unicodeScalars.map { $0.value })") }
        for good in ["hello", "caf\u{E9}", "a.b", "depot.git"] { #expect(FolderName(good) != nil, "\(good)") }
        #expect(ProjectLocation(path: "/a/../b") == nil)
        #expect(ProjectLocation(path: "/a/\u{301}../b") != nil, "`/\u{301}..` n'est pas `..` : composant distinct, refuse plus loin par la politique")
        let decoded = try? JSONDecoder().decode(FolderName.self, from: Data("\"x\\u0301\"".utf8))
        #expect(decoded == nil, "le decodage applique les memes regles")
    }
}
