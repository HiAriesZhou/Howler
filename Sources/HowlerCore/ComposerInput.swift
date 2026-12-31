import Foundation

/// Pure return-key and submission rules for the letter composer.
public enum ComposerReturnKey {
    public struct Modifiers: OptionSet, Equatable, Sendable {
        public let rawValue: UInt8

        public init(rawValue: UInt8) { self.rawValue = rawValue }

        public static let shift = Self(rawValue: 1 << 0)
        public static let option = Self(rawValue: 1 << 1)
        public static let control = Self(rawValue: 1 << 2)
        public static let command = Self(rawValue: 1 << 3)
    }

    /// `kVK_Return`
    public static let returnKeyCode: UInt16 = 36
    /// `kVK_ANSI_KeypadEnter`
    public static let keypadEnterKeyCode: UInt16 = 76

    /// Shift+Return and Option+Return insert a literal newline into the draft.
    /// Plain Return sends, and IME composition always keeps the key event.
    public static func insertsNewline(keyCode: UInt16, modifiers: Modifiers, isComposing: Bool) -> Bool {
        guard !isComposing,
              keyCode == returnKeyCode || keyCode == keypadEnterKeyCode
        else { return false }
        return modifiers == .shift || modifiers == .option
    }

    /// Normalizes line endings to `\n` and trims only outer whitespace/newlines,
    /// preserving all inline newlines and blank lines inside the message.
    public static func submissionText(from input: String) -> String {
        PastedText.normalizedLineEndings(input)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
