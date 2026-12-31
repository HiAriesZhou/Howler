import AppKit
import HowlerCore
import XCTest
@testable import Howler

@MainActor
final class ComposerNewlineTests: XCTestCase {
    private func makeFieldEditor(text: String = "") -> NSTextView {
        let editor = NSTextView()
        editor.isEditable = true
        editor.isFieldEditor = true
        editor.string = text
        editor.setSelectedRange(NSRange(location: (text as NSString).length, length: 0))
        return editor
    }

    func testShiftReturnAndOptionReturnInsertLiteralNewlinesIntoFieldEditor() {
        let editor = makeFieldEditor(text: "Hello")

        let shiftConsumed = PanelController.dispatchInlineNewline(
            keyCode: ComposerReturnKey.returnKeyCode,
            modifierFlags: [.shift],
            editor: editor
        )
        XCTAssertTrue(shiftConsumed)
        XCTAssertEqual(editor.string, "Hello\n")

        editor.insertText("World", replacementRange: NSRange(location: NSNotFound, length: 0))
        let capsShiftKeypad = PanelController.dispatchInlineNewline(
            keyCode: ComposerReturnKey.keypadEnterKeyCode,
            modifierFlags: [.shift, .capsLock, .numericPad],
            editor: editor
        )
        XCTAssertTrue(capsShiftKeypad)
        XCTAssertEqual(editor.string, "Hello\nWorld\n")

        let optionConsumed = PanelController.dispatchInlineNewline(
            keyCode: ComposerReturnKey.returnKeyCode,
            modifierFlags: [.option],
            editor: editor
        )
        XCTAssertTrue(optionConsumed)
        XCTAssertEqual(editor.string, "Hello\nWorld\n\n")
    }

    func testShiftReturnReplacesSelectedRangeWithNewline() {
        let editor = makeFieldEditor(text: "Hello world")
        editor.setSelectedRange(NSRange(location: 5, length: 1)) // select the space

        XCTAssertTrue(PanelController.dispatchInlineNewline(
            keyCode: ComposerReturnKey.returnKeyCode,
            modifierFlags: [.shift],
            editor: editor
        ))
        XCTAssertEqual(editor.string, "Hello\nworld")
    }

    func testPlainReturnIsNotConsumedByInlineNewlineHandler() {
        let editor = makeFieldEditor(text: "First\nSecond")

        XCTAssertFalse(PanelController.dispatchInlineNewline(
            keyCode: ComposerReturnKey.returnKeyCode,
            modifierFlags: [],
            editor: editor
        ))
        XCTAssertFalse(PanelController.dispatchInlineNewline(
            keyCode: ComposerReturnKey.keypadEnterKeyCode,
            modifierFlags: [.numericPad],
            editor: editor
        ))
        XCTAssertEqual(editor.string, "First\nSecond")
    }

    func testIMECompositionAndNonEditableViewsAreNotIntercepted() {
        let composing = makeFieldEditor(text: "ni")
        composing.setMarkedText("ni", selectedRange: NSRange(location: 2, length: 0),
                                replacementRange: NSRange(location: 0, length: 2))
        XCTAssertTrue(composing.hasMarkedText())
        XCTAssertFalse(PanelController.dispatchInlineNewline(
            keyCode: ComposerReturnKey.returnKeyCode,
            modifierFlags: [.shift],
            editor: composing
        ))
        XCTAssertEqual(composing.string, "ni")

        let externalMarked = makeFieldEditor(text: "draft")
        XCTAssertFalse(PanelController.dispatchInlineNewline(
            keyCode: ComposerReturnKey.returnKeyCode,
            modifierFlags: [.shift],
            editor: externalMarked,
            hasMarkedText: true
        ))
        XCTAssertEqual(externalMarked.string, "draft")

        let transcriptSelection = makeFieldEditor(text: "Answer text")
        transcriptSelection.isEditable = false
        XCTAssertFalse(PanelController.dispatchInlineNewline(
            keyCode: ComposerReturnKey.returnKeyCode,
            modifierFlags: [.shift],
            editor: transcriptSelection
        ))
        XCTAssertEqual(transcriptSelection.string, "Answer text")

        let nonFieldEditor = NSTextView()
        nonFieldEditor.isEditable = true
        nonFieldEditor.isFieldEditor = false
        nonFieldEditor.string = "Other"
        XCTAssertFalse(PanelController.dispatchInlineNewline(
            keyCode: ComposerReturnKey.returnKeyCode,
            modifierFlags: [.shift],
            editor: nonFieldEditor
        ))
        XCTAssertEqual(nonFieldEditor.string, "Other")
    }

    func testSendingPreservesInlineNewlinesAndRespectsExistingBlankRule() async throws {
        let defaults = DemoDefaults(suiteName: "HowlerTests.ComposerSend")!
        let settings = AppSettings(defaults: defaults, keys: MemoryKeys().access)
        let model = ChatViewModel(settings: settings)
        var sentHistories: [[ChatMessage]] = []
        var continuations: [AsyncThrowingStream<String, Error>.Continuation] = []
        model.streamFactory = { messages, _ in
            sentHistories.append(messages)
            return AsyncThrowingStream { continuations.append($0) }
        }
        defer { model.reset(); continuations.forEach { $0.finish() } }

        // Blank/newline-only input still does not send without an attachment.
        model.input = "\n   \n\t"
        model.send()
        XCTAssertTrue(sentHistories.isEmpty)
        XCTAssertTrue(model.queue.tasks.isEmpty)

        // Multi-line draft with internal blank line and CRLF preserves newlines end-to-end.
        model.input = ""
        for ch in "First line\n\nSecond line\r\nThird line" { model.input.append(ch) }
        model.send()
        XCTAssertEqual(model.input, "")
        XCTAssertEqual(model.queue.tasks.count, 1)
        XCTAssertEqual(model.queue.tasks[0].question, "First line\n\nSecond line\nThird line")
        XCTAssertEqual(model.turns.first?.question.content, "First line\n\nSecond line\nThird line")
        let wire = try XCTUnwrap(sentHistories.first?.last?.wireContent)
        XCTAssertTrue(wire.contains("First line\n\nSecond line\nThird line"))
    }

    func testPastingTwoLinesStaysInlineAndThreeLinesSealsWithNewlinesPreserved() async {
        let defaults = DemoDefaults(suiteName: "HowlerTests.ComposerPaste")!
        let settings = AppSettings(defaults: defaults, keys: MemoryKeys().access)
        let model = ChatViewModel(settings: settings)
        defer { model.reset() }

        // Two-line paste stays directly in the input box with newline preserved.
        model.input = "First line\nSecond line"
        await withCheckedContinuation { cont in DispatchQueue.main.async { cont.resume() } }
        XCTAssertEqual(model.input, "First line\nSecond line")
        XCTAssertNil(model.attachment)

        // Two-line CRLF paste also stays inline.
        model.input = ""
        model.input = "Alpha\r\nBeta"
        await withCheckedContinuation { cont in DispatchQueue.main.async { cont.resume() } }
        XCTAssertEqual(model.input, "Alpha\r\nBeta")
        XCTAssertNil(model.attachment)

        // Three-line CRLF paste seals into an attachment preserving every newline as LF.
        model.input = "Draft "
        model.input = "Draft Line 1\r\nLine 2\r\nLine 3"
        await withCheckedContinuation { cont in DispatchQueue.main.async { cont.resume() } }
        XCTAssertEqual(model.input, "Draft ")
        XCTAssertEqual(model.attachment?.text, "Line 1\nLine 2\nLine 3")
    }
}
