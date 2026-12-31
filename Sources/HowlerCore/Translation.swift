import Foundation

/// What the letter is for. Asking is the default; translation covers lookup and prose.
public enum LetterPurpose: Equatable, Sendable {
    case ask
    case translate
}

/// Local choice between a dictionary line and a translation. The model is not asked to decide this.
public enum TranslationKind: Equatable, Sendable {
    case lookup
    case translate
}

/// One foreign language a translation may target. The reply language remains the native language.
public enum TranslationTarget {
    public static let defaultsKey = "translationTarget"
    public static let fallback = "en"
    public static let maxLength = 40

    public static let choices: [(code: String, label: String)] = [
        ("en", "English"),
        ("zh-Hans", "简体中文"),
        ("zh-Hant", "繁體中文"),
        ("ja", "日本語"),
        ("ko", "한국어"),
        ("fr", "Français"),
        ("de", "Deutsch"),
        ("es", "Español"),
        ("pt", "Português"),
        ("it", "Italiano"),
        ("ru", "Русский"),
    ]

    /// Empty input becomes English. A known name becomes its code. Anything else is kept, trimmed.
    public static func normalize(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return fallback }
        guard trimmed.unicodeScalars.allSatisfy({ $0.value >= 32 && $0.value != 127 }) else { return fallback }
        if let code = aliases[foldedKey(trimmed)] { return code }
        return String(trimmed.prefix(maxLength))
    }

    public static func label(_ code: String) -> String {
        choices.first { $0.code == code }?.label ?? code
    }

    private static func foldedKey(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en"))
            .replacingOccurrences(of: "_", with: "-")
    }

    private static let aliases: [String: String] = {
        var map: [String: String] = [
            "english": "en", "en": "en", "en-us": "en", "en-gb": "en",
            "chinese": "zh-Hans", "zh": "zh-Hans", "zh-cn": "zh-Hans", "zh-hans": "zh-Hans",
            "简体中文": "zh-Hans", "简体": "zh-Hans",
            "繁体中文": "zh-Hant", "繁体": "zh-Hant", "繁體中文": "zh-Hant", "繁體": "zh-Hant",
            "zh-tw": "zh-Hant", "zh-hk": "zh-Hant", "zh-hant": "zh-Hant",
            "japanese": "ja", "ja": "ja", "日本語": "ja",
            "korean": "ko", "ko": "ko", "한국어": "ko",
            "french": "fr", "fr": "fr", "francais": "fr",
            "german": "de", "de": "de", "deutsch": "de",
            "spanish": "es", "es": "es", "espanol": "es",
            "portuguese": "pt", "pt": "pt", "portugues": "pt",
            "italian": "it", "it": "it", "italiano": "it",
            "russian": "ru", "ru": "ru",
        ]
        for choice in choices {
            map[foldedKey(choice.label)] = choice.code
            map[foldedKey(choice.code)] = choice.code
        }
        return map
    }()
}

public enum TranslationRouting {
    /// A lookup is one or two English words: no line break, no sentence punctuation, no CJK, and not long.
    public static let maxCharacters = 40

    public static func kind(for text: String) -> TranslationKind {
        isLookup(text) ? .lookup : .translate
    }

    public static func isLookup(_ text: String) -> Bool {
        let trimmed = PastedText.normalizedLineEndings(text).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= maxCharacters, !trimmed.contains("\n") else { return false }
        guard !trimmed.unicodeScalars.contains(where: isCJK) else { return false }
        guard !trimmed.contains(where: { terminalPunctuation.contains($0) }) else { return false }
        let words = trimmed.split(whereSeparator: \.isWhitespace).map(String.init)
        guard (1...2).contains(words.count) else { return false }
        return words.allSatisfy(isEnglishWord)
    }

    private static let terminalPunctuation: Set<Character> = [
        ".", "!", "?", ";", ":", ",", "。", "！", "？", "；", "：", "，", "、", "…",
    ]

    private static func isCJK(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x3040...0x30FF, 0x3400...0x9FFF, 0xF900...0xFAFF, 0xAC00...0xD7AF:
            return true
        default:
            return false
        }
    }

    private static func isEnglishWord(_ word: String) -> Bool {
        guard let first = word.first, first.isASCII && first.isLetter else { return false }
        var pendingMark = false
        for character in word {
            if character == "'" || character == "’" || character == "-" {
                if pendingMark { return false }
                pendingMark = true
                continue
            }
            guard character.isASCII, character.isLetter else { return false }
            pendingMark = false
        }
        return !pendingMark
    }
}

public enum TranslationPrompt {
    public static func instructions(
        kind: TranslationKind,
        native: String,
        target: String,
        allowsFollowUp: Bool
    ) -> String {
        let body = switch kind {
        case .lookup:
            """
            Look up the English word or short phrase in <user_question>.
            Reply with exactly two lines and nothing else.
            Line 1: the headword, one space, then a single American English IPA transcription in slashes, for example /ɪˈfem.ər.əl/. Do not include a British transcription, a second pronunciation, or labels such as US or UK.
            Line 2: one short core definition in \(native), with no example sentence and no extra commentary.
            """
        case .translate:
            """
            Translate the text in <user_question>.
            The user's native language is \(native). The foreign target language is \(target).
            If the text is written in \(native), translate it into \(target). Otherwise translate it into \(native).
            Reply with only the translation. No preamble, example, pronunciation, or explanation.
            """
        }
        guard allowsFollowUp else { return body }
        return body + "\nIf the user is asking about the previous result instead of supplying new text, answer that briefly in \(native) using the conversation. Otherwise follow the format above."
    }
}

/// The two-line lookup the letter shows, and the plain text ⌘C should copy.
public enum TranslationAnswer {
    public struct Lookup: Equatable, Sendable {
        public var headword: String
        public var ipa: String
        public var gloss: String

        public init(headword: String, ipa: String, gloss: String) {
            self.headword = headword
            self.ipa = ipa
            self.gloss = gloss
        }
    }

    public static func lookup(in text: String) -> Lookup? {
        let normalized = PastedText.normalizedLineEndings(text)
        let lines = normalized.split(separator: "\n", omittingEmptySubsequences: false)
        guard let index = lines.firstIndex(where: { $0.contains("/") }) else { return nil }
        let line = String(lines[index])
        guard let range = ipaRange(in: line) else { return nil }
        let ipa = String(line[range])
        guard ipa.contains(where: { !$0.isWhitespace && $0 != "/" }) else { return nil }
        let headword = plain(line[..<range.lowerBound])
        let tail = plain(line[range.upperBound...])
        let gloss = tail.isEmpty ? firstGloss(in: lines, after: index) : tail
        guard !headword.isEmpty || !gloss.isEmpty else { return nil }
        return Lookup(headword: headword, ipa: ipa, gloss: gloss)
    }

    public static func cleanCopy(_ text: String, kind: TranslationKind) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        switch kind {
        case .translate:
            return trimmed
        case .lookup:
            if let gloss = lookup(in: trimmed)?.gloss, !gloss.isEmpty { return gloss }
            return strippedLookup(trimmed)
        }
    }

    private static func firstGloss(in lines: [Substring], after index: Int) -> String {
        guard let next = lines.dropFirst(index + 1).first(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }) else {
            return ""
        }
        return plain(next)
    }

    private static func plain(_ raw: some StringProtocol) -> String {
        var text = String(raw)
        text = text.replacingOccurrences(of: "*", with: "")
        text = text.replacingOccurrences(of: "_", with: "")
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let bullets = CharacterSet(charactersIn: "-–—*•:：")
        return trimmed.trimmingCharacters(in: bullets.union(.whitespaces))
    }

    private static func strippedLookup(_ text: String) -> String {
        guard let range = ipaRange(in: text) else { return text }
        var remainder = text
        remainder.removeSubrange(range)
        let gloss = remainder
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { plain($0) }
            .filter { !$0.isEmpty }
            .drop { isHeadwordToken($0) }
            .joined(separator: "\n")
        return gloss.isEmpty ? text.trimmingCharacters(in: .whitespacesAndNewlines) : gloss
    }

    private static func isHeadwordToken(_ text: String) -> Bool {
        TranslationRouting.isLookup(text) && !text.contains(" ")
    }

    /// The first `/.../` run. A slash inside the transcription ends it; dictionary IPA does not need one.
    private static func ipaRange(in text: String) -> Range<String.Index>? {
        guard let open = text.firstIndex(of: "/") else { return nil }
        let after = text.index(after: open)
        guard after < text.endIndex, let close = text[after...].firstIndex(of: "/") else { return nil }
        let body = text[after..<close]
        guard (1...80).contains(body.count), body.contains(where: { !$0.isWhitespace }) else { return nil }
        return open..<text.index(after: close)
    }
}
