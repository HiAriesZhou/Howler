import CoreGraphics
import XCTest
@testable import Howler

final class LetterBurnTests: XCTestCase {
    func testFireStartsInTheBottomRight() {
        let progress = LetterBurnFront.progress(elapsed: 0.06)
        XCTAssertLessThan(LetterBurnFront.remaining(at: 0.94, progress: progress), 0.85)
        XCTAssertEqual(LetterBurnFront.remaining(at: 0.1, progress: progress), 1)
    }

    func testFrontOnlyConsumesPaperAndReachesEveryColumnBeforeTheWindowCloses() {
        for column in 0...100 {
            let x = Double(column) / 100
            var previous = 1.0
            for frame in 0...100 {
                let progress = Double(frame) / 100
                let remaining = LetterBurnFront.remaining(at: x, progress: progress)
                XCTAssertLessThanOrEqual(remaining, previous)
                XCTAssertGreaterThanOrEqual(remaining, 0)
                previous = remaining
            }
            XCTAssertEqual(LetterBurnFront.remaining(at: x, progress: LetterBurnFront.paperGone), 0)
        }
    }

    func testMaskStartsWholeAndEndsEmptyAtAllSupportedSizes() {
        for size in [CGSize(width: 480, height: 300), CGSize(width: 640, height: 560), CGSize(width: 800, height: 780)] {
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let start = LetterBurnFront(size: size, progress: 0)
            XCTAssertTrue(start.paperMask.contains(center))
            XCTAssertTrue(start.edge.isEmpty)
            let middle = LetterBurnFront(size: size, progress: 0.5)
            XCTAssertTrue(middle.paperMask.contains(CGPoint(x: size.width * 0.1, y: size.height * 0.5)))
            XCTAssertFalse(middle.paperMask.contains(CGPoint(x: size.width * 0.9, y: size.height * 0.5)))
            XCTAssertFalse(middle.edge.isEmpty)
            let end = LetterBurnFront(size: size, progress: LetterBurnFront.paperGone)
            XCTAssertTrue(end.paperMask.isEmpty)
            XCTAssertTrue(end.edge.isEmpty)
        }
    }

    func testLateEmbersFadeBeforeTheWindowCloses() {
        XCTAssertGreaterThan(LetterBurnFront.emberOpacity(progress: 0.92, born: 0.87, life: 0.18), 0)
        XCTAssertEqual(LetterBurnFront.emberOpacity(progress: 1, born: 0.87, life: 0.18), 0)
        XCTAssertEqual(LetterBurnFront.progress(elapsed: -1), 0)
        XCTAssertEqual(LetterBurnFront.progress(elapsed: LetterBurnFront.duration), 1)
    }
}
