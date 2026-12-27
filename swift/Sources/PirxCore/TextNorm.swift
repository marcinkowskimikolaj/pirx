import Foundation

// ---------------------------------------------------------------------------
// TextNorm — normalisation shared by WER, exact match and intent match
// ---------------------------------------------------------------------------

/// Single-word number words, as `say` reads them and ASR may write them back.
let NUMBER_WORDS: [String: String] = [
    "zero": "0", "one": "1", "two": "2", "three": "3", "four": "4", "five": "5",
    "six": "6", "seven": "7", "eight": "8", "nine": "9", "ten": "10",
    "eleven": "11", "twelve": "12", "thirteen": "13", "fourteen": "14",
    "fifteen": "15", "sixteen": "16", "seventeen": "17", "eighteen": "18",
    "nineteen": "19", "twenty": "20", "thirty": "30", "forty": "40",
    "fifty": "50", "sixty": "60", "seventy": "70", "eighty": "80",
    "ninety": "90", "oh": "0",
]

/// Normalise a transcript or command for comparison:
/// - lowercase; every non-alphanumeric character becomes a space
/// - number words become digits ("press seven" → "press 7"), including
///   compounds ("twenty one" → "21")
/// - collapse whitespace
public func normalizeText(_ text: String) -> String {
    let lowered = text.lowercased()
    var tokens: [String] = []
    for character in lowered {
        if character.isLetter || character.isNumber {
            tokens.append(String(character))
        } else {
            tokens.append(" ")
        }
    }
    let words = tokens.joined().split(separator: " ", omittingEmptySubsequences: true).map(String.init)
    var out = [String]()
    var index = 0
    while index < words.count {
        let word = words[index]
        if let digit = NUMBER_WORDS[word] {
            // Compound tens: "twenty one" → "21".
            if Int(word) != nil && index + 1 < words.count,
               let next = NUMBER_WORDS[words[index + 1]],
               digit == "20" || digit == "30" || digit == "40" || digit == "50"
                   || digit == "60" || digit == "70" || digit == "80" || digit == "90",
               let unit = Int(next), unit > 0, unit < 10 {
                out.append(String(Int(digit)! + unit))
                index += 2
                continue
            }
            out.append(digit)
            index += 1
            continue
        }
        out.append(word)
        index += 1
    }
    return out.joined(separator: " ")
}

/// A clock that never goes back, in milliseconds.
public func uptimeMs() -> Double {
    var info = mach_timebase_info_data_t()
    mach_timebase_info(&info)
    return Double(mach_absolute_time()) * Double(info.numer) / Double(info.denom) / 1_000_000
}
