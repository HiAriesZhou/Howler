import AVFoundation

/// Speaks a looked-up English word with the Mac's offline American voice.
/// Failure stays quiet: a missing voice or a speech error must not surface in the letter.
enum AmericanSpeech {
    private static let speaker = AVSpeechSynthesizer()

    static func speak(_ text: String) {
        let word = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !word.isEmpty, word.count <= 80 else { return }
        guard word.unicodeScalars.allSatisfy({ $0.value >= 32 }) else { return }
        do {
            try speakAmerican(word)
        } catch {
            return
        }
    }

    private enum SpeechError: Error { case unavailable }

    private static func speakAmerican(_ word: String) throws {
        guard let voice = AVSpeechSynthesisVoice(language: "en-US") else { throw SpeechError.unavailable }
        let utterance = AVSpeechUtterance(string: word)
        utterance.voice = voice
        if speaker.isSpeaking { speaker.stopSpeaking(at: .immediate) }
        speaker.speak(utterance)
    }
}
