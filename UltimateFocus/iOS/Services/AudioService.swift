import AVFoundation
import UIKit

/// 알림음과 배경음악 재생
@MainActor
final class AudioService {
    static let shared = AudioService()

    private var ambientPlayer: AVAudioPlayer?
    private var ambientID: String?
    private var alarmPlayer: AVAudioPlayer?
    private var previewPlayer: AVAudioPlayer?
    private var previewStopWork: DispatchWorkItem?

    static var musicDirectory: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Music", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// "file:이름.mp3" 은 사용자가 추가한 음악, 그 외는 앱에 들어있는 wav
    func url(for soundID: String) -> URL? {
        if soundID == "none" { return nil }
        if soundID.hasPrefix("file:") {
            let name = String(soundID.dropFirst(5))
            let u = Self.musicDirectory.appendingPathComponent(name)
            return FileManager.default.fileExists(atPath: u.path) ? u : nil
        }
        return Bundle.main.url(forResource: soundID, withExtension: "wav")
    }

    private func activateSession() {
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? s.setActive(true)
    }

    // MARK: 배경음악

    func startAmbient(_ soundID: String, volume: Double) {
        if let p = ambientPlayer, p.isPlaying, ambientID == soundID {
            p.volume = Float(volume)
            return
        }
        stopAmbient(fade: false)
        guard let url = url(for: soundID) else { return }
        activateSession()
        guard let p = try? AVAudioPlayer(contentsOf: url) else { return }
        p.numberOfLoops = -1
        p.volume = 0
        p.prepareToPlay()
        p.play()
        p.setVolume(Float(volume), fadeDuration: 2)
        ambientPlayer = p
        ambientID = soundID
    }

    func setAmbientVolume(_ volume: Double) {
        ambientPlayer?.volume = Float(volume)
    }

    func stopAmbient(fade: Bool = true) {
        guard let p = ambientPlayer else { return }
        ambientPlayer = nil
        ambientID = nil
        if fade {
            p.setVolume(0, fadeDuration: 1.2)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) { p.stop() }
        } else {
            p.stop()
        }
    }

    // MARK: 알림음

    func playAlarm(_ soundID: String) {
        guard let url = url(for: soundID) else { return }
        activateSession()
        alarmPlayer = try? AVAudioPlayer(contentsOf: url)
        alarmPlayer?.volume = 1
        alarmPlayer?.play()
    }

    /// 설정 화면에서 미리 듣기 (최대 6초)
    func preview(_ soundID: String, volume: Double = 1) {
        stopPreview()
        guard let url = url(for: soundID) else { return }
        activateSession()
        previewPlayer = try? AVAudioPlayer(contentsOf: url)
        previewPlayer?.volume = Float(volume)
        previewPlayer?.play()
        let work = DispatchWorkItem { [weak self] in self?.stopPreview() }
        previewStopWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 6, execute: work)
    }

    func stopPreview() {
        previewStopWork?.cancel()
        previewStopWork = nil
        previewPlayer?.stop()
        previewPlayer = nil
    }
}

/// 진동
@MainActor
enum Haptics {
    static func tick(_ level: HapticLevel) {
        switch level {
        case .off: return
        case .normal: UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .strong: UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
        }
    }

    static func success(_ level: HapticLevel) {
        guard level != .off else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}
