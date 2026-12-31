import Foundation

/// Keys the letter handles itself. Input-method composition always wins, and Tab only switches
/// mode while the writing line is focused so other controls keep their focus order.
public enum LetterKeys {
    public enum Action: Equatable, Sendable {
        case toggleMode
        case copyAndConceal
        case copyLatest
    }

    public static let tabKeyCode: UInt16 = 48
    public static let cKeyCode: UInt16 = 8

    public static func action(
        keyCode: UInt16,
        modifiers: ComposerInput.Modifiers,
        isComposing: Bool,
        composerFocused: Bool,
        hasTextSelection: Bool,
        hasFinishedAnswer: Bool,
        isStreaming: Bool
    ) -> Action? {
        guard !isComposing else { return nil }
        if keyCode == tabKeyCode, modifiers.isEmpty, composerFocused { return .toggleMode }
        let canCopy = hasFinishedAnswer && !isStreaming
        if (keyCode == ComposerInput.returnKeyCode || keyCode == ComposerInput.keypadEnterKeyCode),
           modifiers == .command, canCopy {
            return .copyAndConceal
        }
        if keyCode == cKeyCode, modifiers == .command, !hasTextSelection, canCopy {
            return .copyLatest
        }
        return nil
    }
}
