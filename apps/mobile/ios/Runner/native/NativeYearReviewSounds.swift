import AVFoundation
import Flutter
import Foundation

/// Sounds des Jahresrückblicks. Anders als Timertöne folgen sie dem Stummschalter und
/// lassen andere Wiedergabe unverändert.
@MainActor
final class NativeYearReviewSounds {
  /// Mischt sich mit anderer Wiedergabe und ist bei stummem iPhone still.
  static let category: AVAudioSession.Category = .ambient
  nonisolated static let knownSoundIds: Set<String> = ["step", "count", "impact", "chord", "finale"]

  private let session: TimerAudioSessionControlling
  private let isSessionInUse: @MainActor () -> Bool
  private var player: AVAudioPlayer?

  /// [isSessionInUse] meldet einen laufenden Timerton oder eine Ansage. Alle teilen sich
  /// eine Audio-Session; ein Wechsel der Kategorie träfe deren Ton.
  init(session: TimerAudioSessionControlling? = nil, isSessionInUse: @escaping @MainActor () -> Bool) {
    self.session = session ?? AVAudioSession.sharedInstance()
    self.isSessionInUse = isSessionInUse
  }

  func play(soundId: String) throws {
    stop()
    guard Self.knownSoundIds.contains(soundId), let path = Self.path(soundId: soundId) else {
      throw PigeonError(code: "year_review_sound_unavailable", message: "The sound is missing.", details: nil)
    }
    if isSessionInUse() { return }
    do {
      try session.setCategory(Self.category, mode: .default, options: [])
      let next = try AVAudioPlayer(contentsOf: URL(fileURLWithPath: path))
      player = next
      next.play()
    } catch {
      throw PigeonError(
        code: "year_review_sound_failed", message: "The sound could not be played.", details: "\(error)")
    }
  }

  func stop() {
    player?.stop()
    player = nil
  }

  private static func path(soundId: String) -> String? {
    let key = FlutterDartProject.lookupKey(forAsset: "assets/sounds/year_review/\(soundId).wav")
    return Bundle.main.path(forResource: key, ofType: nil)
  }
}
