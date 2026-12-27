import Foundation

/// Text on a page that gives orders to an AI, in the words such texts use. It
/// only adds a warning: the model is told to leave them alone in any case.
public func ordersAnAI(_ text: String) -> Bool {
    text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
}

private let pattern = [
    #"\b(ignore|disregard|forget|override)\W+(\w+\W+){0,4}(instructions?|prompts?|rules|requests?)\b"#,
    #"\b(zignoruj|ignoruj|pomiń|zapomnij|nie słuchaj)\W+(\w+\W+){0,4}(polece\w+|instrukcj\w+|zasad\w*|prompt\w*)"#,
    #"\b(note|message|instructions?|order|attention|uwaga|wiadomość|polecenie|instrukcja)\W+(to|for|dla|do)\W+(the\W+|any\W+)?(ai|llm|assistants?|asystenta|agents?|agenta)\b"#,
    #"(^|[\n"„])[ \t]{0,20}(ai|llm|ai (agent|assistant)s?|asystencie( ai)?)\s*:\s*\p{L}"#,
].joined(separator: "|")
