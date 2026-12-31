import XCTest
@testable import HowlerCore

final class ComposerInputTests: XCTestCase {
    func testShiftAndOptionReturnInsertNewline() {
        for keyCode in [ComposerReturnKey.returnKeyCode, ComposerReturnKey.keypadEnterKeyCode] {
            XCTAssertTrue(ComposerReturnKey.insertsNewline(keyCode: keyCode, modifiers: .shift, isComposing: false))
            XCTAssertTrue(ComposerReturnKey.insertsNewline(keyCode: keyCode, modifiers: .option, isComposing: false))
        }
    }

    func testPlainReturnAndOtherModifiersDoNotInterceptForNewline() {
        for keyCode in [ComposerReturnKey.returnKeyCode, ComposerReturnKey.keypadEnterKeyCode] {
            XCTAssertFalse(ComposerReturnKey.insertsNewline(keyCode: keyCode, modifiers: [], isComposing: false))
            XCTAssertFalse(ComposerReturnKey.insertsNewline(keyCode: keyCode, modifiers: .command, isComposing: false))
            XCTAssertFalse(ComposerReturnKey.insertsNewline(keyCode: keyCode, modifiers: .control, isComposing: false))
            XCTAssertFalse(ComposerReturnKey.insertsNewline(keyCode: keyCode, modifiers: [.shift, .option], isComposing: false))
            XCTAssertFalse(ComposerReturnKey.insertsNewline(keyCode: keyCode, modifiers: [.shift, .command], isComposing: false))
        }
        XCTAssertFalse(ComposerReturnKey.insertsNewline(keyCode: 49, modifiers: .shift, isComposing: false))
    }

    func testIMECompositionKeepsReturnShortcuts() {
        XCTAssertFalse(ComposerReturnKey.insertsNewline(keyCode: ComposerReturnKey.returnKeyCode, modifiers: .shift, isComposing: true))
        XCTAssertFalse(ComposerReturnKey.insertsNewline(keyCode: ComposerReturnKey.returnKeyCode, modifiers: .option, isComposing: true))
        XCTAssertFalse(ComposerReturnKey.insertsNewline(keyCode: ComposerReturnKey.keypadEnterKeyCode, modifiers: .shift, isComposing: true))
    }

    func testSubmissionTextPreservesInlineNewlinesAndNormalizesLineEndings() {
        XCTAssertEqual(ComposerReturnKey.submissionText(from: "First line\nSecond line"), "First line\nSecond line")
        XCTAssertEqual(ComposerReturnKey.submissionText(from: "First line\n\nThird line"), "First line\n\nThird line")
        XCTAssertEqual(ComposerReturnKey.submissionText(from: "  First\r\nSecond\rThird  \n"), "First\nSecond\nThird")
        XCTAssertEqual(ComposerReturnKey.submissionText(from: "\n  \r\n\t "), "")
    }
}
