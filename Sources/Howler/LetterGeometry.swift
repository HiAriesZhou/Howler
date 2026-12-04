import AppKit

struct LetterEdges: OptionSet {
    let rawValue: Int

    static let left = Self(rawValue: 1 << 0)
    static let right = Self(rawValue: 1 << 1)
    static let bottom = Self(rawValue: 1 << 2)
    static let top = Self(rawValue: 1 << 3)
}

enum LetterFrameGesture: Equatable {
    case move
    case resize(LetterEdges)
}

struct LetterContentHeight: Equatable {
    var desired: CGFloat = 0
    var minimum: CGFloat = 0

    func minimumPaperHeight(configured: Bool) -> CGFloat {
        configured ? max(minimum, LetterGeometry.minPaperHeight) : LetterGeometry.setupPaperHeight
    }
}

/// 以下尺寸以窗口为准，窗口比纸面多出阴影与火漆印所需的透明留白。
enum LetterGeometry {
    static let margins = NSEdgeInsets(top: 24, left: 36, bottom: 48, right: 36)
    static let defaultPaperWidth: CGFloat = 640
    // 保留输入框和两侧控件的空间，同时让正文在窄窗口里可读。
    static let minPaperWidth: CGFloat = 520
    static let minPaperHeight: CGFloat = 300
    static let setupPaperHeight: CGFloat = 230
    static let sizeTolerance: CGFloat = 0.5
    private static let a4Ratio: CGFloat = 1.414
    private static let edgeWidth: CGFloat = 7
    private static let cornerSize: CGFloat = 22

    static func windowSize(paperWidth: CGFloat = defaultPaperWidth, paperHeight: CGFloat) -> CGSize {
        CGSize(width: paperWidth + margins.left + margins.right,
               height: paperHeight + margins.top + margins.bottom)
    }

    static func minimumWindowSize(content: LetterContentHeight = .init(), configured: Bool) -> CGSize {
        windowSize(paperWidth: minPaperWidth, paperHeight: content.minimumPaperHeight(configured: configured))
    }

    static func paper(in bounds: CGRect) -> CGRect {
        CGRect(x: bounds.minX + margins.left, y: bounds.minY + margins.bottom,
               width: bounds.width - margins.left - margins.right,
               height: bounds.height - margins.top - margins.bottom)
    }

    static func resizeRegions(in paper: CGRect) -> [(edges: LetterEdges, rect: CGRect)] {
        let edge = edgeWidth, corner = cornerSize
        guard paper.width >= 2 * corner, paper.height >= 2 * corner else { return [] }
        // 四角用相交的两段细边，不遮住角落里内缩的按钮。
        let columns: [(LetterEdges, CGFloat, CGFloat)] = [
            (.left, paper.minX, corner), ([], paper.minX + corner, paper.width - 2 * corner),
            (.right, paper.maxX - corner, corner)
        ]
        let rows: [(LetterEdges, CGFloat, CGFloat)] = [
            (.bottom, paper.minY, corner), ([], paper.minY + corner, paper.height - 2 * corner),
            (.top, paper.maxY - corner, corner)
        ]
        let horizontal = columns.flatMap { side, x, width in
            [(side.union(.bottom), CGRect(x: x, y: paper.minY, width: width, height: edge)),
             (side.union(.top), CGRect(x: x, y: paper.maxY - edge, width: width, height: edge))]
        }
        let vertical = rows.flatMap { side, y, height in
            [(side.union(.left), CGRect(x: paper.minX, y: y, width: edge, height: height)),
             (side.union(.right), CGRect(x: paper.maxX - edge, y: y, width: edge, height: height))]
        }
        return horizontal + vertical
    }

    static func gesture(at point: CGPoint, in paper: CGRect, overChatOrControl: Bool) -> LetterFrameGesture? {
        if let edges = resizeRegions(in: paper).first(where: { $0.rect.contains(point) })?.edges {
            return .resize(edges)
        }
        return paper.contains(point) && !overChatOrControl ? .move : nil
    }

    static func defaultFrame(in visible: CGRect, paperHeight: CGFloat) -> CGRect {
        let size = windowSize(paperHeight: paperHeight)
        let top = visible.maxY - visible.height * 0.16 + margins.top
        return fitted(CGRect(x: visible.midX - size.width / 2, y: top - size.height,
                             width: size.width, height: size.height), in: visible)
    }

    static func fitted(_ frame: CGRect, in visible: CGRect) -> CGRect {
        let width = min(frame.width, visible.width)
        let height = min(frame.height, visible.height)
        return CGRect(x: min(max(frame.minX, visible.minX), visible.maxX - width),
                      y: min(max(frame.maxY - height, visible.minY), visible.maxY - height),
                      width: width, height: height)
    }

    static func sized(_ frame: CGRect, in visible: CGRect, content: LetterContentHeight,
                      configured: Bool, manualHeight: CGFloat?) -> CGRect {
        let minimum = minimumWindowSize(content: content, configured: configured)
        let width = min(max(frame.width, minimum.width), visible.width)
        let paperWidth = width - margins.left - margins.right
        let automatic = configured ? windowSize(paperHeight: min(content.desired, paperWidth * a4Ratio)).height : minimum.height
        let availableBelowTop = frame.maxY - visible.minY
        let requested = manualHeight ?? min(automatic, availableBelowTop)
        let height = min(max(minimum.height, requested), visible.height)
        return fitted(CGRect(x: frame.minX, y: frame.maxY - height, width: width, height: height), in: visible)
    }

    static func resized(_ frame: CGRect, edges: LetterEdges, by delta: CGPoint,
                        in visible: CGRect, minimum: CGSize) -> CGRect {
        let x = resizedSpan(frame.minX...frame.maxX, lowerEdge: .left, upperEdge: .right,
                            edges: edges, delta: delta.x, limits: visible.minX...visible.maxX, minimum: minimum.width)
        let y = resizedSpan(frame.minY...frame.maxY, lowerEdge: .bottom, upperEdge: .top,
                            edges: edges, delta: delta.y, limits: visible.minY...visible.maxY, minimum: minimum.height)
        return CGRect(x: x.lowerBound, y: y.lowerBound, width: x.upperBound - x.lowerBound, height: y.upperBound - y.lowerBound)
    }

    private static func resizedSpan(_ span: ClosedRange<CGFloat>, lowerEdge: LetterEdges, upperEdge: LetterEdges,
                                    edges: LetterEdges, delta: CGFloat, limits: ClosedRange<CGFloat>,
                                    minimum: CGFloat) -> ClosedRange<CGFloat> {
        let movesLower = edges.contains(lowerEdge)
        guard movesLower || edges.contains(upperEdge) else { return span }
        let anchor = movesLower ? span.upperBound : span.lowerBound
        let available = movesLower ? anchor - limits.lowerBound : limits.upperBound - anchor
        let length = min(max(minimum, span.upperBound - span.lowerBound + (movesLower ? -delta : delta)), max(0, available))
        return movesLower ? (anchor - length)...anchor : anchor...(anchor + length)
    }
}

/// 只记录用户操作。程序测高不会变成手动调整，新信也不会继承旧信的摆放。
struct LetterPlacement {
    private(set) var editedFrame: CGRect?
    private(set) var manualHeight: CGFloat?

    mutating func recordEdit(from before: CGRect, to after: CGRect) {
        guard before != after else { return }
        editedFrame = after
        if abs(before.height - after.height) > LetterGeometry.sizeTolerance { manualHeight = after.height }
    }
}
