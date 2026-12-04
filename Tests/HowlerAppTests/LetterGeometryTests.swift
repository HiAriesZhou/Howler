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

    func testResizeNearTheEdgeDoesNotSnapTheShadowBackOnScreen() {
        let dropped = CGRect(x: -676, y: -168, width: 712, height: 400)
        let larger = LetterGeometry.resized(dropped, edges: .right, by: CGPoint(x: 12, y: 0),
                                            in: screen, minimum: minimum)
        XCTAssertEqual(larger.origin, dropped.origin)
        XCTAssertEqual(larger.size, CGSize(width: 724, height: 400))
    }

    func testVisiblePaperStaysAtTheReleasedPositionEvenWhenItsShadowCrossesAnEdge() {
        let dropped = CGRect(x: -676, y: -168, width: 712, height: 400)
        XCTAssertEqual(LetterGeometry.restored(dropped, on: [screen], fallback: screen), dropped)
    }

    func testTallLetterCanKeepItsExactFrameAcrossTwoDisplays() {
        let other = CGRect(x: 0, y: 0, width: 1280, height: 660)
        let spanning = CGRect(x: -300, y: 90, width: 712, height: 580)
        XCTAssertEqual(LetterGeometry.restored(spanning, on: [screen, other], fallback: screen), spanning)
    }

    func testOffscreenLetterIsRecoveredAfterItsDisplayIsRemoved() {
        let missingDisplay = CGRect(x: 200, y: 180, width: 712, height: 400)
        let recovered = LetterGeometry.restored(missingDisplay, on: [screen], fallback: screen)
        XCTAssertTrue(screen.contains(recovered))
        XCTAssertEqual(recovered.size, missingDisplay.size)
    }

    func testAMinimumSizedLetterStillFitsOnASmallerDisplay() {
        let small = CGRect(x: 400, y: -900, width: 500, height: 350)
        let initial = LetterGeometry.defaultFrame(in: small, paperHeight: 300)
        XCTAssertEqual(initial, small)
        XCTAssertEqual(LetterGeometry.restored(initial, on: [small], fallback: small), small)
    }

    func testDefaultSetupFrameFitsOnANarrowDisplay() {
        let small = CGRect(x: 400, y: -900, width: 500, height: 480)
        let new = LetterGeometry.defaultFrame(in: small, paperHeight: 230)
        XCTAssertTrue(small.contains(new))
        XCTAssertEqual(new.width, small.width)
        XCTAssertEqual(new.height, 302)
    }

    func testAutoHeightExpandsWithContentUpToTheAutoLimit() {
        let base = CGRect(x: -1100, y: 300, width: 712, height: 372)
        let medium = LetterGeometry.autoSized(base, in: screen, desiredPaperHeight: 440, configured: true)
        XCTAssertEqual(LetterGeometry.paper(in: medium).height, 440)
        XCTAssertEqual(medium.minX, base.minX)
        XCTAssertEqual(medium.width, base.width)
        XCTAssertEqual(medium.maxY, base.maxY)

        let long = LetterGeometry.autoSized(medium, in: screen, desiredPaperHeight: 1600, configured: true)
        XCTAssertEqual(LetterGeometry.paper(in: long).height, LetterGeometry.maxAutoPaperHeight)
        XCTAssertEqual(long.minX, base.minX)
        XCTAssertEqual(long.width, base.width)
        XCTAssertEqual(long.maxY, base.maxY)
    }

    func testAutoHeightKeepsEdgePlacementWithoutSnappingBack() {
        let edge = CGRect(x: -676, y: 200, width: 712, height: 372)
        let expanded = LetterGeometry.autoSized(edge, in: screen, desiredPaperHeight: 1600, configured: true)
        XCTAssertEqual(expanded.minX, edge.minX)
        XCTAssertEqual(expanded.width, edge.width)
        XCTAssertEqual(expanded.maxY, edge.maxY)
        XCTAssertEqual(LetterGeometry.paper(in: expanded).height, LetterGeometry.maxAutoPaperHeight)
    }

    func testAutoHeightStopsAtScreenBottomAndDoesNotJumpWhenAlreadyLower() {
        let nearBottom = CGRect(x: -1100, y: -72, width: 712, height: 372)
        let expanded = LetterGeometry.autoSized(nearBottom, in: screen, desiredPaperHeight: 1600, configured: true)
        XCTAssertEqual(expanded.maxY, nearBottom.maxY)
        XCTAssertEqual(LetterGeometry.paper(in: expanded).minY, screen.minY)

        let lower = CGRect(x: -1100, y: -172, width: 712, height: 372)
        XCTAssertEqual(LetterGeometry.autoSized(lower, in: screen, desiredPaperHeight: 1600, configured: true), lower)
    }

    func testAlreadyExpandedLetterDoesNotShrinkWithContentOrAfterMovingToAnEdge() {
        let expanded = CGRect(x: -676, y: -168, width: 712, height: 620)
        XCTAssertEqual(LetterGeometry.autoSized(expanded, in: screen, desiredPaperHeight: 380, configured: true), expanded)
        let taller = CGRect(x: -676, y: -168, width: 712, height: 700)
        XCTAssertEqual(LetterGeometry.autoSized(taller, in: screen, desiredPaperHeight: 1600, configured: true), taller)
    }

    func testOnlyHeightEditsLockManualHeightUntilReset() {
        var placement = LetterPlacement()
        let moved = frame.offsetBy(dx: -16, dy: 12)
        placement.recordEdit(from: frame, to: moved)
        XCTAssertEqual(placement.savedFrame, moved)
        XCTAssertFalse(placement.hasManualHeight)

        let wider = CGRect(origin: moved.origin, size: CGSize(width: 760, height: moved.height))
        placement.recordEdit(from: moved, to: wider)
        XCTAssertFalse(placement.hasManualHeight)

        let expanded = LetterGeometry.autoSized(wider, in: screen, desiredPaperHeight: 480, configured: true)
        placement.saveFrame(expanded)
        XCTAssertEqual(placement.savedFrame, expanded)
        XCTAssertFalse(placement.hasManualHeight)

        let taller = CGRect(origin: expanded.origin, size: CGSize(width: 760, height: 600))
        placement.recordEdit(from: expanded, to: taller)
        XCTAssertTrue(placement.hasManualHeight)

        placement.recordEdit(from: taller, to: taller.offsetBy(dx: 10, dy: 0))
        XCTAssertTrue(placement.hasManualHeight)

        placement = LetterPlacement()
        XCTAssertNil(placement.savedFrame)
        XCTAssertFalse(placement.hasManualHeight)
    }
}
