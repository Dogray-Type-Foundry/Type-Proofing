import Foundation

/// Systematic (non-vocabulary) Arabic proof texts: the character overview,
/// the base × mark matrix, and the lam-alef/ligature set.
enum ArabicTables {

    // MARK: - Joining types

    enum Joining { case dual, right, none }

    /// Right-joining letters (Unicode Joining_Type=R), plus the U+FEFB
    /// lam-alef ligature the Arabic template carries.
    private static let rightJoining: [ClosedRange<UInt32>] = [
        0x0622...0x0625, 0x0627...0x0627, 0x0629...0x0629, 0x062F...0x0632,
        0x0648...0x0648, 0x0671...0x0673, 0x0675...0x0677, 0x0688...0x0699,
        0x06C0...0x06C0, 0x06C3...0x06CB, 0x06CD...0x06CD, 0x06CF...0x06CF,
        0x06D2...0x06D3, 0x06D5...0x06D5, 0x06EE...0x06EF, 0x0759...0x075B,
        0x076B...0x076C, 0x0771...0x0771, 0x0773...0x0774, 0x0778...0x0779,
        0x0870...0x0882, 0x088E...0x088E, 0x08AA...0x08AC, 0x08AE...0x08AE,
        0x08B1...0x08B2, 0x08B9...0x08B9, 0xFEFB...0xFEFB,
    ]

    /// Non-joining (U) and join-causing (C, tatweel) letters: shown alone.
    private static let nonJoining: Set<UInt32> = [
        0x0621, 0x0640, 0x0674, 0x06E5, 0x06E6, 0x0883, 0x0884, 0x0885, 0x0887, 0x08AD, 0x08C9,
    ]

    /// Every other Arabic letter is dual-joining.
    static func joining(of char: Character) -> Joining {
        let value = char.unicodeScalars.first!.value
        if nonJoining.contains(value) { return .none }
        if rightJoining.contains(where: { $0.contains(value) }) { return .right }
        return .dual
    }

    /// A letter of the Arabic blocks proper. Presentation forms (U+FB50 and
    /// up) are compatibility duplicates of the shaped glyphs — only the
    /// template's lam-alef ligature is kept.
    private static func isLetter(_ char: Character) -> Bool {
        let scalar = char.unicodeScalars.first!
        if scalar.value >= 0xFB50 { return scalar.value == 0xFEFB }
        switch scalar.properties.generalCategory {
        case .otherLetter, .modifierLetter: return true
        default: return false
        }
    }

    /// The charset strings hold one code point per character; iterating them
    /// as Characters would fuse combining marks into their neighbours.
    // MARK: - Alphabets

    /// The letters each WordSiv Arabic-script vocabulary is written with, in
    /// alphabetical order. Arabic and Farsi keep the templates in
    /// CharacterCategorizer; these were checked against the vocabularies'
    /// own letter frequencies.
    static let alphabets: [String: String] = [
        "ary": "ءاأإآبپتثجحخدذرزسشصضطظعغفڤقكڭݣلمنهةوؤىيئ",
        "azb": "اآبپتثجچحخدذرزژسشصضطظعغفقکگلمنوؤۇۆهیئ",
        "ckb": "ئابپتجچحخدرڕزژسشعغفڤقکگلڵمنوۆھەیێ",
        "glk": "اآأبپتثجچحخدذرزژسشصضطظعغفقکگلمنوؤۊهيیئ",
        "ks": "اآأٲبپتٹثجچحخدڈذرڑزژسشصضطظعغفقکگلمنںوؤۄۆہھیؠےئ",
        "mzn": "اآبپتثجچحخدذرزژسشصضطظعغفقکگلمنوهیئ",
        "pnb": "اآبپتٹثجچحخدڈذرڑزژسشصضطظعغفقکگلمنݨںوؤہھیئے",
        "ps": "اآبپتټثجچځڅحخدډذرړزژږسشښصضطظعغفقکګلمنڼوهيېیۍئ",
        "sd": "اآبٻڀتٿٽٺثپجڄڃچڇحخدڌڏڊڍذرڙزسشصضطظعغفڦقڪکگڳڱلمنڻوهھءيئ",
        "ug": "اەبپتجچخدرزژسشغفقكگڭلمنھوۇۆۈۋېىيئ",
        "ur": "اآبپتٹثجچحخدڈذرڑزژسشصضطظعغفقکگلمنںوؤہھءیئے",
    ]

    /// A language's alphabet as far as the font has it: the letters a
    /// Structured Text proof gives a line each.
    static func alphabet(for language: String, cat: CharacterCategories) -> String {
        switch language {
        case "ar": return cat.ar
        case "fa": return cat.fa.isEmpty ? cat.ar : cat.fa
        default:
            let inFont = Set(characters(cat.arabTyped))
            return String(characters(alphabets[language] ?? "").filter(inFont.contains))
        }
    }

    private static func characters(_ text: String) -> [Character] {
        text.unicodeScalars.map(Character.init)
    }

    // MARK: - Character overview

    /// Every Arabic-script character of the font: letters alone and joined,
    /// then marks on a carrier, numerals, and punctuation/symbols.
    static func characterOverview(arabTyped: String, fullCharacterSet: String) -> String {
        let carrier = markCarrier(in: fullCharacterSet)
        var letters = "", marks = "", numerals = "", punctuation = ""

        for char in characters(arabTyped) {
            let scalar = char.unicodeScalars.first!
            if isLetter(char) {
                switch joining(of: char) {
                case .dual: letters += "\(char) \(char)\(char)\(char) "
                case .right: letters += "\(char) ب\(char) "
                case .none: letters += "\(char) "
                }
                continue
            }
            if scalar.value >= 0xFB50 { continue }
            switch scalar.properties.generalCategory {
            case .nonspacingMark, .spacingMark, .enclosingMark:
                marks += "\(carrier)\(char) "
            case .decimalNumber, .otherNumber, .letterNumber:
                numerals += "\(char) "
            case .format, .control, .unassigned, .privateUse, .surrogate:
                continue
            default:
                punctuation += "\(char) "
            }
        }

        return [letters, marks, numerals, punctuation]
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }

    /// Marks need something to sit on: the dotted circle when the font has
    /// one, otherwise a tatweel.
    private static func markCarrier(in charset: String) -> String {
        charset.unicodeScalars.contains("\u{25CC}") ? "\u{25CC}" : "\u{0640}"
    }

    // MARK: - Mark combinations

    private static let vowelMarks: [Character] = [
        "\u{064E}", "\u{064F}", "\u{0650}", "\u{064B}", "\u{064C}", "\u{064D}",
    ]
    private static let shadda: Character = "\u{0651}"
    private static let otherMarks: [Character] = ["\u{0652}", "\u{0670}"]

    /// One line per letter: each vowel mark, sukun, shadda, superscript alef
    /// and shadda+vowel pair, on the letter alone and in its joined forms.
    /// `letters` is the Arabic + Farsi template set — every encoded letter
    /// of an extended font would run to dozens of pages.
    static func markCombinations(letters: String, arabTyped: String) -> String {
        let available = Set(characters(arabTyped))
        var sequences = (vowelMarks + otherMarks + [shadda])
            .filter { available.contains($0) }
            .map { String($0) }
        if available.contains(shadda) {
            sequences += vowelMarks.filter { available.contains($0) }.map { "\(shadda)\($0)" }
        }
        if sequences.isEmpty { return "" }

        var result = ""
        for char in characters(letters) where char != "\u{FEFB}" {
            let kind = joining(of: char)
            if kind == .none { continue }
            for marks in sequences {
                let cluster = "\(char)\(marks)"
                result += kind == .dual
                    ? "\(cluster) \(cluster)\(cluster)\(cluster) "
                    : "\(cluster) ب\(cluster) "
            }
            result += "\n"
        }
        return result
    }

    // MARK: - Lam-alef & ligatures

    private static let allahWords = ["الله", "لله", "بالله", "والله", "فلله", "تالله"]

    /// Letter pairs traditional Arabic designs commonly ligate.
    private static let ligaturePairs: [(first: String, second: String)] = [
        ("ل", "جحخمهيى"),
        ("بتني", "جحمرنيى"),
        ("ف", "يى"),
        ("م", "جحخم"),
        ("س", "جحخم"),
        ("ك", "الم"),
        ("ع", "جم"),
    ]

    /// Lam-alef in every alef variant, the Allah ligature, encoded word
    /// ligatures, then common ligating pairs — each pair standing alone and
    /// after a joining letter. A curated set: it does not read the font's
    /// own ligature tables.
    static func ligatures(fullCharacterSet: String) -> String {
        let available = Set(characters(fullCharacterSet))
        func has(_ text: String) -> Bool { text.allSatisfy { available.contains($0) } }
        func pair(_ text: String) -> String { "\(text) ب\(text) " }
        var lines: [String] = []

        let lamAlef = "اأإآٱ".map { "ل\($0)" }.filter(has).map(pair).joined()
        if !lamAlef.isEmpty { lines.append(lamAlef) }

        var allah = allahWords.filter(has).joined(separator: " ")
        if available.contains("\u{FDF2}") { allah += " \u{FDF2}" }
        if !allah.isEmpty { lines.append(allah) }

        let wordLigatures = (0xFDF0...0xFDFD)
            .compactMap { Unicode.Scalar($0).map(Character.init) }
            .filter { $0 != "\u{FDF2}" && available.contains($0) }
            .map { String($0) }
            .joined(separator: " ")
        if !wordLigatures.isEmpty { lines.append(wordLigatures) }

        for group in ligaturePairs {
            var line = ""
            for first in group.first {
                for second in group.second where has("\(first)\(second)") {
                    line += pair("\(first)\(second)")
                }
            }
            if !line.isEmpty { lines.append(line) }
        }
        return lines.joined(separator: "\n")
    }
}
