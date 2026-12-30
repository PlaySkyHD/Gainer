import AVFoundation
import AudioToolbox
import Flutter
import Foundation
import UserNotifications

/// Steuerung der Audio-Session, in Tests ersetzbar. `AVAudioSession` erfüllt sie.
protocol TimerAudioSessionControlling: AnyObject {
  func setCategory(
    _ category: AVAudioSession.Category, mode: AVAudioSession.Mode, options: AVAudioSession.CategoryOptions) throws
  func setActive(_ active: Bool, options: AVAudioSession.SetActiveOptions) throws
}

extension AVAudioSession: TimerAudioSessionControlling {}

/// Audio-Session der Timertöne: hörbar auch im Stummmodus, andere Wiedergabe läuft
/// weiter und wird nur während des Tons leiser. Jeder Ton bekommt eine Marke; nur
/// die jüngste gibt die Session wieder frei, damit ein abgelöster Ton den neuen
/// nicht abschneidet.
@MainActor
final class TimerSoundSession {
  static let category: AVAudioSession.Category = .playback
  static let options: AVAudioSession.CategoryOptions = [.mixWithOthers, .duckOthers]

  private let session: TimerAudioSessionControlling
  private var latestToken = 0
  private var isActive = false

  init(session: TimerAudioSessionControlling? = nil) {
    self.session = session ?? AVAudioSession.sharedInstance()
  }

  /// Aktiviert die Session für einen neuen Ton und liefert dessen Marke.
  func activate() throws -> Int {
    try session.setCategory(Self.category, mode: .default, options: Self.options)
    try session.setActive(true, options: [])
    latestToken += 1
    isActive = true
    return latestToken
  }

  /// Gibt die Session frei, wenn [token] der jüngste Ton ist; andere Apps werden
  /// wieder laut.
  func release(_ token: Int) {
    guard isActive, token == latestToken else { return }
    isActive = false
    try? session.setActive(false, options: .notifyOthersOnDeactivation)
  }
}

/// Meldet Ende oder Abbruch eines Timertons an `NativeTimerSounds`.
private final class TimerSoundPlayerDelegate: NSObject, AVAudioPlayerDelegate {
  weak var owner: NativeTimerSounds?
  let token: Int

  init(owner: NativeTimerSounds, token: Int) {
    self.owner = owner
    self.token = token
  }

  func audioPlayerDidFinishPlaying(_: AVAudioPlayer, successfully _: Bool) {
    notifyEnded()
  }

  func audioPlayerDecodeErrorDidOccur(_: AVAudioPlayer, error _: Error?) {
    notifyEnded()
  }

  private func notifyEnded() {
    let owner = self.owner
    let token = self.token
    Task { @MainActor in
      owner?.playbackEnded(token: token)
    }
  }
}

/// Timertöne: Wiedergabe in der App und Ton der Benachrichtigung „Pause vorbei“.
/// Die WAV-Dateien liegen als Flutter-Assets im App-Bundle und werden bei Bedarf
/// nach `Library/Sounds/` kopiert, wo `UNNotificationSound(named:)` sie findet.
@MainActor
final class NativeTimerSounds {
  nonisolated static let defaultSoundId = "digital_alarm"
  nonisolated static let systemSoundId = "system"
  nonisolated static let knownSoundIds: Set<String> = [
    "digital_alarm", "boxing_bell", "radar", "bike_bell", "gong", "chime", "pulse",
  ]

  /// Id des iOS-Standardtons für `AudioServicesPlaySystemSound`.
  private static let systemSoundServiceId: SystemSoundID = 1005

  private let fileManager: FileManager
  private let session: TimerSoundSession
  private let playSystemSound: (SystemSoundID, @escaping @Sendable () -> Void) -> Void
  private var player: AVAudioPlayer?
  private var playerDelegate: TimerSoundPlayerDelegate?
  private var systemSoundsPlaying = 0

  /// Ob gerade ein Timerton spielt, auch der iOS-Standardton. Er läuft ohne die
  /// Audio-Session der App; ein unterbrochener Ton zählt nicht.
  var isPlaying: Bool { systemSoundsPlaying > 0 || player?.isPlaying == true }

  /// [playSystemSound] spielt den iOS-Standardton und meldet sein Ende.
  init(
    fileManager: FileManager = .default,
    session: TimerSoundSession? = nil,
    playSystemSound: @escaping (SystemSoundID, @escaping @Sendable () -> Void) -> Void = {
      AudioServicesPlaySystemSoundWithCompletion($0, $1)
    }
  ) {
    self.fileManager = fileManager
    self.session = session ?? TimerSoundSession()
    self.playSystemSound = playSystemSound
  }

  /// Gültige Sound-Id; unbekannte Werte fallen auf den Standardton zurück.
  nonisolated static func resolvedSoundId(_ soundId: String) -> String {
    if soundId == systemSoundId || knownSoundIds.contains(soundId) { return soundId }
    return defaultSoundId
  }

  /// Dateiname der WAV-Datei zur Sound-Id; nil für den iOS-Standardton.
  /// Unbekannte Ids ergeben die Datei des Standardtons.
  nonisolated static func fileName(forSoundId soundId: String) -> String? {
    let resolved = resolvedSoundId(soundId)
    return resolved == systemSoundId ? nil : "\(resolved).wav"
  }

  /// Ton der Benachrichtigung. Fehlt die Datei, bleibt es beim Systemton.
  func notificationSound(forSoundId soundId: String) -> UNNotificationSound {
    guard let fileName = Self.fileName(forSoundId: soundId),
      installForNotifications(fileName: fileName)
    else {
      return .default
    }
    return UNNotificationSound(named: UNNotificationSoundName(rawValue: fileName))
  }

  func play(soundId: String) throws {
    guard let fileName = Self.fileName(forSoundId: soundId) else {
      systemSoundsPlaying += 1
      playSystemSound(Self.systemSoundServiceId) { [weak self] in
        Task { @MainActor [weak self] in self?.systemSoundsPlaying -= 1 }
      }
      return
    }
    guard let path = bundledPath(fileName: fileName) else {
      throw PigeonError(code: "timer_sound_unavailable", message: "The timer sound file is missing.", details: nil)
    }
    let next: AVAudioPlayer
    let activeToken: Int
    do {
      // Erst der Player: Scheitert er, darf die Session des laufenden Tons nicht enden.
      next = try AVAudioPlayer(contentsOf: URL(fileURLWithPath: path))
      activeToken = try session.activate()
    } catch {
      throw PigeonError(code: "timer_sound_failed", message: "The timer sound could not be played.", details: "\(error)")
    }
    let delegate = TimerSoundPlayerDelegate(owner: self, token: activeToken)
    next.delegate = delegate
    player?.stop()
    // Player und Delegate bleiben bis zum nächsten Ton, sonst endet die Wiedergabe sofort.
    player = next
    playerDelegate = delegate
    next.prepareToPlay()
    guard next.play() else {
      // Dart spielt dann ersatzweise den Systemton; die Mitteilung im Vordergrund hat keinen.
      session.release(activeToken)
      throw PigeonError(code: "timer_sound_failed", message: "The timer sound did not start.", details: nil)
    }
  }

  /// Ende eines Tons: Die Session wird frei, sofern kein neuerer Ton läuft.
  func playbackEnded(token: Int) {
    session.release(token)
  }

  private func bundledPath(fileName: String) -> String? {
    let key = FlutterDartProject.lookupKey(forAsset: "assets/sounds/\(fileName)")
    return Bundle.main.path(forResource: key, ofType: nil)
  }

  /// Kopiert die Datei einmalig nach `Library/Sounds/`. False, wenn das nicht gelingt.
  private func installForNotifications(fileName: String) -> Bool {
    guard let library = fileManager.urls(for: .libraryDirectory, in: .userDomainMask).first else { return false }
    let directory = library.appendingPathComponent("Sounds", isDirectory: true)
    let target = directory.appendingPathComponent(fileName)
    if fileManager.fileExists(atPath: target.path) { return true }
    guard let source = bundledPath(fileName: fileName) else { return false }
    do {
      try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
      try fileManager.copyItem(atPath: source, toPath: target.path)
      return true
    } catch {
      return false
    }
  }
}
