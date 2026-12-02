import Foundation

/// Fichiers du depot lus par les tests, localises depuis ce fichier source (`#filePath`). Absents : le test ECHOUE, il n'est pas saute.
enum RepositoryFiles {
    /// app/HubDesign (ce fichier : Tests/HubDesignTests/Support/RepositoryFiles.swift).
    static let package = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    static let app = package.deletingLastPathComponent()
    static let charter = app.deletingLastPathComponent().appending(path: "design/charte", directoryHint: .isDirectory)

    static let tokensCSS = charter.appending(path: "tokens.css")
    static let stylesCSS = charter.appending(path: "styles.css")
    static let fontSources = charter.appending(path: "fonts", directoryHint: .isDirectory)
    static let appAccentColor = app.appending(path: "Hub/Assets.xcassets/AccentColor.colorset/Contents.json")

    static func text(_ url: URL) throws -> String {
        try String(contentsOf: url, encoding: .utf8)
    }
}
