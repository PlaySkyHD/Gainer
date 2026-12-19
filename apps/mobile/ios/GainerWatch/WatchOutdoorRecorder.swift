import Accessibility
import CoreLocation
import Foundation
import HealthKit
import WatchKit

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

/// Outdoor-Einheit, die die Uhr selbst aufzeichnet (#845): eigene Workout-Sitzung draußen,
/// Standort nur zwischen Start und Ende, Puls und Energie aus dem Builder. Das Workout wird am
/// Ende verworfen; Apple Health erhält die Einheit vom iPhone. Die Aufzeichnung liegt als Datei
/// vor, bis das iPhone sie bestätigt. `WatchWorkoutManager` startet nicht, solange sie läuft.
@MainActor
final class WatchOutdoorRecorder: NSObject, ObservableObject {
  static let shared = WatchOutdoorRecorder()

  enum Phase: Equatable {
    case idle
    /// Standort abgelehnt, eingeschränkt oder ungenau: Start ohne Strecke anbieten.
    case locationOff(activityType: String)
    case recording
    /// Unter einer Minute beendet: speichern oder verwerfen.
    case shortQuestion
    case ended(id: String)
  }

  @Published private(set) var phase = Phase.idle
  @Published private(set) var recording: GainerWatchRecording?
  @Published private(set) var heartRate: Int?
  /// Beendete Aufzeichnungen, die das iPhone noch nicht bestätigt hat.
  @Published private(set) var pendingIds: Set<String> = []

  private let healthStore = HKHealthStore()
  private let store = WatchRecordingStore.applicationSupport()
  private var session: HKWorkoutSession?
  private var builder: HKLiveWorkoutBuilder?
  private var locationManager: CLLocationManager?
  /// Sportart, die auf die Antwort zur Standortfreigabe wartet.
  private var pendingStart: String?
  private var checkpointTask: Task<Void, Never>?

  nonisolated private static let bpmUnit = HKUnit.count().unitDivided(by: .minute())

  /// Eine eigene Workout-Sitzung läuft oder wartet auf „Speichern“/„Verwerfen“.
  var isRecording: Bool { session != nil || phase == .recording || phase == .shortQuestion }

  // MARK: - Start der App

  /// Lädt gespeicherte Aufzeichnungen. Eine offene ohne laufende Sitzung (Akku, Absturz) endet
  /// mit der letzten Sicherung; läuft ihre Sitzung noch, zeichnet die Uhr weiter.
  func restore() {
    guard let store, session == nil, phase == .idle else { return }
    let all = store.loadAll()
    pendingIds = Set(all.filter(\.isFinished).map(\.id))
    let open = all.filter { !$0.isFinished }.sorted { $0.startedAtMs < $1.startedAtMs }
    for older in open.dropLast() { finalizeInterrupted(older) }
    guard let latest = open.last else { return }
    healthStore.recoverActiveWorkoutSession { [weak self] session, _ in
      Task { @MainActor in
        guard let self else { return }
        if let session { self.resume(latest, session: session) } else { self.finalizeInterrupted(latest) }
      }
    }
  }

  /// Hat die Uhr eine offene Aufzeichnung? Dann gehört eine wiederhergestellte Sitzung ihr.
  var hasOpenRecording: Bool {
    store?.loadAll().contains { !$0.isFinished } ?? false
  }

  private func finalizeInterrupted(_ open: GainerWatchRecording) {
    var value = open
    value.finishAfterInterruption()
    guard value.isLongEnough(at: Date()) else {
      store?.delete(value.id)
      return
    }
    store?.save(value)
    pendingIds.insert(value.id)
    WatchPhoneLink.shared.sendPendingRecordings()
  }

  private func resume(_ open: GainerWatchRecording, session: HKWorkoutSession) {
    recording = open
    attach(session)
    if open.trackRecorded { startLocation() }
    phase = .recording
    startCheckpoints()
  }

  // MARK: - Start

  /// Startet sofort mit Strecke; ohne volle Standortfreigabe fragt sie bzw. bietet „Ohne Strecke
  /// starten“ an.
  func requestStart(_ activityType: String) {
    guard phase == .idle, session == nil, !WatchWorkoutManager.shared.isRunning,
      GpsTrackFilter.gpsActivityTypes.contains(activityType)
    else { return }
    let manager = locationManager ?? makeLocationManager()
    switch manager.authorizationStatus {
    case .notDetermined:
      pendingStart = activityType
      manager.requestWhenInUseAuthorization()
    default:
      decideStart(activityType, manager: manager)
    }
  }

  func startWithoutTrack() {
    guard case .locationOff(let activityType) = phase else { return }
    phase = .idle
    start(activityType, trackRecorded: false)
  }

  func cancelLocationOff() {
    if case .locationOff = phase { phase = .idle }
  }

  private func decideStart(_ activityType: String, manager: CLLocationManager) {
    let allowed: Bool
    switch manager.authorizationStatus {
    case .authorizedWhenInUse, .authorizedAlways: allowed = true
    default: allowed = false
    }
    if allowed, manager.accuracyAuthorization == .fullAccuracy {
      start(activityType, trackRecorded: true)
    } else {
      phase = .locationOff(activityType: activityType)
    }
  }

  fileprivate func authorizationChanged() {
    guard let activityType = pendingStart, let manager = locationManager,
      manager.authorizationStatus != .notDetermined
    else { return }
    pendingStart = nil
    decideStart(activityType, manager: manager)
  }

  private func start(_ activityType: String, trackRecorded: Bool) {
    guard session == nil, HKHealthStore.isHealthDataAvailable() else { return }
    Task {
      // Dieselbe Anfrage wie für iPhone-Einheiten; watchOS fragt nur nach Unentschiedenem.
      try? await healthStore.requestAuthorization(
        toShare: GainerHealthTypes.watchShare, read: GainerHealthTypes.watchRead)
      begin(activityType, trackRecorded: trackRecorded)
    }
  }

  private func begin(_ activityType: String, trackRecorded: Bool) {
    guard session == nil, phase == .idle else { return }
    let configuration = HKWorkoutConfiguration()
    configuration.activityType = Self.workoutActivityType(activityType)
    configuration.locationType = .outdoor
    let now = Date()
    do {
      let session = try HKWorkoutSession(healthStore: healthStore, configuration: configuration)
      var value = GainerWatchRecording(
        id: UUID().uuidString, activityType: activityType, startedAt: now,
        trackRecorded: trackRecorded)
      value.markCheckpoint(at: now)
      recording = value
      attach(session)
      let start = Date(timeIntervalSince1970: TimeInterval(value.startedAtMs) / 1000)
      session.startActivity(with: start)
      let builder = self.builder
      Task { try? await builder?.beginCollection(at: start) }
      if trackRecorded { startLocation() }
      phase = .recording
      save()
      startCheckpoints()
      WKInterfaceDevice.current().play(.start)
    } catch {
      recording = nil
      WKInterfaceDevice.current().play(.failure)
    }
  }

  private func attach(_ session: HKWorkoutSession) {
    let builder = session.associatedWorkoutBuilder()
    builder.dataSource = HKLiveWorkoutDataSource(
      healthStore: healthStore, workoutConfiguration: session.workoutConfiguration)
    session.delegate = self
    builder.delegate = self
    self.session = session
    self.builder = builder
  }

  nonisolated static func workoutActivityType(_ activityType: String) -> HKWorkoutActivityType {
    switch activityType {
    case "Walking": return .walking
    case "Hiking": return .hiking
    case "OutdoorCycling": return .cycling
    default: return .running
    }
  }

  // MARK: - Standort

  private func makeLocationManager() -> CLLocationManager {
    let manager = CLLocationManager()
    manager.delegate = self
    manager.activityType = .fitness
    manager.desiredAccuracy = kCLLocationAccuracyBest
    manager.distanceFilter = kCLDistanceFilterNone
    locationManager = manager
    return manager
  }

  private func startLocation() {
    let manager = locationManager ?? makeLocationManager()
    manager.allowsBackgroundLocationUpdates = true
    manager.startUpdatingLocation()
  }

  private func stopLocation() {
    guard let manager = locationManager else { return }
    manager.stopUpdatingLocation()
    manager.allowsBackgroundLocationUpdates = false
  }

  fileprivate func receive(_ fixes: [GpsFix]) {
    guard phase == .recording, var value = recording else { return }
    for fix in fixes { value.receive(fix) }
    recording = value
  }

  // MARK: - Pause und Ende

  func pause() {
    guard phase == .recording, var value = recording, value.canPause else { return }
    value.pause(at: Date())
    // Nur eine angenommene Pause hält die Sitzung an, sonst fehlten Puls und Energie.
    guard value.isPaused else { return }
    recording = value
    session?.pause()
    save()
  }

  func resume() {
    guard phase == .recording, var value = recording, value.isPaused else { return }
    value.resume(at: Date())
    recording = value
    session?.resume()
    save()
  }

  /// „Beenden“: ab einer Minute speichern, darunter fragen.
  func end() {
    guard phase == .recording, var value = recording else { return }
    let now = Date()
    value.finish(at: now)
    recording = value
    stopSensors()
    if value.isLongEnough(at: now) {
      keep()
    } else {
      // Bis zur Antwort bleibt die Datei offen: Endet die App vorher, verwirft `restore` die
      // kurze Einheit, statt sie ohne Entscheidung zu übergeben.
      phase = .shortQuestion
    }
  }

  /// Speichert die beendete Aufzeichnung und gibt sie ans iPhone.
  func keep() {
    guard let value = recording, value.isFinished else { return }
    // Ohne aktive Zeit legt das iPhone keine Einheit an; sie bliebe sonst ewig wartend.
    guard value.activeSeconds(at: Date()) > 0 else {
      phase = .shortQuestion
      discard()
      return
    }
    save()
    pendingIds.insert(value.id)
    phase = .ended(id: value.id)
    WKInterfaceDevice.current().play(.success)
    AccessibilityNotification.Announcement(GainerWatchRecordingText.savedOnWatch).post()
    WatchPhoneLink.shared.sendPendingRecordings()
  }

  func discard() {
    guard phase == .shortQuestion, let value = recording else { return }
    store?.delete(value.id)
    recording = nil
    phase = .idle
    WKInterfaceDevice.current().play(.stop)
  }

  /// „Fertig“ nach dem Ende.
  func close() {
    guard case .ended = phase else { return }
    recording = nil
    heartRate = nil
    phase = .idle
  }

  private func stopSensors() {
    checkpointTask?.cancel()
    checkpointTask = nil
    stopLocation()
    session?.end()
    builder?.discardWorkout()
    session = nil
    builder = nil
  }

  fileprivate func sessionFailed(_ failed: HKWorkoutSession) {
    guard failed === session else { return }
    end()
  }

  // MARK: - Sicherung und Übergabe

  /// Schreibt den Stand; eine laufende Aufzeichnung gilt damit bis jetzt als gesichert, damit
  /// ein Abbruch nie vor einer schon gespeicherten Pause endet.
  private func save() {
    guard var value = recording else { return }
    if !value.isFinished {
      value.markCheckpoint(at: Date())
      recording = value
    }
    store?.save(value)
  }

  private func startCheckpoints() {
    checkpointTask?.cancel()
    checkpointTask = Task { [weak self] in
      let interval = UInt64(GainerWatchRecording.checkpointIntervalMs) * 1_000_000
      while !Task.isCancelled {
        try? await Task.sleep(nanoseconds: interval)
        guard let self, !Task.isCancelled else { return }
        self.checkpoint()
      }
    }
  }

  private func checkpoint() {
    guard phase == .recording, var value = recording else { return }
    value.markCheckpoint(at: Date())
    recording = value
    save()
  }

  /// Dateien beendeter, unbestätigter Aufzeichnungen für `transferFile`.
  func pendingFiles() -> [(id: String, url: URL)] {
    guard let store else { return [] }
    return pendingIds.sorted().compactMap { id in store.fileURL(for: id).map { (id: id, url: $0) } }
  }

  /// Das iPhone hat die Einheit angelegt: Datei löschen.
  func acknowledge(_ id: String) {
    guard GainerWatchRecording.isValidId(id) else { return }
    let known = pendingIds.first { $0.lowercased() == id.lowercased() } ?? id
    store?.delete(known)
    pendingIds.remove(known)
  }

  // MARK: - Messwerte

  fileprivate func receive(bpm: Int, at date: Date) {
    guard phase == .recording, var value = recording else { return }
    heartRate = bpm
    value.receive(bpm: bpm, at: date)
    recording = value
  }

  fileprivate func receive(energyKcal: Double?, distanceMeters: Double?) {
    guard phase == .recording, var value = recording else { return }
    value.receive(energyKcal: energyKcal, distanceMeters: distanceMeters)
    recording = value
  }
}

extension WatchOutdoorRecorder: CLLocationManagerDelegate {
  nonisolated func locationManager(_: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    let fixes = locations.map { GpsFix(location: $0) }
    Task { @MainActor in self.receive(fixes) }
  }

  nonisolated func locationManagerDidChangeAuthorization(_: CLLocationManager) {
    Task { @MainActor in self.authorizationChanged() }
  }

  nonisolated func locationManager(_: CLLocationManager, didFailWithError _: Error) {
    // Ohne Ort zeigt die Uhr „GPS sucht …“; die Aufzeichnung läuft weiter.
  }
}

extension WatchOutdoorRecorder: HKWorkoutSessionDelegate {
  nonisolated func workoutSession(
    _: HKWorkoutSession, didChangeTo _: HKWorkoutSessionState, from _: HKWorkoutSessionState,
    date _: Date
  ) {
    // Pause, Fortsetzen und Ende steuert der Recorder selbst.
  }

  nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError _: Error) {
    Task { @MainActor in self.sessionFailed(workoutSession) }
  }
}

extension WatchOutdoorRecorder: HKLiveWorkoutBuilderDelegate {
  nonisolated func workoutBuilder(
    _ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>
  ) {
    let latest: (bpm: Int, at: Date)? = {
      guard collectedTypes.contains(HKQuantityType(.heartRate)),
        let statistics = workoutBuilder.statistics(for: HKQuantityType(.heartRate)),
        let quantity = statistics.mostRecentQuantity()
      else { return nil }
      let bpm = Int(quantity.doubleValue(for: Self.bpmUnit).rounded())
      return (bpm, statistics.mostRecentQuantityDateInterval()?.end ?? Date())
    }()
    let energy = workoutBuilder.statistics(for: HKQuantityType(.activeEnergyBurned))?
      .sumQuantity()?.doubleValue(for: .kilocalorie())
    let distances = [HKQuantityType(.distanceWalkingRunning), HKQuantityType(.distanceCycling)]
      .compactMap { workoutBuilder.statistics(for: $0)?.sumQuantity()?.doubleValue(for: .meter()) }
    let distance: Double? = distances.isEmpty ? nil : distances.reduce(0, +)
    Task { @MainActor in
      if let latest { self.receive(bpm: latest.bpm, at: latest.at) }
      self.receive(energyKcal: energy, distanceMeters: distance)
    }
  }

  nonisolated func workoutBuilderDidCollectEvent(_: HKLiveWorkoutBuilder) {
    // Pausen führt die Aufzeichnung selbst.
  }
}
