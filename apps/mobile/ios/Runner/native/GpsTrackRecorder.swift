import CoreLocation
import Foundation
import UIKit

/// Ein Ort von Core Location, reduziert auf das, was der Filter braucht. Tests bauen ihn ohne
/// `CLLocationManager`.
struct GpsFix: Equatable {
  let latitude: Double
  let longitude: Double
  /// Meter; negativ heißt ungültig.
  let horizontalAccuracy: Double
  /// Meter über dem Meeresspiegel.
  let altitude: Double
  /// Meter; negativ heißt ungültig.
  let verticalAccuracy: Double
  /// m/s; negativ heißt ungültig.
  let speed: Double
  let timestamp: Date
}

extension GpsFix {
  init(location: CLLocation) {
    self.init(
      latitude: location.coordinate.latitude,
      longitude: location.coordinate.longitude,
      horizontalAccuracy: location.horizontalAccuracy,
      altitude: location.altitude,
      verticalAccuracy: location.verticalAccuracy,
      speed: location.speed,
      timestamp: location.timestamp
    )
  }
}

/// Ein gespeicherter Punkt: Millisekunden ab Start der Einheit (Wanduhr), Grad · 10⁶ und Höhe in
/// Dezimetern (nil ohne ausreichend genaue Höhe).
struct GpsTrackPoint: Equatable {
  let offsetMs: Int64
  let latitudeE6: Int64
  let longitudeE6: Int64
  let altitudeDm: Int64?
}

/// Filter je Ort (#823, Design 2). Rein, ohne Core Location.
enum GpsTrackFilter {
  /// Sportarten mit Strecke (Wire-Namen).
  static let gpsActivityTypes: Set<String> = ["Running", "Walking", "Hiking", "OutdoorCycling"]
  static let maxHorizontalAccuracyMeters = 25.0
  static let maxVerticalAccuracyMeters = 15.0
  /// Wie die Distanz in Dart und auf dem Server (Haversine).
  static let earthRadiusMeters = 6_371_008.8

  /// „Rad“ im Sinne der Grenzwerte ist nur Rad draußen; alles andere gilt als zu Fuß.
  static func isCycling(_ activityType: String) -> Bool {
    activityType == "OutdoorCycling"
  }

  static func minimumDistanceMeters(cycling: Bool) -> Double {
    cycling ? 10 : 5
  }

  static func maximumSpeedMetersPerSecond(cycling: Bool) -> Double {
    cycling ? 25 : 12
  }

  static func milliseconds(_ date: Date) -> Int64 {
    Int64((date.timeIntervalSince1970 * 1000).rounded())
  }

  static func distanceMeters(
    latitude1: Double, longitude1: Double, latitude2: Double, longitude2: Double
  ) -> Double {
    let radians = Double.pi / 180
    let phi1 = latitude1 * radians
    let phi2 = latitude2 * radians
    let deltaPhi = (latitude2 - latitude1) * radians
    let deltaLambda = (longitude2 - longitude1) * radians
    let a = sin(deltaPhi / 2) * sin(deltaPhi / 2)
      + cos(phi1) * cos(phi2) * sin(deltaLambda / 2) * sin(deltaLambda / 2)
    return 2 * earthRadiusMeters * asin(min(1, sqrt(a)))
  }

  /// Der Punkt zum Ort oder nil, wenn der Filter ihn verwirft: Genauigkeit unter 0 oder über
  /// 25 m; Zeit vor dem Start, vor `notBeforeMs` (in der Pause) oder nicht nach dem letzten
  /// Punkt; näher als der Mindestabstand (5 m zu Fuß, 10 m Rad) oder schneller als 12 bzw.
  /// 25 m/s zum letzten Punkt (Sprung). Der erste Punkt nach einer Pause (`startsSegment`) kommt
  /// ohne Abstands- und Sprungprüfung (neues Segment). Höhe nur bei vertikaler Genauigkeit
  /// 0–15 m.
  static func point(
    for fix: GpsFix,
    startedAtMs: Int64,
    notBeforeMs: Int64,
    last: GpsTrackPoint?,
    cycling: Bool,
    startsSegment: Bool
  ) -> GpsTrackPoint? {
    guard fix.horizontalAccuracy >= 0, fix.horizontalAccuracy <= maxHorizontalAccuracyMeters,
      fix.latitude.isFinite, fix.longitude.isFinite,
      fix.latitude >= -90, fix.latitude <= 90, fix.longitude >= -180, fix.longitude <= 180
    else { return nil }
    let atMs = milliseconds(fix.timestamp)
    let offsetMs = atMs - startedAtMs
    guard offsetMs >= 0, atMs >= notBeforeMs else { return nil }
    if let last {
      guard offsetMs > last.offsetMs else { return nil }
      let distance = distanceMeters(
        latitude1: Double(last.latitudeE6) / 1_000_000,
        longitude1: Double(last.longitudeE6) / 1_000_000,
        latitude2: fix.latitude,
        longitude2: fix.longitude
      )
      // Nach einer Pause beginnt ein neues Segment: kein Abstand und keine Geschwindigkeit
      // gegen den Punkt vor der Pause (Bus oder Zug in der Pause ist kein Sprung).
      if !startsSegment {
        guard distance >= minimumDistanceMeters(cycling: cycling) else { return nil }
        let seconds = Double(offsetMs - last.offsetMs) / 1000
        guard distance / seconds <= maximumSpeedMetersPerSecond(cycling: cycling) else { return nil }
      }
    }
    let altitudeDm: Int64?
    if fix.verticalAccuracy >= 0, fix.verticalAccuracy <= maxVerticalAccuracyMeters,
      fix.altitude.isFinite, (-500.0...9_000.0).contains(fix.altitude)
    {
      altitudeDm = Int64((fix.altitude * 10).rounded())
    } else {
      altitudeDm = nil
    }
    return GpsTrackPoint(
      offsetMs: offsetMs,
      latitudeE6: Int64((fix.latitude * 1_000_000).rounded()),
      longitudeE6: Int64((fix.longitude * 1_000_000).rounded()),
      altitudeDm: altitudeDm
    )
  }
}

/// Inhalt der Pufferdatei `Application Support/gainer-gps/<sessionId>.json`: Startzeit,
/// Sportart, Pausenzustand und Punkte als gleich lange Listen.
struct GpsTrackBuffer: Codable, Equatable {
  static let currentVersion = 1

  var version = GpsTrackBuffer.currentVersion
  var sessionId: String
  var activityType: String
  var startedAtUtcEpochMilliseconds: Int64
  var paused: Bool
  var offsetsMs: [Int64] = []
  var latitudesE6: [Int64] = []
  var longitudesE6: [Int64] = []
  var altitudesDm: [Int64?] = []

  var count: Int { offsetsMs.count }

  var isConsistent: Bool {
    latitudesE6.count == count && longitudesE6.count == count && altitudesDm.count == count
  }

  var lastPoint: GpsTrackPoint? {
    guard isConsistent, let index = offsetsMs.indices.last else { return nil }
    return GpsTrackPoint(
      offsetMs: offsetsMs[index],
      latitudeE6: latitudesE6[index],
      longitudeE6: longitudesE6[index],
      altitudeDm: altitudesDm[index]
    )
  }

  mutating func append(_ point: GpsTrackPoint) {
    offsetsMs.append(point.offsetMs)
    latitudesE6.append(point.latitudeE6)
    longitudesE6.append(point.longitudeE6)
    altitudesDm.append(point.altitudeDm)
  }
}

/// Zustand einer laufenden Aufzeichnung, ohne Core Location und Dateien.
struct GpsTrackRecording {
  /// Nach so vielen neuen Punkten schreibt der Recorder den Puffer.
  static let pointsPerSave = 10

  private(set) var buffer: GpsTrackBuffer
  /// Der nächste angenommene Punkt ist der erste nach einer Pause.
  private(set) var startsSegment: Bool
  /// Orte vor diesem Zeitpunkt (Start bzw. letztes Fortsetzen) gehören in die Pause.
  private(set) var notBeforeMs: Int64
  /// Letzter Ort, auch ein verworfener; nil ohne Ort bzw. bei ungültigem Wert.
  private(set) var latestHorizontalAccuracy: Double?
  private(set) var latestSpeed: Double?
  private(set) var latestAtMs: Int64?
  private(set) var unsavedPoints = 0

  /// Neue Aufzeichnung; mit dem Puffer derselben Einheit (Neustart der App) zeichnet sie mit
  /// dessen Punkten weiter. Weicht die Startzeit ab, verschieben sich die Versätze; Punkte vor
  /// dem Start entfallen.
  init(
    sessionId: String,
    activityType: String,
    startedAtMs: Int64,
    paused: Bool,
    existing: GpsTrackBuffer?
  ) {
    var buffer = GpsTrackBuffer(
      sessionId: sessionId,
      activityType: activityType,
      startedAtUtcEpochMilliseconds: startedAtMs,
      paused: paused
    )
    if let existing, existing.isConsistent,
      GpsTrackStore.isSameSession(existing.sessionId, sessionId)
    {
      let delta = existing.startedAtUtcEpochMilliseconds - startedAtMs
      for index in existing.offsetsMs.indices {
        let offset = existing.offsetsMs[index] + delta
        guard offset >= 0, offset > (buffer.offsetsMs.last ?? -1) else { continue }
        buffer.append(
          GpsTrackPoint(
            offsetMs: offset,
            latitudeE6: existing.latitudesE6[index],
            longitudeE6: existing.longitudesE6[index],
            altitudeDm: existing.altitudesDm[index]
          ))
      }
    }
    self.buffer = buffer
    self.startsSegment = paused
    self.notBeforeMs = startedAtMs
  }

  var isPaused: Bool { buffer.paused }

  var needsSave: Bool { unsavedPoints >= Self.pointsPerSave }

  /// Nimmt einen Ort an; true, wenn ein Punkt dazukam. In der Pause merkt er sich nur
  /// Genauigkeit, Geschwindigkeit und Zeit.
  @discardableResult
  mutating func receive(_ fix: GpsFix) -> Bool {
    latestHorizontalAccuracy = fix.horizontalAccuracy >= 0 ? fix.horizontalAccuracy : nil
    latestSpeed = fix.speed >= 0 ? fix.speed : nil
    latestAtMs = GpsTrackFilter.milliseconds(fix.timestamp)
    guard !buffer.paused,
      let point = GpsTrackFilter.point(
        for: fix,
        startedAtMs: buffer.startedAtUtcEpochMilliseconds,
        notBeforeMs: notBeforeMs,
        last: buffer.lastPoint,
        cycling: GpsTrackFilter.isCycling(buffer.activityType),
        startsSegment: startsSegment
      )
    else { return false }
    buffer.append(point)
    startsSegment = false
    unsavedPoints += 1
    return true
  }

  mutating func pause() {
    buffer.paused = true
  }

  /// Ab `nowMs` wieder Punkte; der erste beginnt ein neues Segment.
  mutating func resume(nowMs: Int64) {
    guard buffer.paused else { return }
    buffer.paused = false
    startsSegment = true
    notBeforeMs = nowMs
  }

  mutating func markSaved() {
    unsavedPoints = 0
  }
}

/// Pufferdateien unter `Application Support/gainer-gps`. Der Dateiname ist die Session-ID als
/// UUID in Kleinbuchstaben; andere IDs bekommen keinen Puffer, damit kein Pfad aus der Eingabe
/// entsteht.
struct GpsTrackStore {
  static let maxAge: TimeInterval = 48 * 60 * 60

  let directory: URL

  static func applicationSupport() -> GpsTrackStore? {
    guard
      let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
    else { return nil }
    return GpsTrackStore(directory: base.appendingPathComponent("gainer-gps", isDirectory: true))
  }

  static func fileName(for sessionId: String) -> String? {
    UUID(uuidString: sessionId).map { $0.uuidString.lowercased() + ".json" }
  }

  /// Gleiche Einheit unabhängig von Groß- und Kleinschreibung; ungültige IDs sind nie gleich.
  static func isSameSession(_ first: String, _ second: String) -> Bool {
    guard let name = fileName(for: first) else { return false }
    return name == fileName(for: second)
  }

  func fileURL(for sessionId: String) -> URL? {
    Self.fileName(for: sessionId).map { directory.appendingPathComponent($0, isDirectory: false) }
  }

  func load(sessionId: String) -> GpsTrackBuffer? {
    guard let url = fileURL(for: sessionId),
      let data = try? Data(contentsOf: url),
      let buffer = try? JSONDecoder().decode(GpsTrackBuffer.self, from: data),
      buffer.isConsistent,
      Self.isSameSession(buffer.sessionId, sessionId)
    else { return nil }
    return buffer
  }

  func save(_ buffer: GpsTrackBuffer) throws {
    guard let url = fileURL(for: buffer.sessionId) else {
      throw CocoaError(.fileWriteInvalidFileName)
    }
    try prepareDirectory()
    let data = try JSONEncoder().encode(buffer)
    // Schreibbar auch bei gesperrtem Bildschirm, sobald das Gerät einmal entsperrt war.
    try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
  }

  func delete(sessionId: String) {
    guard let url = fileURL(for: sessionId) else { return }
    try? FileManager.default.removeItem(at: url)
  }

  /// Löscht Puffer, die länger als 48 h nicht geschrieben wurden (abgebrochene Einheiten).
  func removeExpired(now: Date) {
    let keys: Set<URLResourceKey> = [.contentModificationDateKey]
    guard
      let files = try? FileManager.default.contentsOfDirectory(
        at: directory, includingPropertiesForKeys: Array(keys), options: [.skipsHiddenFiles])
    else { return }
    let limit = now.addingTimeInterval(-Self.maxAge)
    for file in files where file.pathExtension == "json" {
      guard let modified = try? file.resourceValues(forKeys: keys).contentModificationDate,
        modified < limit
      else { continue }
      try? FileManager.default.removeItem(at: file)
    }
  }

  private func prepareDirectory() throws {
    guard !FileManager.default.fileExists(atPath: directory.path) else { return }
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    // Ein Zwischenstand der Aufzeichnung gehört nicht ins Backup.
    var url = directory
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try? url.setResourceValues(values)
  }
}

/// Reicht die Rückrufe von Core Location an den Recorder weiter. Der Manager entsteht auf dem
/// Main Thread; Core Location ruft deshalb auf dessen Run Loop zurück.
private final class GpsLocationBridge: NSObject, CLLocationManagerDelegate {
  weak var owner: GpsTrackRecorder?

  private func onMain(_ body: @MainActor (GpsTrackRecorder) -> Void) {
    MainActor.assumeIsolated {
      if let owner { body(owner) }
    }
  }

  func locationManager(_: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    let fixes = locations.map { GpsFix(location: $0) }
    onMain { $0.receive(fixes) }
  }

  func locationManagerDidChangeAuthorization(_: CLLocationManager) {
    onMain { $0.authorizationChanged() }
  }
}

/// GPS-Aufzeichnung einer Outdoor-Einheit (#823, Design 2). Liest den Standort nur zwischen
/// `start` und `stop`, auch im Hintergrund, und hält die Punkte in einem Puffer, der einen
/// Neustart der App übersteht.
@MainActor
final class GpsTrackRecorder {
  private let store: GpsTrackStore?
  private let bridge = GpsLocationBridge()
  private var manager: CLLocationManager?
  private var recording: GpsTrackRecording?
  /// Puffer einer beendeten oder nicht aufzeichnenden Einheit, damit Lesen nicht jede Sekunde
  /// die Datei liest.
  private var cachedBuffer: GpsTrackBuffer?
  private var permissionWaiters: [CheckedContinuation<String, Never>] = []
  private var observers: [NSObjectProtocol] = []

  init(store: GpsTrackStore? = nil) {
    self.store = store ?? GpsTrackStore.applicationSupport()
    bridge.owner = self
    // Beim App-Start: Puffer abgebrochener Einheiten.
    self.store?.removeExpired(now: Date())
    let center = NotificationCenter.default
    for name in [UIApplication.didEnterBackgroundNotification, UIApplication.willTerminateNotification] {
      let observer = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
        MainActor.assumeIsolated {
          if let self { self.persist() }
        }
      }
      observers.append(observer)
    }
  }

  // MARK: - Freigabe

  /// Stand ohne Dialog: `notDetermined`, `denied`, `restricted`, `reducedAccuracy`,
  /// `whenInUse` oder `always`.
  func authorization() -> String {
    let manager = locationManager()
    return Self.authorizationName(manager.authorizationStatus, accuracy: manager.accuracyAuthorization)
  }

  /// Fragt „Beim Verwenden“ an, solange iOS noch nicht gefragt hat, und liefert den Stand erst,
  /// wenn der Nutzer entschieden hat.
  func requestPermission() async -> String {
    let manager = locationManager()
    guard manager.authorizationStatus == .notDetermined else { return authorization() }
    return await withCheckedContinuation { (continuation: CheckedContinuation<String, Never>) in
      permissionWaiters.append(continuation)
      if permissionWaiters.count == 1 {
        manager.requestWhenInUseAuthorization()
      }
    }
  }

  fileprivate func authorizationChanged() {
    // Der erste Rückruf kommt gleich nach dem Anlegen des Managers, noch ohne Entscheidung.
    guard let manager, manager.authorizationStatus != .notDetermined, !permissionWaiters.isEmpty
    else { return }
    let result = authorization()
    let waiters = permissionWaiters
    permissionWaiters.removeAll()
    for waiter in waiters {
      waiter.resume(returning: result)
    }
  }

  nonisolated static func authorizationName(
    _ status: CLAuthorizationStatus, accuracy: CLAccuracyAuthorization
  ) -> String {
    let base = baseAuthorizationName(status)
    guard base == "whenInUse" || base == "always" else { return base }
    return accuracy == .fullAccuracy ? base : "reducedAccuracy"
  }

  /// Wie `authorizationName`, aber ohne `reducedAccuracy`; die Genauigkeit meldet der Status
  /// getrennt.
  nonisolated static func baseAuthorizationName(_ status: CLAuthorizationStatus) -> String {
    switch status {
    case .notDetermined: return "notDetermined"
    case .restricted: return "restricted"
    case .denied: return "denied"
    case .authorizedAlways: return "always"
    case .authorizedWhenInUse: return "whenInUse"
    @unknown default: return "denied"
    }
  }

  // MARK: - Aufzeichnung

  func start(sessionId: String, activityType: String, startedAtMs: Int64, paused: Bool) throws {
    guard GpsTrackStore.fileName(for: sessionId) != nil,
      GpsTrackFilter.gpsActivityTypes.contains(activityType),
      startedAtMs > 0
    else {
      throw PigeonError(code: "invalid_gps_track", message: "The GPS track request is invalid.", details: nil)
    }
    if let current = recording, GpsTrackStore.isSameSession(current.buffer.sessionId, sessionId) {
      // Erneuter Start derselben Einheit: nur der Pausenzustand kann sich ändern.
      if paused {
        recording?.pause()
      } else {
        recording?.resume(nowMs: GpsTrackFilter.milliseconds(Date()))
      }
      persist()
      startUpdates()
      return
    }
    if recording != nil { finishRecording() }
    let existing = storedBuffer(sessionId: sessionId)
    recording = GpsTrackRecording(
      sessionId: sessionId,
      activityType: activityType,
      startedAtMs: startedAtMs,
      paused: paused,
      existing: existing
    )
    cachedBuffer = nil
    persist()
    startUpdates()
  }

  func pause(sessionId: String) {
    guard isRecording(sessionId) else { return }
    recording?.pause()
    persist()
  }

  func resume(sessionId: String) {
    guard isRecording(sessionId) else { return }
    recording?.resume(nowMs: GpsTrackFilter.milliseconds(Date()))
    persist()
  }

  /// Standort aus, Puffer bleibt.
  func stop(sessionId: String) {
    guard isRecording(sessionId) else { return }
    finishRecording()
  }

  func discard(sessionId: String) {
    if isRecording(sessionId) {
      stopUpdates()
      recording = nil
    }
    if let cachedBuffer, GpsTrackStore.isSameSession(cachedBuffer.sessionId, sessionId) {
      self.cachedBuffer = nil
    }
    store?.delete(sessionId: sessionId)
  }

  func read(sessionId: String, fromIndex: Int64) -> PlatformGpsTrackStatus {
    let active = isRecording(sessionId) ? recording : nil
    let buffer = active?.buffer ?? storedBuffer(sessionId: sessionId)
    let manager = locationManager()
    return Self.status(
      buffer: buffer,
      fromIndex: fromIndex,
      active: active,
      recordingSessionId: recording?.buffer.sessionId,
      authorization: Self.baseAuthorizationName(manager.authorizationStatus),
      preciseLocation: manager.accuracyAuthorization == .fullAccuracy
    )
  }

  /// Status mit den Punkten ab `fromIndex`; Genauigkeit, Geschwindigkeit und Zeit des letzten
  /// Orts nur für die Einheit, die gerade aufzeichnet.
  nonisolated static func status(
    buffer: GpsTrackBuffer?,
    fromIndex: Int64,
    active: GpsTrackRecording?,
    recordingSessionId: String?,
    authorization: String,
    preciseLocation: Bool
  ) -> PlatformGpsTrackStatus {
    let count = buffer?.count ?? 0
    let start = min(max(Int(clamping: fromIndex), 0), count)
    return PlatformGpsTrackStatus(
      sessionId: recordingSessionId,
      authorization: authorization,
      preciseLocation: preciseLocation,
      paused: buffer?.paused ?? false,
      horizontalAccuracyMeters: active?.latestHorizontalAccuracy,
      speedMetersPerSecond: active?.latestSpeed,
      latestAtUtcEpochMilliseconds: active?.latestAtMs,
      pointCount: Int64(count),
      fromIndex: Int64(start),
      offsetsMs: Array((buffer?.offsetsMs ?? [])[start...]),
      latitudesE6: Array((buffer?.latitudesE6 ?? [])[start...]),
      longitudesE6: Array((buffer?.longitudesE6 ?? [])[start...]),
      altitudesDm: Array((buffer?.altitudesDm ?? [])[start...])
    )
  }

  fileprivate func receive(_ fixes: [GpsFix]) {
    guard recording != nil else { return }
    for fix in fixes {
      recording?.receive(fix)
    }
    if recording?.needsSave == true { persist() }
  }

  // MARK: - Intern

  private func isRecording(_ sessionId: String) -> Bool {
    guard let recording else { return false }
    return GpsTrackStore.isSameSession(recording.buffer.sessionId, sessionId)
  }

  private func storedBuffer(sessionId: String) -> GpsTrackBuffer? {
    if let cachedBuffer, GpsTrackStore.isSameSession(cachedBuffer.sessionId, sessionId) {
      return cachedBuffer
    }
    guard let loaded = store?.load(sessionId: sessionId) else { return nil }
    cachedBuffer = loaded
    return loaded
  }

  private func finishRecording() {
    stopUpdates()
    persist()
    cachedBuffer = recording?.buffer
    recording = nil
  }

  private func persist() {
    guard let buffer = recording?.buffer else { return }
    try? store?.save(buffer)
    recording?.markSaved()
  }

  private func locationManager() -> CLLocationManager {
    if let manager { return manager }
    let created = CLLocationManager()
    created.delegate = bridge
    manager = created
    return created
  }

  /// Einstellungen nur zwischen Start und Stopp. Der Mindestabstand liegt im Filter statt in
  /// `distanceFilter`, damit Auto-Pause und Tempo auch im Stand sekündlich Orte sehen.
  private func startUpdates() {
    let manager = locationManager()
    manager.activityType = .fitness
    manager.desiredAccuracy = kCLLocationAccuracyBest
    manager.distanceFilter = kCLDistanceFilterNone
    manager.pausesLocationUpdatesAutomatically = false
    manager.allowsBackgroundLocationUpdates = true
    manager.showsBackgroundLocationIndicator = true
    manager.startUpdatingLocation()
  }

  private func stopUpdates() {
    guard let manager else { return }
    manager.stopUpdatingLocation()
    manager.allowsBackgroundLocationUpdates = false
    manager.showsBackgroundLocationIndicator = false
  }
}
