import AppKit
import XCTest
@testable import Howler

final class SelectionPasteboardTests: XCTestCase {
    func testArchiveRestoresEveryItemAndType() throws {
        let board = NSPasteboard(name: NSPasteboard.Name("howler.test.\(UUID().uuidString)"))
        board.clearContents()
        let first = NSPasteboardItem()
        first.setString("alpha", forType: .string)
        first.setData(Data([1, 2, 3]), forType: NSPasteboard.PasteboardType("com.howler.test"))
        let second = NSPasteboardItem()
        second.setString("beta", forType: .string)
        XCTAssertTrue(board.writeObjects([first, second]))
        let archived = PasteboardArchive.read(board)

        board.clearContents()
        board.setString("replacement", forType: .string)
        PasteboardArchive.markTransient(board)
        XCTAssertTrue(PasteboardArchive.shouldRestore(changeCountBefore: 1, changeCountAfter: 2))
        XCTAssertFalse(PasteboardArchive.shouldRestore(changeCountBefore: 4, changeCountAfter: 4))

        archived.write(to: board)
        let restored = PasteboardArchive.read(board)
        XCTAssertEqual(restored, archived)
        XCTAssertEqual(board.pasteboardItems?.count, 2)
        XCTAssertEqual(board.pasteboardItems?.first?.string(forType: .string), "alpha")
        XCTAssertEqual(board.pasteboardItems?.first?.data(forType: NSPasteboard.PasteboardType("com.howler.test")), Data([1, 2, 3]))
        XCTAssertFalse(restored.items.contains { $0.payloads.contains { $0.type == PasteboardArchive.transientType } })
    }

    func testCaptureReturnsTheNewStringThenRestoresTheBackup() async {
        let board = NSPasteboard(name: NSPasteboard.Name("howler.test.\(UUID().uuidString)"))
        board.clearContents()
        board.setString("original", forType: .string)
        let found = await ClipboardSelection.capture(
            board: board,
            attempts: 2,
            pauseNanoseconds: 1,
            restoreDelayNanoseconds: 1
        ) {
            board.clearContents()
            board.setString("selected words", forType: .string)
        }
        XCTAssertEqual(found, "selected words")
        XCTAssertEqual(board.string(forType: .string), "original")
    }

    func testCaptureLeavesAnUntouchedBoardAlone() async {
        let board = NSPasteboard(name: NSPasteboard.Name("howler.test.\(UUID().uuidString)"))
        board.clearContents()
        board.setString("original", forType: .string)
        let count = board.changeCount
        let found = await ClipboardSelection.capture(
            board: board,
            attempts: 1,
            pauseNanoseconds: 1,
            restoreDelayNanoseconds: 1,
            postCopy: {}
        )
        XCTAssertNil(found)
        XCTAssertEqual(board.changeCount, count)
        XCTAssertEqual(board.string(forType: .string), "original")
    }
}
