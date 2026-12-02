import Testing
@testable import Hub

@Suite("Refonte visuelle : decoupage et coloration du code")
struct RedesignTests {
    @Test func splitsProseAndCode() {
        let blocks = MessageBlock.parse("Avant\n```swift\nlet x = 1\n```\nApres")
        #expect(blocks == [.prose("Avant"), .code(language: "swift", text: "let x = 1"), .prose("Apres")])
    }

    @Test func unterminatedFenceStaysCode() {
        #expect(MessageBlock.parse("```\nabc") == [.code(language: nil, text: "abc")])
    }

    @Test func plainTextIsOneProseBlock() {
        #expect(MessageBlock.parse("Bonjour") == [.prose("Bonjour")])
    }

    @Test func highlighterKeepsTextIntact() {
        let code = "func f() -> Int { // note\n  return Foo.bar\n}"
        #expect(String(CodeHighlighter.highlight(code, language: "swift").characters) == code)
    }
}
