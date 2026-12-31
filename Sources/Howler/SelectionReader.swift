import AppKit
import ApplicationServices
import HowlerCore

/// The front app's selected text. Accessibility is checked without prompting; the system
/// permission dialog is never raised from launch or from this read.
enum AccessibilitySelection {
    static var isTrusted: Bool { AXIsProcessTrusted() }

    static func selectedText() -> String? {
        guard isTrusted else { return nil }
        let system = AXUIElementCreateSystemWide()
        guard let focused = copyAttribute(system, kAXFocusedUIElementAttribute) else { return nil }
        guard CFGetTypeID(focused as CFTypeRef) == AXUIElementGetTypeID() else { return nil }
        let element = focused as! AXUIElement
        guard let value = copyAttribute(element, kAXSelectedTextAttribute),
              let text = value as? String
        else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func copyAttribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(element, name as CFString, &value)
        return error == .success ? value : nil
    }
}

/// Posts ⌘C only after the caller has confirmed Accessibility permission.
enum SyntheticCopy {
    static func post() {
        guard let source = CGEventSource(stateID: .combinedSessionState),
              let down = CGEvent(keyboardEventSource: source, virtualKey: 8, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: 8, keyDown: false)
        else { return }
        down.flags = .maskCommand
        up.flags = .maskCommand
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
    }
}

/// A complete copy of one pasteboard, including types that are not plain text.
struct PasteboardArchive: Equatable {
    struct Payload: Equatable {
        var type: String
        var data: Data
    }

    struct Item: Equatable {
        var payloads: [Payload]
    }

    static let transientType = "org.nspasteboard.TransientType"
    var items: [Item]

    static func read(_ board: NSPasteboard) -> PasteboardArchive {
        let items = (board.pasteboardItems ?? []).map { item in
            Item(payloads: item.types.compactMap { type in
                guard let data = item.data(forType: type) else { return nil }
                return Payload(type: type.rawValue, data: data)
            })
        }
        return PasteboardArchive(items: items)
    }

    func write(to board: NSPasteboard) {
        board.clearContents()
        guard !items.isEmpty else { return }
        let restored = items.map { archived in
            let item = NSPasteboardItem()
            for payload in archived.payloads {
                item.setData(payload.data, forType: NSPasteboard.PasteboardType(payload.type))
            }
            return item
        }
        board.writeObjects(restored)
    }

    static func markTransient(_ board: NSPasteboard) {
        let type = NSPasteboard.PasteboardType(transientType)
        guard board.addTypes([type], owner: nil) != 0 else { return }
        board.setData(Data(), forType: type)
    }

    /// Rewrite the backup only after the board actually changed, so an untouched clipboard stays put.
    static func shouldRestore(changeCountBefore: Int, changeCountAfter: Int) -> Bool {
        changeCountBefore != changeCountAfter
    }
}

/// Snapshot, simulated copy, then restore. Tests pass their own pasteboard and skip the key event.
enum ClipboardSelection {
    static func capture(
        board: NSPasteboard = .general,
        attempts: Int = 10,
        pauseNanoseconds: UInt64 = 30_000_000,
        restoreDelayNanoseconds: UInt64 = 80_000_000,
        postCopy: () -> Void
    ) async -> String? {
        let archived = PasteboardArchive.read(board)
        let before = board.changeCount
        postCopy()
        let found = await waitForString(board: board, previousCount: before, attempts: attempts, pauseNanoseconds: pauseNanoseconds)
        if found != nil { PasteboardArchive.markTransient(board) }
        if PasteboardArchive.shouldRestore(changeCountBefore: before, changeCountAfter: board.changeCount) {
            try? await Task.sleep(nanoseconds: restoreDelayNanoseconds)
            archived.write(to: board)
        }
        return found
    }

    private static func waitForString(
        board: NSPasteboard,
        previousCount: Int,
        attempts: Int,
        pauseNanoseconds: UInt64
    ) async -> String? {
        for _ in 0..<attempts {
            if board.changeCount != previousCount,
               let text = board.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines),
               !text.isEmpty {
                return text
            }
            try? await Task.sleep(nanoseconds: pauseNanoseconds)
        }
        return nil
    }
}
