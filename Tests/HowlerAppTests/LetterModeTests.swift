import AppKit
import HowlerCore
import XCTest
@testable import Howler

@MainActor
final class LetterModeTests: XCTestCase {
    private var suite: String!
    private var defaults: UserDefaults!

    override func setUp() async throws {
        suite = "HowlerTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suite)
    }

    private func model() -> ChatViewModel {
        ChatViewModel(settings: AppSettings(defaults: defaults, keys: MemoryKeys().access))
    }

    func testTranslationModeSnapshotsLookupAndSwapsDirection() {
        let model = model()
        model.settings.setReplyLanguage("zh-Hans")
        model.settings.setTranslationTarget("French")
        XCTAssertEqual(model.settings.translationTarget, "fr")
        model.purpose = .translate
        model.input = "ephemeral"
        model.send()
        let task = model.queue.tasks[0]
        XCTAssertEqual(task.translation, .lookup)
        XCTAssertEqual(task.translationTarget, "fr")
        XCTAssertFalse(task.allowsFollowUp)
        let instructions = model.requestHistory(for: task).last?.taskInstructions ?? ""
        XCTAssertTrue(instructions.contains("single American English IPA"))
        XCTAssertTrue(instructions.contains("zh-Hans"))

        model.purpose = .ask
        model.input = "What does the stress mark mean?"
        model.send()
        XCTAssertNil(model.queue.tasks[1].translation)
    }

    func testLongSelectionIsSealedAndTranslatedInsteadOfExplained() throws {
        let model = model()
        model.purpose = .translate
        let passage = "One complete sentence about paper.\nA second line of the same note.\nA third line that must be sealed."
        model.submitTranslation(passage)
        let task = try XCTUnwrap(model.queue.tasks.first)
        XCTAssertEqual(task.question, ChatViewModel.translationAttachmentQuestion)
        XCTAssertEqual(model.displayQuestion(task), "")
        XCTAssertTrue(model.requestHistory(for: task).last?.wireContent.contains(passage) == true)
        XCTAssertEqual(task.translation, .translate)
        XCTAssertEqual(task.attachment?.text, passage)
        XCTAssertNil(model.attachment)
    }

    func testFollowUpKeepsTheTranslationContext() async throws {
        let model = model()
        model.panelDidOpen(reduceMotion: true, candlelit: false)
        model.streamFactory = { _, _ in
            AsyncThrowingStream { continuation in
                continuation.yield("短暂的")
                continuation.finish()
            }
        }
        model.purpose = .translate
        model.input = "See you tomorrow."
        model.send()
        for _ in 0..<1000 where model.queue.tasks.first?.state != .completed {
            await Task.yield()
        }
        XCTAssertEqual(model.queue.tasks.first?.state, .completed)
        model.input = "更口语一点"
        model.send()
        let followUp = try XCTUnwrap(model.queue.tasks.last)
        XCTAssertEqual(followUp.translation, .translate)
        XCTAssertTrue(followUp.allowsFollowUp)
        let instructions = model.requestHistory(for: followUp).last?.taskInstructions ?? ""
        XCTAssertTrue(instructions.contains("asking about the previous result"))
        XCTAssertEqual(model.requestHistory(for: followUp).filter { $0.role == .assistant }.map(\.content), ["短暂的"])
    }

    func testCleanCopyDropsTheHeadwordAndIPA() async throws {
        let model = model()
        model.panelDidOpen(reduceMotion: true, candlelit: false)
        model.streamFactory = { _, _ in
            AsyncThrowingStream { continuation in
                continuation.yield("ephemeral /ɪˈfem.ər.əl/\n短暂的")
                continuation.finish()
            }
        }
        model.purpose = .translate
        model.input = "ephemeral"
        model.send()
        for _ in 0..<1000 where model.lastAnswer == nil || model.queue.active != nil {
            await Task.yield()
        }
        let answer = try XCTUnwrap(model.lastAnswer)
        XCTAssertEqual(model.cleanCopy(of: answer), "短暂的")
        XCTAssertEqual(model.lookupDisplay(answer)?.ipa, "/ɪˈfem.ər.əl/")
        model.reset()
        XCTAssertEqual(model.purpose, .ask)
        XCTAssertNil(model.lastAnswer)
    }

    func testTranslateShortcutDefaultsToOptionTAndCanBeCleared() throws {
        let settings = AppSettings(defaults: defaults, keys: MemoryKeys().access)
        XCTAssertEqual(settings.translateHotKey, .translate)
        XCTAssertEqual(settings.shortcut(for: .translate)?.display, "⌥T")
        XCTAssertEqual(settings.shortcutConflict(.translate, for: .letter), .translate)
        XCTAssertTrue(settings.setShortcut(nil, for: .translate))
        XCTAssertNil(settings.translateHotKey)
        let reopened = AppSettings(defaults: defaults, keys: MemoryKeys().access)
        XCTAssertNil(reopened.translateHotKey)
        XCTAssertTrue(reopened.resetShortcut(for: .translate))
        XCTAssertEqual(reopened.translateHotKey, .translate)
    }
}
