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
                registerDismiss: { [weak self] dismiss in self?.dismissLocalInteraction = dismiss },
                onDesiredHeight: { [weak self] height in self?.setDesiredPaperHeight(height) }
            )
        )
        hosting.sizingOptions = []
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
        panel.onDismiss = { [weak self] in self?.closeLetter() }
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

    func toggle() {
        if panel.isVisible && panel.isKeyWindow { conceal() } else { show() }
    }

    /// ⌥T. Read the front app's selection before this window becomes key, then translate it.
    func beginTranslationShortcut() {
        let selection = AccessibilitySelection.selectedText()
        if let selection {
            revealTranslation(selection)
            return
        }
        guard !panel.isKeyWindow, AccessibilitySelection.isTrusted else {
            revealTranslation(nil)
            return
        }
        Task { @MainActor in
            let text = await ClipboardSelection.capture(postCopy: SyntheticCopy.post)
            self.revealTranslation(text)
        }
    }

    private func revealTranslation(_ text: String?) {
        viewModel.purpose = .translate
        show()
        if let text { viewModel.submitTranslation(text) }
    }

    func show() { show(restoring: nil) }

    private func show(restoring previousFrame: CGRect?) {
        settings.reload()
        updateResizeMinimum()
        if !panel.isVisible { restoreFrame(previousFrame) }
        viewModel.panelDidOpen(
            reduceMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,
            candlelit: NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        )
        panel.makeKeyAndOrderFront(nil)
        installMonitors()
    }

    /// Temporarily put the letter aside without changing its conversation or queue.
    func conceal() {
        panel.finishFrameGesture()
        if panel.isVisible { placement.saveFrame(panel.frame) }
        removeMonitors()
        panel.orderOut(nil)
        viewModel.setVisible(false)
    }

    /// 立即关闭并清空对话。先取消请求，再将视图标为不可见，避免推进排队任务。
    func closeLetter() {
        guard panel.isVisible else { return }
        removeMonitors()
        panel.orderOut(nil)
        panel.finishFrameGesture()
        viewModel.reset()
        viewModel.setVisible(false)
        desiredPaperHeight = 0
        placement = LetterPlacement()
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
        guard abs(height - desiredPaperHeight) > LetterGeometry.sizeTolerance else { return }
        desiredPaperHeight = height
        applyAutoHeight()
    }

    private func recordFrameEdit(from before: CGRect, to after: CGRect) {
        placement.recordEdit(from: before, to: after)
        if abs(before.width - after.width) > LetterGeometry.sizeTolerance { applyAutoHeight() }
    }

    /// 未手动改高时，随聊天内容向下展开到自动上限，不移动左右和顶部。
    private func applyAutoHeight() {
        guard panel.isVisible, !panel.isDraggingFrame, !placement.hasManualHeight,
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
        guard panel.isVisible, !panel.isDraggingFrame,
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
                    if let action = self?.letterKeyAction(event) {
                        switch action {
                        case .toggleMode:
                            self?.viewModel.togglePurpose()
                        case .copyAndConceal:
                            if let answer = self?.viewModel.lastAnswer {
                                self?.viewModel.copy(answer)
                                self?.conceal()
                            }
                        case .copyLatest:
                            if let answer = self?.viewModel.lastAnswer { self?.viewModel.copy(answer) }
                        }
                        return true
                    }
                    switch event.keyCode {
                    case 53: return self?.handleEscape(event) ?? false // kVK_Escape
                    case ComposerInput.returnKeyCode, ComposerInput.keypadEnterKeyCode:
                        return self?.handleInlineNewline(event) ?? false
                    case 9: return self?.handlePasteImage(event) ?? false // kVK_ANSI_V
                    default: return false
                    }
                }
                return consumed ? nil : event
            }
        }
    }

    /// Shift+Return and Option+Return insert a newline in the composer without submitting.
    private func handleInlineNewline(_ event: NSEvent) -> Bool {
        guard event.window === panel else { return false }
        let sharedMarked = (panel.fieldEditor(false, for: nil) as? NSTextView)?.hasMarkedText() ?? false
        return Self.dispatchInlineNewline(
            keyCode: event.keyCode,
            modifierFlags: event.modifierFlags,
            editor: activeComposerEditor(),
            hasMarkedText: sharedMarked
        )
    }

    private func activeComposerEditor() -> NSTextView? {
        if let editor = panel.firstResponder as? NSTextView, editor.isEditable, editor.isFieldEditor {
            return editor
        }
        if let field = panel.firstResponder as? NSTextField,
           let editor = field.currentEditor() as? NSTextView,
           editor.isEditable {
            return editor
        }
        return nil
    }

    static func dispatchInlineNewline(
        keyCode: UInt16,
        modifierFlags: NSEvent.ModifierFlags,
        editor: NSTextView?,
        hasMarkedText: Bool = false
    ) -> Bool {
        guard let editor, editor.isEditable, editor.isFieldEditor else { return false }
        let composing = hasMarkedText || editor.hasMarkedText()
        guard ComposerInput.insertsNewline(
            keyCode: keyCode,
            modifiers: composerModifiers(modifierFlags),
            isComposing: composing
        ) else { return false }
        editor.insertNewlineIgnoringFieldEditor(nil)
        return true
    }

    static func composerModifiers(_ flags: NSEvent.ModifierFlags) -> ComposerInput.Modifiers {
        let relevant = flags.intersection(.deviceIndependentFlagsMask)
        var result: ComposerInput.Modifiers = []
        if relevant.contains(.shift) { result.insert(.shift) }
        if relevant.contains(.option) { result.insert(.option) }
        if relevant.contains(.control) { result.insert(.control) }
        if relevant.contains(.command) { result.insert(.command) }
        return result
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
        closeLetter()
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

    private func letterKeyAction(_ event: NSEvent) -> LetterKeys.Action? {
        guard event.window === panel else { return nil }
        return LetterKeys.action(
            keyCode: event.keyCode,
            modifiers: Self.composerModifiers(event.modifierFlags),
            isComposing: isComposing(),
            composerFocused: activeComposerEditor() != nil,
            hasTextSelection: hasSelectionToCopy(),
            hasFinishedAnswer: viewModel.lastAnswer != nil,
            isStreaming: viewModel.isStreaming
        )
    }

    private func isComposing() -> Bool {
        if let editor = panel.firstResponder as? NSTextInputClient, editor.hasMarkedText() { return true }
        if let editor = panel.fieldEditor(false, for: nil) as? NSTextView, editor.hasMarkedText() { return true }
        return false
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
