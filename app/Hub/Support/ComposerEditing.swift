import SwiftUI

/// Edition du champ de saisie : insertion d'un retour a la ligne a la position du curseur (ou a la place de la selection).
enum ComposerEditing {
    struct Result: Equatable {
        var text: String
        /// Decalage (en caracteres) du curseur apres l'insertion.
        var caretOffset: Int
    }

    /// Sans selection connue, le retour a la ligne est ajoute en fin de texte.
    static func insertNewline(in text: String, range: Range<String.Index>?) -> Result {
        let target = range ?? text.endIndex..<text.endIndex
        var edited = text
        edited.replaceSubrange(target, with: "\n")
        return Result(text: edited, caretOffset: text.distance(from: text.startIndex, to: target.lowerBound) + 1)
    }

    /// Variante pour `TextSelection` : selection simple uniquement, tout autre cas retombe sur la fin du texte.
    static func insertNewline(in text: String, selection: TextSelection?) -> (text: String, selection: TextSelection) {
        var range: Range<String.Index>?
        if case .selection(let selected)? = selection?.indices { range = selected }
        let result = insertNewline(in: text, range: range)
        let caret = result.text.index(result.text.startIndex, offsetBy: result.caretOffset)
        return (result.text, TextSelection(insertionPoint: caret))
    }
}
