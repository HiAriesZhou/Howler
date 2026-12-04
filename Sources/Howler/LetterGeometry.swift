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

/// 以下尺寸以窗口为准，窗口比纸面多出阴影与火漆印所需的透明留白。
enum LetterGeometry {
    static let margins = NSEdgeInsets(top: 24, left: 36, bottom: 48, right: 36)
    static let defaultPaperWidth: CGFloat = 640
    // 保留输入框和两侧控件的空间，同时让正文在窄窗口里可读。
    static let minPaperWidth: CGFloat = 480
    static let minPaperHeight: CGFloat = 300
    // 聊天内容自动向下展开的纸面高度上限，超出后在纸内滚动。
    static let maxAutoPaperHeight: CGFloat = 560
    static let setupPaperHeight: CGFloat = 230
    static let sizeTolerance: CGFloat = 0.5
    private static let edgeWidth: CGFloat = 7
    private static let cornerSize: CGFloat = 22
    private static let reachablePaperSize: CGFloat = 24

    static func windowSize(paperWidth: CGFloat = defaultPaperWidth, paperHeight: CGFloat) -> CGSize {
        CGSize(width: paperWidth + margins.left + margins.right,
               height: paperHeight + margins.top + margins.bottom)
    }

    static func minimumWindowSize(configured: Bool) -> CGSize {
        windowSize(paperWidth: minPaperWidth, paperHeight: configured ? minPaperHeight : setupPaperHeight)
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

    /// 纸面仍可抓取时，恢复用户摆放的位置；只有纸面几乎完全离开所有屏幕才移回。
    static func restored(_ frame: CGRect, on screens: [CGRect], fallback: CGRect) -> CGRect {
        let paper = paper(in: frame)
        let reachable = screens.contains { screen in
            let overlap = screen.intersection(paper)
            return !overlap.isNull && overlap.width >= reachablePaperSize && overlap.height >= reachablePaperSize
        }
        return reachable ? frame : fitted(frame, in: fallback)
    }

    /// 随聊天内容向下扩展高度，不超过自动上限和当前屏幕底边；不改变水平位置、宽度和顶部。
    static func autoSized(_ frame: CGRect, in visible: CGRect, desiredPaperHeight: CGFloat, configured: Bool) -> CGRect {
        guard configured else { return frame }
        let minHeight = windowSize(paperHeight: minPaperHeight).height
        let maxAutoHeight = windowSize(paperHeight: maxAutoPaperHeight).height
        let targetHeight = min(max(windowSize(paperHeight: desiredPaperHeight).height, minHeight), maxAutoHeight)
        // 纸面底边不超过屏幕可用区底边；若窗口已被拖得更低，保持现有高度不回弹。
        let screenCap = min(visible.height, frame.maxY - visible.minY + margins.bottom)
        let height = max(frame.height, min(targetHeight, screenCap))
        return CGRect(x: frame.minX, y: frame.maxY - height, width: frame.width, height: height)
    }

    static func resized(_ frame: CGRect, edges: LetterEdges, by delta: CGPoint,
                        in visible: CGRect, minimum: CGSize) -> CGRect {
        let x = resizedSpan(frame.minX...frame.maxX, lowerEdge: .left, upperEdge: .right,
                            edges: edges, delta: delta.x, minimum: min(minimum.width, visible.width))
        let y = resizedSpan(frame.minY...frame.maxY, lowerEdge: .bottom, upperEdge: .top,
                            edges: edges, delta: delta.y, minimum: min(minimum.height, visible.height))
        return CGRect(x: x.lowerBound, y: y.lowerBound, width: x.upperBound - x.lowerBound, height: y.upperBound - y.lowerBound)
    }

    private static func resizedSpan(_ span: ClosedRange<CGFloat>, lowerEdge: LetterEdges, upperEdge: LetterEdges,
                                    edges: LetterEdges, delta: CGFloat, minimum: CGFloat) -> ClosedRange<CGFloat> {
        let movesLower = edges.contains(lowerEdge)
        guard movesLower || edges.contains(upperEdge) else { return span }
        let anchor = movesLower ? span.upperBound : span.lowerBound
        let length = max(minimum, span.upperBound - span.lowerBound + (movesLower ? -delta : delta))
        return movesLower ? (anchor - length)...anchor : anchor...(anchor + length)
    }
}

/// 保存同一封信的位置和大小；只有手动改高才停止自动展开。
struct LetterPlacement {
    private(set) var savedFrame: CGRect?
    private(set) var hasManualHeight = false

    mutating func recordEdit(from before: CGRect, to after: CGRect) {
        guard before != after else { return }
        saveFrame(after)
        if abs(before.height - after.height) > LetterGeometry.sizeTolerance {
            hasManualHeight = true
        }
    }

    mutating func saveFrame(_ frame: CGRect) {
        savedFrame = frame
    }
}
