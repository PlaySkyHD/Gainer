import Foundation

/// Aufzeichnungen der Uhr (#845) als Dateien unter `Application Support/gainer-watch-recordings`.
/// Der Dateiname ist die ID als UUID in Kleinbuchstaben; andere IDs bekommen keine Datei. Eine
/// Datei bleibt, bis das iPhone sie bestätigt. Ohne `UserDefaults` und Dateizeitstempel.
struct WatchRecordingStore {
  let directory: URL

  static func applicationSupport() -> WatchRecordingStore? {
    guard
      let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
        .first
    else { return nil }
    return WatchRecordingStore(
      directory: base.appendingPathComponent("gainer-watch-recordings", isDirectory: true))
  }

  func fileURL(for id: String) -> URL? {
    guard let uuid = UUID(uuidString: id) else { return nil }
    return directory.appendingPathComponent(uuid.uuidString.lowercased() + ".json", isDirectory: false)
  }

  /// Schreibt atomar; false bei Fehler (etwa voller Speicher), die alte Datei bleibt dann.
  @discardableResult
  func save(_ recording: GainerWatchRecording) -> Bool {
    guard let url = fileURL(for: recording.id), let data = try? JSONEncoder().encode(recording)
    else { return false }
    do {
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      try data.write(to: url, options: .atomic)
      return true
    } catch {
      return false
    }
  }

  func delete(_ id: String) {
    guard let url = fileURL(for: id) else { return }
    try? FileManager.default.removeItem(at: url)
  }

  /// Alle lesbaren Aufzeichnungen; unlesbare Dateien bleiben unberührt liegen.
  func loadAll() -> [GainerWatchRecording] {
    guard
      let urls = try? FileManager.default.contentsOfDirectory(
        at: directory, includingPropertiesForKeys: nil)
    else { return [] }
    return urls.filter { $0.pathExtension == "json" }.compactMap { url in
      guard let data = try? Data(contentsOf: url),
        let recording = try? JSONDecoder().decode(GainerWatchRecording.self, from: data),
        recording.isConsistent,
        fileURL(for: recording.id)?.lastPathComponent == url.lastPathComponent
      else { return nil }
      return recording
    }
  }
}
