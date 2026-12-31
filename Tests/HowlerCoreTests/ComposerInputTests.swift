import XCTest
@testable import HowlerCore

final class ComposerInputTests: XCTestCase {
    func testShiftAndOptionReturnInsertNewline() {
        for keyCode in [ComposerInput.returnKeyCode, ComposerInput.keypadEnterKeyCode] {
            XCTAssertTrue(ComposerInput.insertsNewline(keyCode: keyCode, modifiers: .shift, isComposing: false))
            XCTAssertTrue(ComposerInput.insertsNewline(keyCode: keyCode, modifiers: .option, isComposing: false))
        }
    }

    func testPlainReturnAndOtherModifiersDoNotInterceptForNewline() {
        for keyCode in [ComposerInput.returnKeyCode, ComposerInput.keypadEnterKeyCode] {
            XCTAssertFalse(ComposerInput.insertsNewline(keyCode: keyCode, modifiers: [], isComposing: false))
            XCTAssertFalse(ComposerInput.insertsNewline(keyCode: keyCode, modifiers: .command, isComposing: false))
            XCTAssertFalse(ComposerInput.insertsNewline(keyCode: keyCode, modifiers: .control, isComposing: false))
            XCTAssertFalse(ComposerInput.insertsNewline(keyCode: keyCode, modifiers: [.shift, .option], isComposing: false))
            XCTAssertFalse(ComposerInput.insertsNewline(keyCode: keyCode, modifiers: [.shift, .command], isComposing: false))
        }
        XCTAssertFalse(ComposerInput.insertsNewline(keyCode: 49, modifiers: .shift, isComposing: false))
    }

    func testIMECompositionKeepsReturnShortcuts() {
        XCTAssertFalse(ComposerInput.insertsNewline(keyCode: ComposerInput.returnKeyCode, modifiers: .shift, isComposing: true))
        XCTAssertFalse(ComposerInput.insertsNewline(keyCode: ComposerInput.returnKeyCode, modifiers: .option, isComposing: true))
        XCTAssertFalse(ComposerInput.insertsNewline(keyCode: ComposerInput.keypadEnterKeyCode, modifiers: .shift, isComposing: true))
    }

    func testSubmissionTextPreservesInlineNewlinesAndNormalizesLineEndings() {
        XCTAssertEqual(ComposerInput.submissionText(from: "First line\nSecond line"), "First line\nSecond line")
        XCTAssertEqual(ComposerInput.submissionText(from: "First line\n\nThird line"), "First line\n\nThird line")
        XCTAssertEqual(ComposerInput.submissionText(from: "  First\r\nSecond\rThird  \n"), "First\nSecond\nThird")
        XCTAssertEqual(ComposerInput.submissionText(from: "One\u{2028}Two\u{2029}Three\u{0085}Four"), "One\nTwo\nThree\nFour")
        XCTAssertEqual(ComposerInput.submissionText(from: "\n  \r\n\t "), "")
    }
}
