import AppKit
import Combine
import HowlerCore
import SwiftUI

/// Hosts the letter. The window includes transparent margins for the paper's shadow.
@MainActor
final class PanelController {

    let viewModel: ChatViewModel
    let settings: AppSettings
    let panel: FloatingPanel
    private let openSettings: () -> Void
    private var desiredPaperHeight: CGFloat = 0
    private var placement = LetterPlacement()
    private var keyMonitor: Any?
    var dismissLocalInteraction: (() -> Bool)?
    private var isHiding = false
    private var burnCompletion: DispatchWorkItem?
    private var letterContent: NSView?
    private var captureInProgress = false
    private var cancellables: Set<AnyCancellable> = []

    init(settings: AppSettings, openSettings: @escaping () -> Void) {
        self.settings = settings
        self.openSettings = openSettings
        viewModel = ChatViewModel(settings: settings)
        let size = LetterGeometry.windowSize(paperHeight: LetterGeometry.minPaperHeight)
        panel = FloatingPanel(contentRect: NSRect(origin: .zero, size: size))

        let margins = LetterGeometry.margins
        let hosting = LetterHostingView(
            rootView: HowlerView(
                viewModel: viewModel,
                settings: settings,
                margins: EdgeInsets(top: margins.top, leading: margins.left, bottom: margins.bottom, trailing: margins.right),
                openSettings: openSettings,
                showProviderMenu: { [weak self] in self?.showServiceMenu() },
                showAttachMenu: { [weak self] in self?.showAttachMenu() },
                burnLetter: { [weak self] in self?.hide() },
                registerDismiss: { [weak self] dismiss in self?.dismissLocalInteraction = dismiss },
                onDesiredHeight: { [weak self] height in self?.setDesiredPaperHeight(height) }
            )
        )
        hosting.sizingOptions = []
        letterContent = hosting
        panel.contentView = hosting
        viewModel.captureScreenRegion = { [weak self] completion in
            guard let self else { return completion(nil) }
            self.stepAsideForCapture(completion)
        }
        viewModel.keepingOpen = { [weak self] work in
            guard let self else { return work() }
            work()
            self.panel.makeKeyAndOrderFront(nil)
        }
        panel.onDismiss = { [weak self] in self?.hide() }
        panel.onFrameEdit = { [weak self] before, after in self?.recordFrameEdit(from: before, to: after) }

        settings.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in MainActor.assumeIsolated { self?.handleSettingsChange() } }
            .store(in: &cancellables)
        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in MainActor.assumeIsolated { self?.recoverVisibleFrame() } }
            .store(in: &cancellables)
    }

    var isVisible: Bool { panel.isVisible }

    func toggle() {
        if panel.isVisible && panel.isKeyWindow && !isHiding { conceal() } else { show() }
    }

    func show() { show(restoring: nil) }

    private func show(restoring previousFrame: CGRect?) {
        if isHiding { finishHiding() } // summoned again mid-burn: a fresh letter
        settings.reload()
        updateResizeMinimum()
        if !panel.isVisible { restoreFrame(previousFrame) }
        panel.alphaValue = 0
        panel.makeKeyAndOrderFront(nil)
        viewModel.panelDidOpen(
            reduceMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,
            candlelit: NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        )
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.16
            panel.animator().alphaValue = 1
        }
        installMonitors()
    }

    /// Temporarily put the letter aside without changing its conversation or queue.
    func conceal() {
        guard !isHiding else { return }
        panel.finishFrameGesture()
        if panel.isVisible { placement.saveFrame(panel.frame) }
        removeMonitors()
        panel.orderOut(nil)
        viewModel.setVisible(false)
    }

    /// Compatibility entry for existing settings, feedback and updater callers.
    func hide(burning: Bool = true) {
        if !burning { conceal(); return }
        guard panel.isVisible, !isHiding else { return }
        isHiding = true
        panel.frameGesturesEnabled = false
        panel.finishFrameGesture()
        removeMonitors()
        let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        var snapshot: NSImage?
        if !reduced, let content = panel.contentView,
           let bitmap = content.bitmapImageRepForCachingDisplay(in: content.bounds) {
            content.cacheDisplay(in: content.bounds, to: bitmap)
            let image = NSImage(size: content.bounds.size)
            image.addRepresentation(bitmap)
            snapshot = image
        }
        viewModel.burn() // invalidate requests and clear content before the animation
        viewModel.setVisible(false)
        guard let snapshot else { finishHiding(); return }
        let frameMargins = LetterGeometry.margins
        let margins = EdgeInsets(top: frameMargins.top, leading: frameMargins.left,
                                 bottom: frameMargins.bottom, trailing: frameMargins.right)
        let hosting = NSHostingView(rootView: BurningSnapshot(image: snapshot, margins: margins, start: Date()))
        hosting.sizingOptions = []
        panel.contentView = hosting
        let completion = DispatchWorkItem { [weak self] in self?.finishHiding() }
        burnCompletion = completion
        DispatchQueue.main.asyncAfter(deadline: .now() + BurnField.duration, execute: completion)
    }

    private func finishHiding() {
        burnCompletion?.cancel()
        burnCompletion = nil
        panel.orderOut(nil)
        panel.contentView = letterContent
        desiredPaperHeight = 0
        placement = LetterPlacement()
        isHiding = false
        panel.frameGesturesEnabled = true
    }

    // MARK: Layout

    private func handleSettingsChange() {
        updateResizeMinimum()
        applyAutoHeight()
    }

    private func updateResizeMinimum() {
        panel.minimumFrameSize = LetterGeometry.minimumWindowSize(configured: settings.isConfigured)
    }

    private func setDesiredPaperHeight(_ height: CGFloat) {
        guard !isHiding, abs(height - desiredPaperHeight) > LetterGeometry.sizeTolerance else { return }
        desiredPaperHeight = height
        applyAutoHeight()
    }

    private func recordFrameEdit(from before: CGRect, to after: CGRect) {
        guard !isHiding else { return }
        placement.recordEdit(from: before, to: after)
        if abs(before.width - after.width) > LetterGeometry.sizeTolerance { applyAutoHeight() }
    }

    /// 未手动改高时，随聊天内容向下展开到自动上限，不移动左右和顶部。
    private func applyAutoHeight() {
        guard panel.isVisible, !isHiding, !panel.isDraggingFrame, !placement.hasManualHeight,
              let visible = FloatingPanel.visibleFrame(for: panel.frame) else { return }
        let newFrame = LetterGeometry.autoSized(panel.frame, in: visible,
                                                desiredPaperHeight: desiredPaperHeight,
                                                configured: settings.isConfigured)
        if newFrame != panel.frame { panel.setFrame(newFrame, display: true) }
    }

    private func restoreFrame(_ previousFrame: CGRect?) {
        let anchor = previousFrame ?? placement.savedFrame
        guard let visible = FloatingPanel.visibleFrame(for: anchor) else { return }
        let paperHeight = settings.isConfigured ? LetterGeometry.minPaperHeight : LetterGeometry.setupPaperHeight
        let base = anchor.map { recoveredFrame($0, fallback: visible) }
            ?? LetterGeometry.defaultFrame(in: visible, paperHeight: paperHeight)
        let frame = placement.hasManualHeight
            ? base
            : LetterGeometry.autoSized(base, in: visible, desiredPaperHeight: desiredPaperHeight,
                                       configured: settings.isConfigured)
        panel.setFrame(frame, display: false)
    }

    private func recoveredFrame(_ frame: CGRect, fallback: CGRect) -> CGRect {
        let recovered = LetterGeometry.restored(frame, on: NSScreen.screens.map(\.visibleFrame), fallback: fallback)
        placement.saveFrame(recovered)
        return recovered
    }

    /// 只响应屏幕变化，不在拖动结束时把贴边窗口拉回屏幕内。
    private func recoverVisibleFrame() {
        guard panel.isVisible, !isHiding, !panel.isDraggingFrame,
              let visible = FloatingPanel.visibleFrame(for: panel.frame) else { return }
        let recovered = recoveredFrame(panel.frame, fallback: visible)
        if recovered != panel.frame { panel.setFrame(recovered, display: true) }
    }

    // MARK: Service menu

    /// Pressing the stamp names the model writing the letter and offers Settings.
    private func showServiceMenu() {
        let menu = NSMenu()
        if let service = settings.service {
            let header = NSMenuItem(title: "Written by \(service.model)", action: nil, keyEquivalent: "")
            header.isEnabled = false
            header.toolTip = service.summary
            menu.addItem(header)
            menu.addItem(.separator())
        }
        menu.addItem(ClosureMenuItem(title: "Settings…") { [weak self] in self?.openSettings() })
        menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
    }

    // MARK: Attachments

    private func showAttachMenu() {
        let menu = NSMenu()
        let paste = ClosureMenuItem(title: "Paste from Clipboard") { [weak self] in self?.viewModel.pasteFromClipboard() }
        paste.keyEquivalent = "v"
        paste.keyEquivalentModifierMask = .command
        menu.addItem(paste)
        let capture = ClosureMenuItem(title: "Capture and Explain…") { [weak self] in self?.viewModel.captureScreen() }
        menu.autoenablesItems = false
        menu.addItem(capture)
        menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
    }

    /// The letter gets out of the way while the user drags out a region, then comes back
    /// exactly as it was — conversation, size and all.
    private func stepAsideForCapture(_ completion: @escaping (Result<ImageData, Error>?) -> Void) {
        guard !captureInProgress else { return completion(nil) }
        guard ScreenCapture.isAllowed else {
            viewModel.keepingOpen { ScreenCapture.requestPermission() }
            completion(.failure(ScreenCaptureError.permissionNeeded))
            return
        }
        if isHiding { finishHiding() }
        captureInProgress = true
        let wasVisible = panel.isVisible
        let wasKey = panel.isKeyWindow
        let session = viewModel.conversationID
        conceal()
        let previousFrame = wasVisible ? panel.frame : nil
        ScreenCapture.captureRegion { [weak self] result in
            guard let self else { return }
            self.captureInProgress = false
            guard self.viewModel.conversationID == session else { return }
            if result != nil {
                self.show(restoring: previousFrame)
            } else if wasVisible {
                self.panel.orderFront(nil)
                self.recoverVisibleFrame()
                self.viewModel.setVisible(true)
                self.installMonitors()
                if wasKey { self.panel.makeKey() }
            }
            completion(result)
        }
    }

    // MARK: Event monitors

    private func installMonitors() {
        if keyMonitor == nil {
            keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                let consumed: Bool = MainActor.assumeIsolated {
                    switch event.keyCode {
                    case 53: return self?.handleEscape(event) ?? false // kVK_Escape
                    case 9: return self?.handlePasteImage(event) ?? false // kVK_ANSI_V
                    case 8: return self?.handleCopyAnswer(event) ?? false // kVK_ANSI_C
                    default: return false
                    }
                }
                return consumed ? nil : event
            }
        }
    }

    /// The focused text view swallows `cancelOperation:`, so catch Esc before it does.
    private func handleEscape(_ event: NSEvent) -> Bool {
        guard event.window === panel else { return false }
        // Let Esc cancel an in-progress input-method composition (e.g. Pinyin) first.
        // SwiftUI's text field may not leave its editor as first responder, so also ask
        // the window's shared field editor.
        if let editor = panel.firstResponder as? NSTextInputClient, editor.hasMarkedText() {
            return false
        }
        if let editor = panel.fieldEditor(false, for: nil) as? NSTextView, editor.hasMarkedText() {
            return false
        }
        if dismissLocalInteraction?() == true { return true }
        hide()
        return true
    }

    /// ⌘V with a picture on the clipboard: seal it in, since the field can't hold it.
    private func handlePasteImage(_ event: NSEvent) -> Bool {
        guard event.window === panel,
              event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
              let image = Clipboard.pictureToSeal()
        else { return false }
        viewModel.pasteImage(image)
        return true
    }

    /// ⌘C with nothing selected copies the latest answer; with a selection it copies that,
    /// as everywhere else.
    private func handleCopyAnswer(_ event: NSEvent) -> Bool {
        guard event.window === panel,
              event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
              !viewModel.isStreaming,
              let answer = viewModel.lastAnswer,
              !hasSelectionToCopy()
        else { return false }
        viewModel.copy(answer)
        return true
    }

    /// Whether whatever would take a plain ⌘C (the question field, or answer text the user
    /// selected) has something selected.
    private func hasSelectionToCopy() -> Bool {
        let copy = #selector(NSText.copy(_:))
        guard let target = NSApp.target(forAction: copy, to: nil, from: nil) else { return false }
        // Mid-composition (e.g. Pinyin), ⌘C belongs to the input method, as Esc does.
        if let textView = target as? NSTextView { return textView.selectedRange().length > 0 || textView.hasMarkedText() }
        guard let validator = target as? NSMenuItemValidation else { return true }
        return validator.validateMenuItem(NSMenuItem(title: "", action: copy, keyEquivalent: ""))
    }

    private func removeMonitors() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
    }
}

/// An `NSMenuItem` that runs a closure.
final class ClosureMenuItem: NSMenuItem {
    private let handler: () -> Void

    init(title: String, handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(fire), keyEquivalent: "")
        target = self
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    @objc private func fire() { handler() }
}

/// A short-lived rendered image, never a live conversation model or a file on disk.
struct BurningSnapshot: View {
    let image: NSImage
    let margins: EdgeInsets
    let start: Date
    private let field: BurnField
    private let paperSize: CGSize

    init(image: NSImage, margins: EdgeInsets, start: Date) {
        self.image = image
        self.margins = margins
        self.start = start
        let paperSize = CGSize(
            width: max(1, image.size.width - margins.leading - margins.trailing),
            height: max(1, image.size.height - margins.top - margins.bottom)
        )
        self.paperSize = paperSize
        self.field = BurnField(size: paperSize)
    }

    var body: some View {
        TimelineView(.animation) { timeline in
            let progress = BurnField.progress(elapsed: timeline.date.timeIntervalSince(start))
            ZStack(alignment: .top) {
                // Fade the shadow out as the first flames catch so no outline lingers in the margins.
                SheetShadow()
                    .opacity(1 - min(max(progress * 3, 0), 1))
                Color.clear
                    .frame(width: paperSize.width, height: paperSize.height)
                    .overlay(alignment: .topLeading) {
                        Image(nsImage: image)
                            .resizable()
                            .frame(width: image.size.width, height: image.size.height)
                            .offset(x: -margins.leading, y: -margins.top)
                    }
                    .clipShape(DeckledSheet())
                    .modifier(BurningLetter(field: field, progress: progress))
            }
            .frame(width: paperSize.width, height: paperSize.height)
        }
        .padding(margins)
        .frame(width: image.size.width, height: image.size.height)
        .accessibilityHidden(true)
    }
}
