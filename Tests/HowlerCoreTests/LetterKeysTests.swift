import XCTest
@testable import HowlerCore

final class LetterKeysTests: XCTestCase {
    func testTabTogglesOnlyFromTheComposerAndNotWhileComposing() {
        XCTAssertEqual(action(keyCode: LetterKeys.tabKeyCode, modifiers: [], composerFocused: true), .toggleMode)
        XCTAssertNil(action(keyCode: LetterKeys.tabKeyCode, modifiers: [], composerFocused: false))
        XCTAssertNil(action(keyCode: LetterKeys.tabKeyCode, modifiers: .shift, composerFocused: true))
        XCTAssertNil(action(keyCode: LetterKeys.tabKeyCode, modifiers: [], isComposing: true, composerFocused: true))
    }

    func testCommandReturnCopiesAndConcealsOnlyAFinishedAnswer() {
        XCTAssertEqual(
            action(keyCode: ComposerInput.returnKeyCode, modifiers: .command, hasFinishedAnswer: true),
            .copyAndConceal
        )
        XCTAssertEqual(
            action(keyCode: ComposerInput.keypadEnterKeyCode, modifiers: .command, hasFinishedAnswer: true),
            .copyAndConceal
        )
        XCTAssertNil(action(keyCode: ComposerInput.returnKeyCode, modifiers: .command, hasFinishedAnswer: false))
        XCTAssertNil(action(keyCode: ComposerInput.returnKeyCode, modifiers: .command, hasFinishedAnswer: true, isStreaming: true))
        XCTAssertNil(action(keyCode: ComposerInput.returnKeyCode, modifiers: [.command, .shift], hasFinishedAnswer: true))
        XCTAssertNil(action(keyCode: ComposerInput.returnKeyCode, modifiers: .command, isComposing: true, hasFinishedAnswer: true))
    }

    func testCommandCCopiesTheResultUnlessTextIsSelected() {
        XCTAssertEqual(action(keyCode: LetterKeys.cKeyCode, modifiers: .command, hasFinishedAnswer: true), .copyLatest)
        XCTAssertNil(action(keyCode: LetterKeys.cKeyCode, modifiers: .command, hasTextSelection: true, hasFinishedAnswer: true))
        XCTAssertNil(action(keyCode: LetterKeys.cKeyCode, modifiers: .command, hasFinishedAnswer: true, isStreaming: true))
    }

    private func action(
        keyCode: UInt16,
        modifiers: ComposerInput.Modifiers,
        isComposing: Bool = false,
        composerFocused: Bool = true,
        hasTextSelection: Bool = false,
        hasFinishedAnswer: Bool = false,
        isStreaming: Bool = false
    ) -> LetterKeys.Action? {
        LetterKeys.action(
            keyCode: keyCode,
            modifiers: modifiers,
            isComposing: isComposing,
            composerFocused: composerFocused,
            hasTextSelection: hasTextSelection,
            hasFinishedAnswer: hasFinishedAnswer,
            isStreaming: isStreaming
        )
    }
}
