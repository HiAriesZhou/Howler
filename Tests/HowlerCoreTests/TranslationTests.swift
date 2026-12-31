import XCTest
@testable import HowlerCore

final class TranslationTests: XCTestCase {
    func testShortEnglishIsLookupAndEverythingElseIsTranslation() {
        XCTAssertEqual(TranslationRouting.kind(for: "ephemeral"), .lookup)
        XCTAssertEqual(TranslationRouting.kind(for: " New York "), .lookup)
        XCTAssertEqual(TranslationRouting.kind(for: "well-known"), .lookup)
        XCTAssertEqual(TranslationRouting.kind(for: "it's"), .lookup)
        XCTAssertEqual(TranslationRouting.kind(for: "OK"), .lookup)
        XCTAssertEqual(TranslationRouting.kind(for: "hello world!"), .translate)
        XCTAssertEqual(TranslationRouting.kind(for: "Hello."), .translate)
        XCTAssertEqual(TranslationRouting.kind(for: "你好"), .translate)
        XCTAssertEqual(TranslationRouting.kind(for: "hello 世界"), .translate)
        XCTAssertEqual(TranslationRouting.kind(for: "one two three"), .translate)
        XCTAssertEqual(TranslationRouting.kind(for: "hello\nworld"), .translate)
        XCTAssertEqual(TranslationRouting.kind(for: "café"), .translate)
        XCTAssertEqual(TranslationRouting.kind(for: String(repeating: "a", count: 41)), .translate)
        XCTAssertEqual(TranslationRouting.kind(for: "  "), .translate)
    }

    func testPromptsNameOneAmericanIPAAndSwapNativeWithTarget() {
        let lookup = TranslationPrompt.instructions(kind: .lookup, native: "zh-Hans", target: "en", allowsFollowUp: false)
        XCTAssertTrue(lookup.contains("single American English IPA"))
        XCTAssertTrue(lookup.contains("/ɪˈfem.ər.əl/"))
        XCTAssertTrue(lookup.contains("Do not include a British transcription"))
        XCTAssertTrue(lookup.contains("no example sentence"))
        XCTAssertTrue(lookup.contains("zh-Hans"))
        XCTAssertFalse(lookup.contains("asking about the previous result"))

        let translate = TranslationPrompt.instructions(kind: .translate, native: "zh-Hans", target: "fr", allowsFollowUp: true)
        XCTAssertTrue(translate.contains("native language is zh-Hans"))
        XCTAssertTrue(translate.contains("foreign target language is fr"))
        XCTAssertTrue(translate.contains("translate it into fr"))
        XCTAssertTrue(translate.contains("translate it into zh-Hans"))
        XCTAssertTrue(translate.contains("only the translation"))
        XCTAssertTrue(translate.contains("asking about the previous result"))
        XCTAssertFalse(translate.contains("British"))
    }

    func testLookupParseKeepsOneAmericanIPAAndCleanCopyIsTheGloss() {
        let text = "ephemeral /ɪˈfem.ər.əl/\n短暂的；转瞬即逝的\nExample: a brief joy."
        let parsed = TranslationAnswer.lookup(in: text)
        XCTAssertEqual(parsed, TranslationAnswer.Lookup(headword: "ephemeral", ipa: "/ɪˈfem.ər.əl/", gloss: "短暂的；转瞬即逝的"))
        XCTAssertEqual(TranslationAnswer.cleanCopy(text, kind: .lookup), "短暂的；转瞬即逝的")
        XCTAssertFalse(TranslationAnswer.cleanCopy(text, kind: .lookup).contains("/"))
        XCTAssertEqual(
            TranslationAnswer.cleanCopy("  The letter burns after reading. \n", kind: .translate),
            "The letter burns after reading."
        )
    }

    func testTargetLanguageNormalizesKnownNamesAndKeepsFreeText() {
        XCTAssertEqual(TranslationTarget.normalize("  "), "en")
        XCTAssertEqual(TranslationTarget.normalize("English"), "en")
        XCTAssertEqual(TranslationTarget.normalize("français"), "fr")
        XCTAssertEqual(TranslationTarget.normalize("简体中文"), "zh-Hans")
        XCTAssertEqual(TranslationTarget.normalize("Klingon"), "Klingon")
        XCTAssertEqual(TranslationTarget.normalize(String(repeating: "x", count: 50)).count, 40)
        XCTAssertEqual(TranslationTarget.label("ja"), "日本語")
        XCTAssertEqual(TranslationTarget.label("Klingon"), "Klingon")
    }
}
