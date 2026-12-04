import CoreGraphics
import XCTest
@testable import Howler

final class LetterGeometryTests: XCTestCase {
    private let screen = CGRect(x: -1440, y: -120, width: 1440, height: 900)
    private let frame = CGRect(x: -1100, y: 100, width: 712, height: 400)
    private let minimum = LetterGeometry.minimumWindowSize(configured: true)

    func testPaperEdgesAndCornersResizeEvenBesideTheChat() {
        let paper = LetterGeometry.paper(in: CGRect(origin: .zero, size: frame.size))
        let positions: [(CGPoint, LetterEdges)] = [
            (CGPoint(x: paper.minX + 1, y: paper.midY), .left),
            (CGPoint(x: paper.maxX - 1, y: paper.midY), .right),
            (CGPoint(x: paper.midX, y: paper.minY + 1), .bottom),
            (CGPoint(x: paper.midX, y: paper.maxY - 1), .top),
            (CGPoint(x: paper.minX + 1, y: paper.minY + 12), [.left, .bottom]),
            (CGPoint(x: paper.maxX - 12, y: paper.minY + 1), [.right, .bottom]),
            (CGPoint(x: paper.minX + 12, y: paper.maxY - 1), [.left, .top]),
            (CGPoint(x: paper.maxX - 1, y: paper.maxY - 12), [.right, .top])
        ]
        for (point, edges) in positions {
            XCTAssertEqual(LetterGeometry.gesture(at: point, in: paper, overChatOrControl: true), .resize(edges))
        }
        // 火焰位于纸面边缘内缩后的位置。
        let burnButton = CGPoint(x: paper.maxX - 10, y: paper.minY + 10)
        XCTAssertNil(LetterGeometry.gesture(at: burnButton, in: paper, overChatOrControl: true))
    }

    func testOnlyNonChatPaperCanMoveTheWindow() {
        let paper = LetterGeometry.paper(in: CGRect(origin: .zero, size: frame.size))
        for point in [CGPoint(x: paper.midX, y: paper.midY),
                      CGPoint(x: paper.minX + 12, y: paper.midY),
                      CGPoint(x: paper.midX, y: paper.minY + 18)] {
            XCTAssertEqual(LetterGeometry.gesture(at: point, in: paper, overChatOrControl: false), .move)
            XCTAssertNil(LetterGeometry.gesture(at: point, in: paper, overChatOrControl: true))
        }
        let shadow = CGPoint(x: paper.minX - 2, y: paper.midY)
        XCTAssertNil(LetterGeometry.gesture(at: shadow, in: paper, overChatOrControl: false))
    }

    func testLeftAndTopResizeAnchorTheOppositeEdges() {
        let result = LetterGeometry.resized(frame, edges: [.left, .top], by: CGPoint(x: -42, y: 30),
                                            in: screen, minimum: minimum)
        XCTAssertEqual(result, CGRect(x: frame.minX - 42, y: frame.minY, width: frame.width + 42, height: frame.height + 30))
    }

    func testRightAndBottomResizeAnchorTheOppositeEdges() {
        let result = LetterGeometry.resized(frame, edges: [.right, .bottom], by: CGPoint(x: 42, y: -30),
                                            in: screen, minimum: minimum)
        XCTAssertEqual(result, CGRect(x: frame.minX, y: frame.minY - 30, width: frame.width + 42, height: frame.height + 30))
    }

    func testResizingInwardFromEitherCornerStopsAtAUsablePaperSize() {
        let fromTopRight = LetterGeometry.resized(frame, edges: [.right, .top], by: CGPoint(x: -2000, y: -2000),
                                                  in: screen, minimum: minimum)
        let fromBottomLeft = LetterGeometry.resized(frame, edges: [.left, .bottom], by: CGPoint(x: 2000, y: 2000),
                                                    in: screen, minimum: minimum)
        for resized in [fromTopRight, fromBottomLeft] {
            let paper = LetterGeometry.paper(in: resized)
            XCTAssertEqual(paper.width, 480)
            XCTAssertEqual(paper.height, 300)
        }
        XCTAssertEqual(fromTopRight.origin, frame.origin)
        XCTAssertEqual(fromBottomLeft.maxX, frame.maxX)
        XCTAssertEqual(fromBottomLeft.maxY, frame.maxY)
    }

    func testResizeStopsAtVisibleScreenEdges() {
        let larger = LetterGeometry.resized(frame, edges: [.left, .bottom], by: CGPoint(x: -2000, y: -2000),
                                            in: screen, minimum: minimum)
        XCTAssertEqual(larger.origin, screen.origin)
        XCTAssertEqual(larger.maxX, frame.maxX)
        XCTAssertEqual(larger.maxY, frame.maxY)
    }

    func testAutomaticHeightKeepsNewWidthAndTopAndStopsAtScreenBottom() {
        let moved = CGRect(x: -1000, y: -75, width: 620, height: 372)
        let resized = LetterGeometry.sized(moved, in: screen, content: LetterContentHeight(desired: 1600),
                                            configured: true, manualHeight: nil)
        XCTAssertEqual(resized.minX, moved.minX)
        XCTAssertEqual(resized.width, moved.width)
        XCTAssertEqual(resized.maxY, moved.maxY)
        XCTAssertEqual(resized.minY, screen.minY)
    }

    func testDefaultAndRestoredFramesFitSmallerDisplays() {
        let small = CGRect(x: 400, y: -900, width: 500, height: 480)
        let new = LetterGeometry.defaultFrame(in: small, paperHeight: 230)
        XCTAssertTrue(small.contains(new))
        XCTAssertEqual(new.width, small.width)
        XCTAssertEqual(new.height, 302)
        let restored = LetterGeometry.fitted(frame, in: small)
        XCTAssertTrue(small.contains(restored))
        XCTAssertEqual(restored, LetterGeometry.fitted(restored, in: small))
    }

    func testUndersizedLetterReturnsToTheMinimumWhenTheDisplayHasRoom() {
        let undersized = CGRect(x: -1250, y: 200, width: 500, height: 322)
        let result = LetterGeometry.sized(undersized, in: screen, content: LetterContentHeight(),
                                           configured: true, manualHeight: undersized.height)
        XCTAssertEqual(result.size, CGSize(width: 552, height: 372))
        XCTAssertEqual(result.minX, undersized.minX)
        XCTAssertEqual(result.maxY, undersized.maxY)
    }

    func testAReallySmallDisplayStillContainsTheLetter() {
        let small = CGRect(x: 400, y: -900, width: 500, height: 350)
        let initial = LetterGeometry.defaultFrame(in: small, paperHeight: 300)
        let result = LetterGeometry.sized(initial, in: small, content: LetterContentHeight(),
                                           configured: true, manualHeight: 400)
        XCTAssertEqual(result, small)
    }

    func testAutomaticHeightPreservesTopAndWidthAfterMovingOrChangingWidth() {
        let content = LetterContentHeight(desired: 475, minimum: 180)
        let resized = LetterGeometry.sized(frame, in: screen, content: content, configured: true, manualHeight: nil)
        XCTAssertEqual(resized.height, 547)
        XCTAssertEqual(resized.maxY, frame.maxY)
        XCTAssertEqual(resized.minX, frame.minX)
        XCTAssertEqual(resized.width, frame.width)
    }

    func testManualHeightIgnoresReplyLengthButLeavesRoomForControlsAndScrolling() {
        let reply = LetterContentHeight(desired: 900, minimum: 210)
        let usual = LetterGeometry.sized(frame, in: screen, content: reply, configured: true, manualHeight: 400)
        XCTAssertEqual(usual, frame)

        let expanded = LetterContentHeight(desired: 1200, minimum: 380)
        let withPreview = LetterGeometry.sized(usual, in: screen, content: expanded, configured: true, manualHeight: 400)
        XCTAssertEqual(withPreview.height, 452)
        XCTAssertEqual(withPreview.maxY, usual.maxY)
        XCTAssertEqual(LetterGeometry.sized(withPreview, in: screen, content: reply, configured: true, manualHeight: 400), usual)
    }

    func testOnlyHeightEditsSwitchToManualHeightUntilTheNextLetter() {
        var placement = LetterPlacement()
        placement.recordEdit(from: frame, to: frame)
        XCTAssertNil(placement.editedFrame)
        let moved = frame.offsetBy(dx: -10, dy: 8)
        placement.recordEdit(from: frame, to: moved)
        XCTAssertEqual(placement.editedFrame, moved)
        XCTAssertNil(placement.manualHeight)
        let wider = CGRect(origin: moved.origin, size: CGSize(width: 760, height: 400))
        placement.recordEdit(from: moved, to: wider)
        XCTAssertNil(placement.manualHeight)
        let taller = CGRect(origin: moved.origin, size: CGSize(width: 760, height: 420))
        placement.recordEdit(from: wider, to: taller)
        XCTAssertEqual(placement.manualHeight, 420)
        placement.recordEdit(from: taller, to: taller.offsetBy(dx: 10, dy: 0))
        XCTAssertEqual(placement.manualHeight, 420)
        placement = LetterPlacement()
        XCTAssertNil(placement.editedFrame)
        XCTAssertNil(placement.manualHeight)
    }
}
