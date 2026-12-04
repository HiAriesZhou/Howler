import AppKit
import SwiftUI

/// 无边框的浮动信纸可以接收键盘输入，但不会激活 Howler 或把前台应用切走。
final class FloatingPanel: NSPanel {
    var onDismiss: (() -> Void)?
    var onFrameEdit: ((CGRect, CGRect) -> Void)?
    var frameGesturesEnabled = true
    var isDraggingFrame: Bool { drag != nil }
    var minimumFrameSize = LetterGeometry.minimumWindowSize(configured: false)
    fileprivate let controlRegions = NSHashTable<NSView>.weakObjects()
    private var drag: FrameDrag?

    /// 选择与信纸重叠最多的屏幕；没有重叠时使用鼠标所在屏幕。
    static func visibleFrame(for frame: CGRect? = nil) -> CGRect? {
        if let frame, let screen = NSScreen.screens.max(by: {
            intersectionArea(frame, $0.frame) < intersectionArea(frame, $1.frame)
        }), intersectionArea(frame, screen.frame) > 0 {
            return screen.visibleFrame
        }
        let mouse = NSEvent.mouseLocation
        return (NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main)?.visibleFrame
    }

    private static func intersectionArea(_ a: CGRect, _ b: CGRect) -> CGFloat {
        let overlap = a.intersection(b)
        return overlap.isNull ? 0 : overlap.width * overlap.height
    }

    init(contentRect: NSRect) {
        super.init(contentRect: contentRect, styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
                   backing: .buffered, defer: false)
        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        // 深色模式只调暗纸面，不改输入框的光标、占位文字和选中文字的颜色。
        appearance = NSAppearance(named: .aqua)
        animationBehavior = .none
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    // 屏幕切换后的找回由控制器处理，不让系统重新摆放贴边的无边框窗口。
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }

    override func cancelOperation(_ sender: Any?) {
        onDismiss?()
    }

    override func sendEvent(_ event: NSEvent) {
        if frameGesturesEnabled {
            switch event.type {
            case .leftMouseDown where beginFrameGesture(event): return
            case .leftMouseDragged where drag != nil:
                updateFrameGesture(event)
                return
            case .leftMouseUp where drag != nil:
                finishFrameGesture()
                return
            default: break
            }
        }
        super.sendEvent(event)
    }

    private func beginFrameGesture(_ event: NSEvent) -> Bool {
        guard let contentView, let visible = Self.visibleFrame(for: frame) else { return false }
        let point = event.locationInWindow
        let paper = LetterGeometry.paper(in: contentView.convert(contentView.bounds, to: nil))
        let overControl = controlRegions.allObjects.contains { view in
            view.window === self && !view.isHiddenOrHasHiddenAncestor && view.convert(view.bounds, to: nil).contains(point)
        }
        guard let gesture = LetterGeometry.gesture(at: point, in: paper, overChatOrControl: overControl) else { return false }
        drag = FrameDrag(gesture: gesture, initialFrame: frame, initialPoint: convertPoint(toScreen: point), visible: visible)
        if !isKeyWindow { makeKey() }
        return true
    }

    private func updateFrameGesture(_ event: NSEvent) {
        guard let drag else { return }
        let point = convertPoint(toScreen: event.locationInWindow)
        let delta = CGPoint(x: point.x - drag.initialPoint.x, y: point.y - drag.initialPoint.y)
        let newFrame: CGRect
        switch drag.gesture {
        case .move:
            newFrame = drag.initialFrame.offsetBy(dx: delta.x, dy: delta.y)
        case let .resize(edges):
            edges.cursor.set()
            newFrame = LetterGeometry.resized(drag.initialFrame, edges: edges, by: delta, in: drag.visible, minimum: minimumFrameSize)
        }
        if frame != newFrame { setFrame(newFrame, display: true) }
    }

    func finishFrameGesture() {
        guard let drag else { return }
        self.drag = nil
        if frame != drag.initialFrame { onFrameEdit?(drag.initialFrame, frame) }
    }

    private struct FrameDrag {
        let gesture: LetterFrameGesture
        let initialFrame: CGRect
        let initialPoint: CGPoint
        let visible: CGRect
    }
}

final class LetterHostingView: NSHostingView<HowlerView> {
    override func resetCursorRects() {
        super.resetCursorRects()
        let paper = LetterGeometry.paper(in: convert(bounds, to: nil))
        for (edges, rect) in LetterGeometry.resizeRegions(in: paper) {
            addCursorRect(convert(rect, from: nil), cursor: edges.cursor)
        }
    }
}

extension View {
    /// 给窗口记录实际控件占据的区域，不改变原控件的鼠标或辅助功能行为。
    func keepsLetterMouseEvents(horizontalInset: CGFloat = 0) -> some View {
        background(LetterControlRegion().padding(.horizontal, horizontalInset)
            .allowsHitTesting(false).accessibilityHidden(true))
    }
}

private struct LetterControlRegion: NSViewRepresentable {
    func makeNSView(context: Context) -> RegionView { RegionView() }
    func updateNSView(_ nsView: RegionView, context: Context) {}

    final class RegionView: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            (window as? FloatingPanel)?.controlRegions.add(self)
        }
    }
}

private extension LetterEdges {
    @MainActor var cursor: NSCursor {
        if #available(macOS 15, *) {
            let position: NSCursor.FrameResizePosition
            switch self {
            case [.top, .left]: position = .topLeft
            case [.top, .right]: position = .topRight
            case [.bottom, .left]: position = .bottomLeft
            case [.bottom, .right]: position = .bottomRight
            case .top: position = .top
            case .bottom: position = .bottom
            case .left: position = .left
            default: position = .right
            }
            return .frameResize(position: position, directions: .all)
        }
        switch self {
        case .top, .bottom: return .resizeUpDown
        case .left, .right: return .resizeLeftRight
        case [.top, .left], [.bottom, .right]: return LegacyCornerCursor.descending
        default: return LegacyCornerCursor.ascending
        }
    }
}

/// macOS 14 提供水平和垂直系统光标，但没有公开的斜向调整光标。
@MainActor
private enum LegacyCornerCursor {
    static let descending = make("arrow.up.left.and.arrow.down.right")
    static let ascending = make("arrow.up.right.and.arrow.down.left")

    private static func make(_ symbol: String) -> NSCursor {
        guard let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil) else { return .crosshair }
        return NSCursor(image: image, hotSpot: NSPoint(x: image.size.width / 2, y: image.size.height / 2))
    }
}
