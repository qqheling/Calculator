import AVFoundation
import UIKit

/// 语音播报按键和结果，按设置开关
@MainActor
enum Speaker {
    static let keysKey = "speak.keys"
    static let resultKey = "speak.result"

    private static let synthesizer = AVSpeechSynthesizer()

    static func key(_ text: String) {
        guard UserDefaults.standard.bool(forKey: keysKey) else { return }
        say(SpeechText.key(text))
    }

    /// 按 = 后播报；开着旁白时改由旁白朗读，避免两个声音重叠
    static func result(_ text: String) {
        let spoken = SpeechText.result(text)
        if UIAccessibility.isVoiceOverRunning {
            UIAccessibility.post(notification: .announcement, argument: spoken)
        } else if UserDefaults.standard.bool(forKey: resultKey) {
            say(spoken)
        }
    }

    static func message(_ text: String) {
        if UIAccessibility.isVoiceOverRunning {
            UIAccessibility.post(notification: .announcement, argument: text)
        } else if UserDefaults.standard.bool(forKey: resultKey) {
            say(text)
        }
    }

    private static func say(_ text: String) {
        guard !UIAccessibility.isVoiceOverRunning else { return }
        // playback：静音开关打开时也能听到；播报时压低其他声音
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers, .mixWithOthers])
        synthesizer.stopSpeaking(at: .immediate)
        let u = AVSpeechUtterance(string: text)
        u.voice = AVSpeechSynthesisVoice(language: "zh-CN")
        synthesizer.speak(u)
    }
}
