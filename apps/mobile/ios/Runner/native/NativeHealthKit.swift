import CoreLocation
import CryptoKit
import Foundation
import HealthKit

struct NativeBodyMassSample {
  let uuid: String
  let measuredAtUtcEpochMilliseconds: Int64
  let weightKilograms: Double
  let sourceName: String
  let syncIdentifier: String?
}

/// Körperfett (Prozent, 0–100) oder fettfreie Masse (kg) aus Apple Health.
struct NativeBodyCompositionSample {
  let measuredAtUtcEpochMilliseconds: Int64
  let value: Double
  let sourceName: String
  let syncIdentifier: String?
}

/// Taillenumfang in cm aus Apple Health.
struct NativeWaistSample {
  let uuid: String
  let measuredAtUtcEpochMilliseconds: Int64
  let centimeters: Double
  let sourceName: String
  let syncIdentifier: String?
}

/// Ein Schlaf-Abschnitt aus der Health-Schlafanalyse (`rawValue` = `HKCategoryValueSleepAnalysis`).
struct NativeSleepSegment {
  let start: Date
  let end: Date
  let rawValue: Int
  let sourceName: String
  let fromGainer: Bool
}

struct NativeSleepWindow: Equatable {
  let bedtimeUtcEpochMilliseconds: Int64
  let wakeUtcEpochMilliseconds: Int64
  let asleepMinutes: Int64
  let sourceName: String
  let fromGainer: Bool
}

/// Reine Auswertung der Schlafanalyse, ohne HealthKit-Zugriff.
enum NativeSleepAnalysis {
  /// Nur echte Schlafphasen zählen; „Im Bett“ und „Wach“ nicht.
  static func isAsleep(rawValue: Int) -> Bool {
    guard let value = HKCategoryValueSleepAnalysis(rawValue: rawValue) else { return false }
    switch value {
    case .asleepUnspecified, .asleepCore, .asleepDeep, .asleepREM:
      return true
    default:
      return false
    }
  }

  /// Zu Bett = frühester Beginn, Aufgestanden = spätestes Ende. Fremde Quellen
  /// haben Vorrang; erst ohne sie zählen Gainer-eigene Proben. Überlappende
  /// Abschnitte (z. B. Uhr und iPhone) werden nur einmal gezählt.
  static func summarize(_ segments: [NativeSleepSegment]) -> NativeSleepWindow? {
    let asleep = segments.filter { isAsleep(rawValue: $0.rawValue) && $0.end > $0.start }
    let foreign = asleep.filter { !$0.fromGainer }
    let chosen = (foreign.isEmpty ? asleep : foreign).sorted { $0.start < $1.start }
    guard let first = chosen.first else { return nil }

    var bedtime = first.start
    var wake = first.end
    var coveredSeconds: TimeInterval = 0
    var runStart = first.start
    var runEnd = first.end
    for segment in chosen.dropFirst() {
      if segment.start <= runEnd {
        runEnd = max(runEnd, segment.end)
      } else {
        coveredSeconds += runEnd.timeIntervalSince(runStart)
        runStart = segment.start
        runEnd = segment.end
      }
      bedtime = min(bedtime, segment.start)
      wake = max(wake, segment.end)
    }
    coveredSeconds += runEnd.timeIntervalSince(runStart)

    return NativeSleepWindow(
      bedtimeUtcEpochMilliseconds: Int64(bedtime.timeIntervalSince1970 * 1000),
      wakeUtcEpochMilliseconds: Int64(wake.timeIntervalSince1970 * 1000),
      asleepMinutes: Int64((coveredSeconds / 60).rounded()),
      sourceName: first.sourceName,
      fromGainer: foreign.isEmpty
    )
  }
}

struct NativeWorkoutExportResult {
  let status: String
  let syncIdentifier: String
  let syncVersion: Int64
  /// Nur mit Strecke (#823): ob Apple Health die Route hat; nil ohne Strecke.
  var routeSaved: Bool? = nil
}

/// Beendetes Krafttraining, wie es nach Apple Health geschrieben wird (#804). Ohne Pulsreihe ist
/// `heartRateBpm` leer.
struct NativeCompletedWorkoutExport: Equatable {
  let accountId: String
  let workoutId: String
  let syncVersion: Int64
  let startedAt: Date
  let completedAt: Date
  let sampleIntervalSeconds: Int
  let heartRateBpm: [Int]
  /// Aktive Energie (#820); nil ohne Energie.
  var energyKcal: Double? = nil
  /// Herkunft der Energie, z. B. `met` oder `watch`; nil ohne Energie.
  var energyMethod: String? = nil
}

/// Welche Uhrproben `watchSamplesExist` zählt: nur die der Gainer-Watch-App (deren laufende
/// Sitzung schreibt Puls schon selbst) oder jede Probe einer Apple Watch.
enum NativeWatchSampleScope: Equatable {
  case gainerWatchApp
  case anyAppleWatch
}

/// Beendete Cardio-Einheit, wie sie nach Apple Health geschrieben wird.
struct NativeCardioExport: Equatable {
  let accountId: String
  let sessionId: String
  let syncVersion: Int64
  let activityType: String
  let startedAt: Date
  let completedAt: Date
  let sampleIntervalSeconds: Int
  let heartRateBpm: [Int]
  let distanceKm: Double?
  let energyKcal: Double?
  /// Abgeschlossene Pausen in Sekunden ab Start; leer ohne Pause.
  var pauses: [NativeCardioPause] = []
  /// Herkunft der Energie (#820), z. B. `heartRate` oder `watch`; nil ohne Energie.
  var energyMethod: String? = nil
  /// Strecke der Einheit (#823); nil ohne Strecke.
  var track: NativeCardioTrack? = nil
}

/// Strecke einer Cardio-Einheit (#823) wie in `PlatformCardioExport`: gleich lange Listen,
/// Millisekunden ab Start, Grad · 10⁶ und Höhe in Dezimetern.
struct NativeCardioTrack: Equatable {
  let offsetsMs: [Int64]
  let latitudesE6: [Int64]
  let longitudesE6: [Int64]
  /// nil ohne jede Höhe, einzelne fehlende Höhen als nil.
  let altitudesDm: [Int64?]?
}

/// Fragt, ob im Zeitraum Proben einer Uhr liegen (#820). `NativeHealthKit` liest dafür HealthKit;
/// Tests setzen einen Ersatz ein.
protocol NativeWatchSampleChecking {
  func watchSamplesExist(
    type: HKQuantityType, start: Date, end: Date, scope: NativeWatchSampleScope
  ) async throws -> Bool
}

/// Pause einer Cardio-Einheit in Sekunden ab Start, halboffen `[start, end)`.
struct NativeCardioPause: Equatable {
  let startOffsetSeconds: Int
  let endOffsetSeconds: Int
}

/// Pause- bzw. Fortsetzen-Zeitpunkt für ein `HKWorkoutEvent`.
struct NativeCardioPauseEvent: Equatable {
  let isPause: Bool
  let at: Date
}

/// Ein Pulswert mit Zeitfenster für Apple Health.
struct NativeHeartRateWindow: Equatable {
  let start: Date
  let end: Date
  let bpm: Int
}

enum NativeHealthKitError: Error, Equatable {
  case unavailable
  case invalidDateRange
  case invalidWorkout
  case writePermissionNotGranted
  case queryFailed
  case saveFailed
  case deleteFailed
  case invalidSample

  var flutterCode: String {
    switch self {
    case .unavailable: "health_unavailable"
    case .invalidDateRange: "health_invalid_range"
    case .invalidWorkout: "health_invalid_workout"
    case .writePermissionNotGranted: "health_write_permission_not_granted"
    case .queryFailed: "health_query_failed"
    case .saveFailed: "health_save_failed"
    case .deleteFailed: "health_delete_failed"
    case .invalidSample: "health_invalid_sample"
    }
  }

  var safeMessage: String {
    switch self {
    case .unavailable: "Apple Health data is unavailable on this device."
    case .invalidDateRange: "The requested HealthKit date range is invalid or too large."
    case .invalidWorkout: "The completed workout is invalid or outside the supported export range."
    case .writePermissionNotGranted: "Apple Health workout write access is not enabled."
    case .queryFailed: "Apple Health could not complete the requested query."
    case .saveFailed: "Apple Health could not save the requested data."
    case .deleteFailed: "Apple Health could not delete the requested workout."
    case .invalidSample: "The Apple Health sample is invalid."
    }
  }
}

final class NativeHealthKit {
  private let store: HKHealthStore
  private let now: () -> Date

  init(store: HKHealthStore = HKHealthStore(), now: @escaping () -> Date = Date.init) {
    self.store = store
    self.now = now
  }

  static func stableWorkoutSyncIdentifier(accountId: String, workoutId: String) -> String? {
    guard let account = UUID(uuidString: accountId), let workout = UUID(uuidString: workoutId) else {
      return nil
    }
    let input = Data("gainer.health.workout.v1|\(account.uuidString.lowercased())|\(workout.uuidString.lowercased())".utf8)
    let digest = SHA256.hash(data: input).map { String(format: "%02x", $0) }.joined()
    return "gainer.health.workout.v1.\(digest)"
  }

  /// Stabile Kennung einer Cardio-Einheit in Apple Health. Wie beim Workout geht keine
  /// Konto-ID im Klartext in fremde Apps; Konto und Einheit müssen UUIDs sein.
  static func stableCardioSyncIdentifier(accountId: String, sessionId: String) -> String? {
    guard let account = UUID(uuidString: accountId), let session = UUID(uuidString: sessionId) else {
      return nil
    }
    let input = Data("gainer.cardio.v1|\(account.uuidString.lowercased())|\(session.uuidString.lowercased())".utf8)
    let digest = SHA256.hash(data: input).map { String(format: "%02x", $0) }.joined()
    return "gainer.cardio.v1.\(digest)"
  }

  /// Ein Zeitfenster je Pulswert größer 0: Beginn Start + Index × Intervall, Ende Beginn +
  /// Intervall, höchstens das Ende der Einheit. Fenster ohne Länge entfallen.
  static func heartRateWindows(
    startedAt: Date,
    completedAt: Date,
    intervalSeconds: Int,
    heartRateBpm: [Int]
  ) -> [NativeHeartRateWindow] {
    guard intervalSeconds > 0 else { return [] }
    var windows: [NativeHeartRateWindow] = []
    for (index, bpm) in heartRateBpm.enumerated() where bpm > 0 && bpm <= 300 {
      let start = startedAt.addingTimeInterval(TimeInterval(index * intervalSeconds))
      guard start < completedAt else { break }
      let end = min(start.addingTimeInterval(TimeInterval(intervalSeconds)), completedAt)
      windows.append(NativeHeartRateWindow(start: start, end: end, bpm: bpm))
    }
    return windows
  }

  /// Je Pause ein Pause- und ein Fortsetzen-Zeitpunkt; nil bei ungültigen Pausen (unsortiert,
  /// überlappend, außerhalb von `0 < Beginn < Ende <= Dauer`, mehr als 200 oder ohne aktive
  /// Zeit), wie der Server sie ablehnt.
  static func cardioPauseEvents(
    startedAt: Date, completedAt: Date, pauses: [NativeCardioPause]
  ) -> [NativeCardioPauseEvent]? {
    let wallSeconds = Int(completedAt.timeIntervalSince(startedAt).rounded(.down))
    guard pauses.count <= 200 else { return nil }
    var cursor = 0
    var paused = 0
    var events: [NativeCardioPauseEvent] = []
    for pause in pauses {
      guard pause.startOffsetSeconds > 0, pause.startOffsetSeconds >= cursor,
        pause.endOffsetSeconds > pause.startOffsetSeconds, pause.endOffsetSeconds <= wallSeconds
      else { return nil }
      cursor = pause.endOffsetSeconds
      paused += pause.endOffsetSeconds - pause.startOffsetSeconds
      events.append(
        NativeCardioPauseEvent(
          isPause: true, at: startedAt.addingTimeInterval(TimeInterval(pause.startOffsetSeconds))))
      events.append(
        NativeCardioPauseEvent(
          isPause: false, at: startedAt.addingTimeInterval(TimeInterval(pause.endOffsetSeconds))))
    }
    guard wallSeconds - paused > 0 else { return nil }
    return events
  }

  static func validWorkoutInterval(startedAt: Date, completedAt: Date, now: Date) -> Bool {
    startedAt.timeIntervalSince1970 > 0
      && completedAt > startedAt
      && completedAt <= now.addingTimeInterval(300)
      && completedAt.timeIntervalSince(startedAt) <= 24 * 60 * 60
  }

  static func validCheckInSyncIdentifier(_ identifier: String) -> Bool {
    identifier.hasPrefix("gainer-checkin-") && identifier.count <= 200
  }

  /// Kennung eines von Gainer exportierten Workouts: Präfix für Krafttraining oder Cardio und
  /// ein SHA-256 in Kleinbuchstaben-Hex, wie `stableWorkoutSyncIdentifier` und
  /// `stableCardioSyncIdentifier` ihn bilden.
  static func validExportSyncIdentifier(_ identifier: String) -> Bool {
    for prefix in ["gainer.health.workout.v1.", "gainer.cardio.v1."] where identifier.hasPrefix(prefix) {
      let digest = identifier.dropFirst(prefix.count)
      return digest.count == 64 && digest.allSatisfy { $0.isHexDigit && !$0.isUppercase }
    }
    return false
  }

  /// Probentypen, die Gainer einem exportierten Cardio-Workout zuordnet, samt Route (#823).
  static func associatedSampleTypes() -> [HKSampleType] {
    let identifiers: [HKQuantityTypeIdentifier] = [
      .heartRate, .distanceCycling, .distanceWalkingRunning, .activeEnergyBurned,
    ]
    var types: [HKSampleType] = []
    for identifier in identifiers {
      if let type = HKObjectType.quantityType(forIdentifier: identifier) {
        types.append(type)
      }
    }
    types.append(HKSeriesType.workoutRoute())
    return types
  }

  /// Gainers eigener Schlüssel auf Cardio- und (seit #804) Krafttraining-Proben: Kennung der
  /// Einheit bzw. des Trainings und Exportversion. Der Name bleibt für vorhandene Proben. Bewusst
  /// nicht `HKMetadataKeySyncIdentifier`, sonst ersetzte HealthKit Proben gegenseitig. Damit lassen
  /// sich ersetzte Proben auch nach dem Speichern des neuen Workouts noch finden und löschen.
  static let cardioSampleIdentifierKey = "GainerCardioSyncIdentifier"
  static let cardioSampleVersionKey = "GainerCardioSyncVersion"

  static func cardioSampleMetadata(identifier: String, version: Int64) -> [String: Any] {
    [cardioSampleIdentifierKey: identifier, cardioSampleVersionKey: NSNumber(value: version)]
  }

  /// Metadaten der Route (#823): dieselben Gainer-Schlüssel wie die Proben, damit das Ersetzen
  /// einer Version die Route der alten Version mit löscht.
  static func routeMetadata(identifier: String, version: Int64) -> [String: Any] {
    cardioSampleMetadata(identifier: identifier, version: version)
  }

  /// Höchstens so viele Punkte; die App dünnt beim Speichern auf diese Zahl aus.
  static let maxRoutePoints = 15_000
  /// Gespeicherte Punkte haben die Filtergrenzen 25 m bzw. 15 m (Höhe) eingehalten; die genaue
  /// Genauigkeit speichert Gainer nicht.
  static let routeHorizontalAccuracyMeters: CLLocationAccuracy = 25
  static let routeVerticalAccuracyMeters: CLLocationAccuracy = 15
  private static let routeBatchSize = 500

  /// Orte der Route: Zeit = Start + Versatz, Höhe falls vorhanden. Nil bei ungültiger Strecke
  /// (Längen, Versätze nicht streng steigend oder negativ, Koordinaten oder Höhe außerhalb, mehr
  /// als 15.000 Punkte). Punkte nach dem Ende der Einheit entfallen.
  static func routeLocations(track: NativeCardioTrack, startedAt: Date, completedAt: Date) -> [CLLocation]? {
    let count = track.offsetsMs.count
    guard count >= 1, count <= maxRoutePoints,
      track.latitudesE6.count == count, track.longitudesE6.count == count,
      track.altitudesDm.map({ $0.count == count }) ?? true
    else { return nil }
    var locations: [CLLocation] = []
    locations.reserveCapacity(count)
    var previousOffset: Int64 = -1
    for index in 0..<count {
      let offset = track.offsetsMs[index]
      let latitude = track.latitudesE6[index]
      let longitude = track.longitudesE6[index]
      let altitude: Int64? = track.altitudesDm.flatMap { $0[index] }
      guard offset > previousOffset,
        (-90_000_000...90_000_000).contains(latitude),
        (-180_000_000...180_000_000).contains(longitude),
        altitude.map({ (-5_000...90_000).contains($0) }) ?? true
      else { return nil }
      previousOffset = offset
      let timestamp = startedAt.addingTimeInterval(TimeInterval(offset) / 1000)
      guard timestamp <= completedAt else { continue }
      locations.append(
        CLLocation(
          coordinate: CLLocationCoordinate2D(
            latitude: Double(latitude) / 1_000_000, longitude: Double(longitude) / 1_000_000),
          altitude: altitude.map { Double($0) / 10 } ?? 0,
          horizontalAccuracy: routeHorizontalAccuracyMeters,
          verticalAccuracy: altitude == nil ? -1 : routeVerticalAccuracyMeters,
          timestamp: timestamp
        ))
    }
    return locations
  }

  /// Ob eine Gainer-Probe dieser Einheit weg muss: jede Version außer der des gültigen Workouts.
  /// Niedrigere stammen von ersetzten Workouts, höhere von abgebrochenen Versuchen; ohne gültiges
  /// Workout (`keepVersion` nil) ist jede verwaist. Fremde Kennungen bleiben unberührt.
  static func isStaleCardioSample(metadata: [String: Any]?, identifier: String, keepVersion: Int64?) -> Bool {
    guard let metadata, metadata[cardioSampleIdentifierKey] as? String == identifier else { return false }
    guard let version = (metadata[cardioSampleVersionKey] as? NSNumber)?.int64Value else { return true }
    return version != keepVersion
  }

  /// Altbestand ohne Gainer-Schlüssel, geschrieben vor dessen Einführung. Er ist nur über die
  /// Zuordnung zum alten Workout auffindbar.
  static func isUntaggedCardioSample(metadata: [String: Any]?) -> Bool {
    metadata?[cardioSampleIdentifierKey] == nil
  }

  /// Ob eine Probe von der Uhr im Sinne von `scope` stammt. `.gainerWatchApp`: Quelle ist die
  /// Gainer-Watch-App (`<App-ID>.watchkitapp`). `.anyAppleWatch`: zusätzlich jede Probe, deren
  /// Gerät eine Apple Watch ist, etwa die ganztägige Messung.
  static func isWatchSample(
    sourceBundleIdentifier: String,
    deviceModel: String?,
    appBundleIdentifier: String?,
    scope: NativeWatchSampleScope
  ) -> Bool {
    let fromWatchApp = appBundleIdentifier.map {
      !$0.isEmpty && sourceBundleIdentifier == $0 + ".watchkitapp"
    } ?? false
    switch scope {
    case .gainerWatchApp: return fromWatchApp
    case .anyAppleWatch: return fromWatchApp || deviceModel == "Watch"
    }
  }

  private static func syncMetadata(identifier: String, version: Int64) -> [String: Any] {
    [
      HKMetadataKeySyncIdentifier: identifier,
      HKMetadataKeySyncVersion: NSNumber(value: version),
    ]
  }

  func isAvailable() -> Bool {
    HKHealthStore.isHealthDataAvailable()
  }

  /// Die einzige Anfrage der iPhone-App: ein Systemdialog für alle Typen aus
  /// `GainerHealthTypes`. HealthKit zeigt ihn nur, solange ein Typ noch nicht entschieden ist,
  /// und meldet nur das Ende des Dialogs, nicht, ob Lesen erlaubt wurde.
  func requestHealthAuthorization() async throws -> PlatformAuthorizationRequestResult {
    guard isAvailable() else { throw NativeHealthKitError.unavailable }
    try await store.requestAuthorization(
      toShare: GainerHealthTypes.phoneShare, read: GainerHealthTypes.phoneRead)
    return .requestCompleted
  }

  /// Ob `requestHealthAuthorization` noch etwas fragen würde; zeigt nie einen Dialog. Ohne
  /// Apple Health `false`, damit niemand nachfragt.
  func healthAuthorizationPending() async throws -> Bool {
    guard isAvailable() else { return false }
    return try await store.statusForAuthorizationRequest(
      toShare: GainerHealthTypes.phoneShare, read: GainerHealthTypes.phoneRead) == .shouldRequest
  }

  func readBodyMassSamples(from start: Date, to end: Date) async throws -> [NativeBodyMassSample] {
    guard isAvailable(), let bodyMass = HKObjectType.quantityType(forIdentifier: .bodyMass) else {
      throw NativeHealthKitError.unavailable
    }
    try validateRange(from: start, to: end)

    let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
    let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)
    let samples = try await queryBodyMass(type: bodyMass, predicate: predicate, sort: sort)
    return samples.compactMap { sample in
      let kilograms = sample.quantity.doubleValue(for: .gramUnit(with: .kilo))
      guard kilograms.isFinite, kilograms > 0 else { return nil }
      return NativeBodyMassSample(
        uuid: sample.uuid.uuidString.lowercased(),
        measuredAtUtcEpochMilliseconds: Int64(sample.startDate.timeIntervalSince1970 * 1000),
        weightKilograms: kilograms,
        sourceName: sample.sourceRevision.source.name,
        syncIdentifier: sample.metadata?[HKMetadataKeySyncIdentifier] as? String
      )
    }
  }

  /// Körperfett in Prozent; HealthKit liefert einen Anteil von 0 bis 1.
  func readBodyFatPercentSamples(from start: Date, to end: Date) async throws -> [NativeBodyCompositionSample] {
    try await readBodyComposition(identifier: .bodyFatPercentage, from: start, to: end) {
      $0.doubleValue(for: HKUnit.percent()) * 100
    }
  }

  /// Fettfreie Masse in kg (`leanBodyMass`), nicht Muskelmasse.
  func readLeanBodyMassSamples(from start: Date, to end: Date) async throws -> [NativeBodyCompositionSample] {
    try await readBodyComposition(identifier: .leanBodyMass, from: start, to: end) {
      $0.doubleValue(for: .gramUnit(with: .kilo))
    }
  }

  private func readBodyComposition(
    identifier: HKQuantityTypeIdentifier,
    from start: Date,
    to end: Date,
    convert: (HKQuantity) -> Double
  ) async throws -> [NativeBodyCompositionSample] {
    guard isAvailable(), let type = HKObjectType.quantityType(forIdentifier: identifier) else {
      throw NativeHealthKitError.unavailable
    }
    try validateRange(from: start, to: end)
    let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
    let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)
    let samples = try await queryBodyMass(type: type, predicate: predicate, sort: sort)
    return samples.compactMap { sample in
      let value = convert(sample.quantity)
      guard value.isFinite, value > 0 else { return nil }
      return NativeBodyCompositionSample(
        measuredAtUtcEpochMilliseconds: Int64(sample.startDate.timeIntervalSince1970 * 1000),
        value: value,
        sourceName: sample.sourceRevision.source.name,
        syncIdentifier: sample.metadata?[HKMetadataKeySyncIdentifier] as? String
      )
    }
  }

  /// Taillenmessungen in cm, auch Gainers eigene; die findet HealthKit auch ohne Leserecht.
  func readWaistSamples(from start: Date, to end: Date) async throws -> [NativeWaistSample] {
    guard isAvailable() else { throw NativeHealthKitError.unavailable }
    try validateRange(from: start, to: end)
    let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
    let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)
    let samples = try await queryBodyMass(
      type: HKQuantityType(.waistCircumference), predicate: predicate, sort: sort)
    return samples.map { sample in
      NativeWaistSample(
        uuid: sample.uuid.uuidString.lowercased(),
        measuredAtUtcEpochMilliseconds: Int64(sample.startDate.timeIntervalSince1970 * 1000),
        centimeters: sample.quantity.doubleValue(for: Self.centimeters),
        sourceName: sample.sourceRevision.source.name,
        syncIdentifier: sample.metadata?[HKMetadataKeySyncIdentifier] as? String
      )
    }
  }

  /// Tagessumme der Schritte (HealthKit dedupliziert Quellen); nil ohne Daten.
  func readStepCount(from start: Date, to end: Date) async throws -> Int64? {
    guard isAvailable(), let steps = HKObjectType.quantityType(forIdentifier: .stepCount) else {
      throw NativeHealthKitError.unavailable
    }
    try validateRange(from: start, to: end)
    let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
    return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Int64?, Error>) in
      let query = HKStatisticsQuery(
        quantityType: steps,
        quantitySamplePredicate: predicate,
        options: .cumulativeSum
      ) { _, statistics, error in
        if let error {
          if (error as? HKError)?.code == .errorNoData {
            continuation.resume(returning: nil)
          } else {
            continuation.resume(throwing: NativeHealthKitError.queryFailed)
          }
          return
        }
        guard let sum = statistics?.sumQuantity() else {
          continuation.resume(returning: nil)
          return
        }
        let count = sum.doubleValue(for: .count())
        if count.isFinite, count > 0 {
          continuation.resume(returning: Int64(count.rounded()))
        } else {
          continuation.resume(returning: nil)
        }
      }
      store.execute(query)
    }
  }

  /// Schlafanalyse der Nacht im Fenster; die Auswertung liegt in `NativeSleepAnalysis`.
  func readSleep(from start: Date, to end: Date) async throws -> NativeSleepWindow? {
    guard isAvailable(), let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else {
      throw NativeHealthKitError.unavailable
    }
    try validateRange(from: start, to: end)
    let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
    let samples = try await fetchSamples(type: sleepType, predicate: predicate)
    let ownBundle = Bundle.main.bundleIdentifier
    let segments = samples.compactMap { sample -> NativeSleepSegment? in
      guard let category = sample as? HKCategorySample else { return nil }
      let source = category.sourceRevision.source
      return NativeSleepSegment(
        start: category.startDate,
        end: category.endDate,
        rawValue: category.value,
        sourceName: source.name,
        fromGainer: source.bundleIdentifier == ownBundle
      )
    }
    return NativeSleepAnalysis.summarize(segments)
  }

  /// Schreibt das Gewicht; dieselbe `syncIdentifier` ersetzt die frühere Probe.
  func writeBodyMass(
    kilograms: Double,
    measuredAt: Date,
    syncIdentifier: String
  ) async throws -> PlatformHealthWriteStatus {
    guard isAvailable(), let bodyMass = HKObjectType.quantityType(forIdentifier: .bodyMass) else {
      throw NativeHealthKitError.unavailable
    }
    guard kilograms.isFinite, kilograms > 0, kilograms < 700,
      measuredAt <= now().addingTimeInterval(300), Self.validCheckInSyncIdentifier(syncIdentifier)
    else { throw NativeHealthKitError.invalidSample }
    guard store.authorizationStatus(for: bodyMass) == .sharingAuthorized else {
      return .notAuthorized
    }
    let version = Int64(now().timeIntervalSince1970 * 1000)
    if try await hasSample(type: bodyMass, syncIdentifier: syncIdentifier, atLeastVersion: version) {
      return .alreadyPresent
    }
    let quantity = HKQuantity(unit: .gramUnit(with: .kilo), doubleValue: kilograms)
    let sample = HKQuantitySample(
      type: bodyMass,
      quantity: quantity,
      start: measuredAt,
      end: measuredAt,
      metadata: Self.syncMetadata(identifier: syncIdentifier, version: version)
    )
    do {
      try await store.save(sample)
      return .saved
    } catch {
      throw NativeHealthKitError.saveFailed
    }
  }

  /// Körperfett in Prozent (0–100); HealthKit speichert einen Anteil von 0 bis 1.
  func writeBodyFatPercent(
    percent: Double,
    measuredAt: Date,
    syncIdentifier: String
  ) async throws -> PlatformHealthWriteStatus {
    guard percent.isFinite, percent >= 2, percent <= 70 else {
      throw NativeHealthKitError.invalidSample
    }
    return try await writeQuantity(
      identifier: .bodyFatPercentage,
      quantity: HKQuantity(unit: HKUnit.percent(), doubleValue: percent / 100),
      measuredAt: measuredAt,
      syncIdentifier: syncIdentifier
    )
  }

  /// Fettfreie Masse in kg.
  func writeLeanBodyMass(
    kilograms: Double,
    measuredAt: Date,
    syncIdentifier: String
  ) async throws -> PlatformHealthWriteStatus {
    guard kilograms.isFinite, kilograms > 0, kilograms < 700 else {
      throw NativeHealthKitError.invalidSample
    }
    return try await writeQuantity(
      identifier: .leanBodyMass,
      quantity: HKQuantity(unit: .gramUnit(with: .kilo), doubleValue: kilograms),
      measuredAt: measuredAt,
      syncIdentifier: syncIdentifier
    )
  }

  private static let centimeters = HKUnit.meterUnit(with: .centi)

  /// Taille in cm, in den Grenzen der App.
  func writeWaist(
    centimeters: Double,
    measuredAt: Date,
    syncIdentifier: String
  ) async throws -> PlatformHealthWriteStatus {
    guard centimeters.isFinite, centimeters >= 40, centimeters <= 250 else {
      throw NativeHealthKitError.invalidSample
    }
    return try await writeQuantity(
      identifier: .waistCircumference,
      quantity: Self.waistQuantity(centimeters: centimeters),
      measuredAt: measuredAt,
      syncIdentifier: syncIdentifier
    )
  }

  static func waistQuantity(centimeters: Double) -> HKQuantity {
    HKQuantity(unit: Self.centimeters, doubleValue: centimeters)
  }

  /// Löscht Gainers Taille mit genau dieser Kennung; Proben anderer Quellen bleiben. `false`, wenn
  /// es keine (mehr) gibt.
  func deleteWaist(syncIdentifier: String) async throws -> Bool {
    guard Self.validCheckInSyncIdentifier(syncIdentifier) else {
      throw NativeHealthKitError.invalidSample
    }
    guard isAvailable() else { throw NativeHealthKitError.unavailable }
    let type = HKQuantityType(.waistCircumference)
    guard store.authorizationStatus(for: type) == .sharingAuthorized else {
      throw NativeHealthKitError.writePermissionNotGranted
    }
    let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
      HKQuery.predicateForObjects(
        withMetadataKey: HKMetadataKeySyncIdentifier,
        operatorType: .equalTo,
        value: syncIdentifier
      ),
      HKQuery.predicateForObjects(from: HKSource.default()),
    ])
    let samples = try await fetchSamples(type: type, predicate: predicate)
    guard !samples.isEmpty else { return false }
    do {
      try await store.delete(samples)
      return true
    } catch {
      throw NativeHealthKitError.deleteFailed
    }
  }

  /// Schreibt eine Messprobe; dieselbe `syncIdentifier` ersetzt sie (kein Duplikat).
  private func writeQuantity(
    identifier: HKQuantityTypeIdentifier,
    quantity: HKQuantity,
    measuredAt: Date,
    syncIdentifier: String
  ) async throws -> PlatformHealthWriteStatus {
    guard isAvailable(), let type = HKObjectType.quantityType(forIdentifier: identifier) else {
      throw NativeHealthKitError.unavailable
    }
    guard measuredAt <= now().addingTimeInterval(300), Self.validCheckInSyncIdentifier(syncIdentifier)
    else { throw NativeHealthKitError.invalidSample }
    guard store.authorizationStatus(for: type) == .sharingAuthorized else {
      return .notAuthorized
    }
    let version = Int64(now().timeIntervalSince1970 * 1000)
    if try await hasSample(type: type, syncIdentifier: syncIdentifier, atLeastVersion: version) {
      return .alreadyPresent
    }
    let sample = Self.quantitySample(
      type: type,
      quantity: quantity,
      measuredAt: measuredAt,
      syncIdentifier: syncIdentifier,
      version: version
    )
    do {
      try await store.save(sample)
      return .saved
    } catch {
      throw NativeHealthKitError.saveFailed
    }
  }

  static func quantitySample(
    type: HKQuantityType,
    quantity: HKQuantity,
    measuredAt: Date,
    syncIdentifier: String,
    version: Int64
  ) -> HKQuantitySample {
    HKQuantitySample(
      type: type,
      quantity: quantity,
      start: measuredAt,
      end: measuredAt,
      metadata: syncMetadata(identifier: syncIdentifier, version: version)
    )
  }

  /// Schreibt eine Schlafprobe (unspezifisch „Schlaf“); dieselbe `syncIdentifier` ersetzt sie.
  func writeSleep(
    bedtime: Date,
    wake: Date,
    syncIdentifier: String
  ) async throws -> PlatformHealthWriteStatus {
    guard isAvailable(), let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else {
      throw NativeHealthKitError.unavailable
    }
    guard wake > bedtime, wake.timeIntervalSince(bedtime) <= 24 * 60 * 60,
      wake <= now().addingTimeInterval(300), Self.validCheckInSyncIdentifier(syncIdentifier)
    else { throw NativeHealthKitError.invalidSample }
    guard store.authorizationStatus(for: sleepType) == .sharingAuthorized else {
      return .notAuthorized
    }
    let version = Int64(now().timeIntervalSince1970 * 1000)
    if try await hasSample(type: sleepType, syncIdentifier: syncIdentifier, atLeastVersion: version) {
      return .alreadyPresent
    }
    let sample = HKCategorySample(
      type: sleepType,
      value: HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue,
      start: bedtime,
      end: wake,
      metadata: Self.syncMetadata(identifier: syncIdentifier, version: version)
    )
    do {
      try await store.save(sample)
      return .saved
    } catch {
      throw NativeHealthKitError.saveFailed
    }
  }

  /// Workout-Schreibrecht, ohne einen Dialog zu zeigen. Ohne Apple Health gilt es als verweigert,
  /// damit niemand nachfragt.
  func workoutWriteAccess() -> PlatformWorkoutWriteAccess {
    guard isAvailable() else { return .denied }
    switch store.authorizationStatus(for: HKObjectType.workoutType()) {
    case .sharingAuthorized: return .authorized
    case .notDetermined: return .notDetermined
    case .sharingDenied: return .denied
    @unknown default: return .denied
    }
  }

  /// Ob für den Cardio-Export noch ein Schreibrecht unbestimmt ist, etwa Puls, wenn das Workout
  /// schon erlaubt ist. Prüft die Teilmenge `GainerHealthTypes.cardioShare`, die auch die
  /// gemeinsame Anfrage enthält. Zeigt nie einen Dialog.
  func workoutSyncAuthorizationPending() async throws -> Bool {
    guard isAvailable() else { return false }
    return try await store.statusForAuthorizationRequest(
      toShare: GainerHealthTypes.cardioShare, read: []) == .shouldRequest
  }

  /// Löscht Gainers eigene Workouts mit dieser Kennung samt zugeordneten Proben (Puls, Distanz,
  /// Energie) und Route (#823). HealthKit lässt eine App nur selbst gespeicherte Objekte löschen;
  /// mit Teilen-Recht findet die Abfrage sie auch ohne Leserecht. `false`, wenn kein Workout
  /// (mehr) existiert.
  func deleteExportedWorkout(syncIdentifier: String) async throws -> Bool {
    guard isAvailable(), Self.validExportSyncIdentifier(syncIdentifier) else {
      throw NativeHealthKitError.invalidWorkout
    }
    guard store.authorizationStatus(for: HKObjectType.workoutType()) == .sharingAuthorized else {
      throw NativeHealthKitError.writePermissionNotGranted
    }
    let workouts = try await queryWorkouts(syncIdentifier: syncIdentifier)
    do {
      if !workouts.isEmpty {
        var objects: [HKObject] = try await associatedSamples(of: workouts)
        objects.append(contentsOf: workouts)
        try await store.delete(objects)
      }
      // Auch Gainer-Proben, die an keinem Workout (mehr) hängen, etwa nach einem beim Aufräumen
      // gescheiterten Export; für Cardio und Krafttraining (#804). Läuft auch ohne Workout.
      let removedSamples = try await removeStaleSamples(syncIdentifier: syncIdentifier, keepVersion: nil)
      return !workouts.isEmpty || removedSamples > 0
    } catch {
      // Keine Kennungen oder Nutzdaten loggen; das Ledger merkt den Fehler zum Wiederholen.
      throw NativeHealthKitError.deleteFailed
    }
  }

  /// Workout-Art eines Krafttrainings (#820, Entscheidung 820-2); vorher `.other`. Bestehende
  /// Exporte ändern sich erst mit einem neuen Export.
  static let strengthWorkoutActivityType: HKWorkoutActivityType = .traditionalStrengthTraining

  /// Gesamtenergie eines Workouts aus der gespeicherten Energie; nil ohne oder bei 0 kcal.
  static func totalEnergy(kcal: Double?) -> HKQuantity? {
    kcal.flatMap { $0 > 0 ? HKQuantity(unit: .kilocalorie(), doubleValue: $0) : nil }
  }

  /// Ob der Export neben der Gesamtenergie des Workouts eine eigene Probe (aktive Energie bzw.
  /// Distanz) über die Einheit schreibt (#820): nie bei Methode `watch`, sonst nur, wenn im
  /// Zeitraum keine Proben dieses Typs von einer Apple Watch liegen, auch nicht aus der
  /// ganztägigen Messung. Sonst zählte Apple Health die Energie doppelt. Ein Lesefehler zählt wie
  /// vorhandene Uhrproben: Die Gesamtenergie trägt das Workout auch ohne Probe.
  static func writesOwnActivitySample(
    method: String?, type: HKQuantityType, start: Date, end: Date, checker: NativeWatchSampleChecking
  ) async -> Bool {
    guard method != "watch" else { return false }
    let covered =
      (try? await checker.watchSamplesExist(type: type, start: start, end: end, scope: .anyAppleWatch)) ?? true
    return !covered
  }

  /// Schreibt ein beendetes Krafttraining als `traditionalStrengthTraining` (#820), mit Pulsproben
  /// je Wert der Reihe (#804) und der gespeicherten Energie als Gesamtenergie. Pulsproben entfallen
  /// ohne Schreibrecht für Puls und wenn die Gainer-Watch-App im Zeitraum schon welche geschrieben
  /// hat; eine eigene Energieprobe nach `writesOwnActivitySample`. Ohne Workout-Erlaubnis gibt es
  /// einen Fehler.
  ///
  /// Wie bei Cardio ersetzt HealthKit nur das Workout gleicher Kennung; jeder Aufruf räumt
  /// Gainers Proben anderer Versionen auf, auch `alreadyPresent`, und wirft, wenn das scheitert.
  func exportCompletedWorkout(_ export: NativeCompletedWorkoutExport) async throws -> NativeWorkoutExportResult {
    guard isAvailable(), export.syncVersion > 0,
      export.heartRateBpm.isEmpty
        || ((1...60).contains(export.sampleIntervalSeconds)
          && export.heartRateBpm.count <= 24 * 60 * 60 / export.sampleIntervalSeconds + 1),
      export.energyKcal.map({ $0.isFinite && $0 >= 0 && $0 <= 50_000 }) ?? true,
      Self.validWorkoutInterval(startedAt: export.startedAt, completedAt: export.completedAt, now: now()),
      let syncIdentifier = Self.stableWorkoutSyncIdentifier(
        accountId: export.accountId, workoutId: export.workoutId)
    else { throw NativeHealthKitError.invalidWorkout }

    let workoutType = HKObjectType.workoutType()
    guard store.authorizationStatus(for: workoutType) == .sharingAuthorized else {
      throw NativeHealthKitError.writePermissionNotGranted
    }

    let existing = try await queryWorkouts(syncIdentifier: syncIdentifier)
    let highestVersion = Self.highestSyncVersion(of: existing)
    do {
      if let highestVersion, highestVersion >= export.syncVersion {
        try await removeStaleSamples(syncIdentifier: syncIdentifier, keepVersion: highestVersion)
        return NativeWorkoutExportResult(
          status: "alreadyPresent",
          syncIdentifier: syncIdentifier,
          syncVersion: highestVersion
        )
      }
      try await removeReplacedSamples(of: existing, syncIdentifier: syncIdentifier, keepVersion: highestVersion)
    } catch {
      throw NativeHealthKitError.saveFailed
    }

    var samples: [HKSample] = []
    if !export.heartRateBpm.isEmpty, let heartRateType = HKObjectType.quantityType(forIdentifier: .heartRate),
      store.authorizationStatus(for: heartRateType) == .sharingAuthorized,
      // Ein Lesefehler zählt wie „keine Uhrproben“: Doppelter Puls ist besser als keiner.
      !((try? await watchSamplesExist(
        type: heartRateType, start: export.startedAt, end: export.completedAt, scope: .gainerWatchApp)) ?? false)
    {
      samples = Self.heartRateSamples(
        type: heartRateType,
        windows: Self.heartRateWindows(
          startedAt: export.startedAt,
          completedAt: export.completedAt,
          intervalSeconds: export.sampleIntervalSeconds,
          heartRateBpm: export.heartRateBpm
        ),
        metadata: Self.cardioSampleMetadata(identifier: syncIdentifier, version: export.syncVersion)
      )
    }
    let energy = Self.totalEnergy(kcal: export.energyKcal)
    if let energy, let energyType = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned),
      store.authorizationStatus(for: energyType) == .sharingAuthorized,
      await Self.writesOwnActivitySample(
        method: export.energyMethod, type: energyType, start: export.startedAt, end: export.completedAt,
        checker: self)
    {
      samples.append(
        HKQuantitySample(
          type: energyType,
          quantity: energy,
          start: export.startedAt,
          end: export.completedAt,
          metadata: Self.cardioSampleMetadata(identifier: syncIdentifier, version: export.syncVersion)
        ))
    }
    let workout = HKWorkout(
      activityType: Self.strengthWorkoutActivityType,
      start: export.startedAt,
      end: export.completedAt,
      duration: export.completedAt.timeIntervalSince(export.startedAt),
      totalEnergyBurned: energy,
      totalDistance: nil,
      metadata: Self.syncMetadata(identifier: syncIdentifier, version: export.syncVersion)
    )
    do {
      try await save(workout, with: samples, syncIdentifier: syncIdentifier, version: export.syncVersion)
      return NativeWorkoutExportResult(
        status: "saved",
        syncIdentifier: syncIdentifier,
        syncVersion: export.syncVersion
      )
    } catch {
      // Keine Kennungen oder Nutzdaten loggen. Ein neuer Versuch prüft zuerst den Bestand.
      throw NativeHealthKitError.saveFailed
    }
  }

  /// Ob im Zeitraum Proben von der Uhr im Sinne von `scope` liegen (#804, auch #820). Braucht
  /// Leserecht für den Typ; ohne liefert HealthKit nur eigene Proben und damit `false`.
  func watchSamplesExist(
    type: HKQuantityType, start: Date, end: Date, scope: NativeWatchSampleScope
  ) async throws -> Bool {
    guard end > start else { return false }
    let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: [])
    let samples = try await fetchSamples(type: type, predicate: predicate)
    let app = Bundle.main.bundleIdentifier
    return samples.contains {
      Self.isWatchSample(
        sourceBundleIdentifier: $0.sourceRevision.source.bundleIdentifier,
        deviceModel: $0.device?.model,
        appBundleIdentifier: app,
        scope: scope
      )
    }
  }

  private static func highestSyncVersion(of workouts: [HKWorkout]) -> Int64? {
    workouts.compactMap { ($0.metadata?[HKMetadataKeySyncVersion] as? NSNumber)?.int64Value }.max()
  }

  /// Je Fenster eine Pulsprobe mit Gainers Probenschlüssel.
  private static func heartRateSamples(
    type: HKQuantityType, windows: [NativeHeartRateWindow], metadata: [String: Any]
  ) -> [HKSample] {
    let unit = HKUnit.count().unitDivided(by: .minute())
    return windows.map {
      HKQuantitySample(
        type: type,
        quantity: HKQuantity(unit: unit, doubleValue: Double($0.bpm)),
        start: $0.start,
        end: $0.end,
        metadata: metadata
      )
    }
  }

  /// Vor jedem Schreiben: Altbestand ohne Gainer-Schlüssel hängt nur am alten Workout und wäre
  /// nach dem Ersetzen nicht mehr auffindbar. Verwaiste Proben abgebrochener Versuche gehen mit.
  /// Ein Fehler bricht ab, bevor etwas geschrieben ist.
  private func removeReplacedSamples(
    of existing: [HKWorkout], syncIdentifier: String, keepVersion: Int64?
  ) async throws {
    let untagged = try await associatedSamples(of: existing).filter {
      Self.isUntaggedCardioSample(metadata: $0.metadata)
    }
    if !untagged.isEmpty { try await store.delete(untagged) }
    try await removeStaleSamples(syncIdentifier: syncIdentifier, keepVersion: keepVersion)
  }

  /// Speichert Proben, Workout, ihre Zuordnung und mit `route` die Route (#823) und räumt danach
  /// Gainers Proben und Routen anderer Versionen auf. Scheitert das Workout, die Zuordnung oder die
  /// Route, löscht es das Geschriebene wieder; ein Workout ohne seine Proben würde später als
  /// vorhanden gelten. Scheitert nur das Aufräumen, wirft es; der nächste Aufruf landet im
  /// `alreadyPresent`-Zweig und räumt dort auf.
  private func save(
    _ workout: HKWorkout, with samples: [HKSample], route: [CLLocation]? = nil, syncIdentifier: String,
    version: Int64
  ) async throws {
    // Proben zuerst, damit das Workout nie ohne seine Pulskurve „fertig“ ist.
    if !samples.isEmpty { try await store.save(samples) }
    var workoutSaved = false
    do {
      try await store.save(workout)
      workoutSaved = true
      if !samples.isEmpty {
        // `add(_:to:)` hat keine async-Variante.
        let store = store
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
          store.add(samples, to: workout) { _, error in
            if let error {
              continuation.resume(throwing: error)
            } else {
              continuation.resume()
            }
          }
        }
      }
      if let route {
        // Zuletzt: Die Route braucht das gespeicherte Workout.
        try await saveRoute(
          route, to: workout, metadata: Self.routeMetadata(identifier: syncIdentifier, version: version))
      }
    } catch {
      var leftovers: [HKObject] = samples
      if workoutSaved { leftovers.append(workout) }
      if !leftovers.isEmpty { try? await store.delete(leftovers) }
      throw error
    }
    try await removeStaleSamples(syncIdentifier: syncIdentifier, keepVersion: version)
  }

  /// Schreibt die Route zum gespeicherten Workout (#823) in Teilen über einen eigenen
  /// `HKWorkoutRouteBuilder`, mit Gainers Schlüsseln. Bei einem Fehler verwirft es den Builder
  /// und wirft.
  private func saveRoute(_ locations: [CLLocation], to workout: HKWorkout, metadata: [String: Any]) async throws {
    let builder = HKWorkoutRouteBuilder(healthStore: store, device: nil)
    do {
      var start = 0
      while start < locations.count {
        let end = min(start + Self.routeBatchSize, locations.count)
        let batch = Array(locations[start..<end])
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
          builder.insertRouteData(batch) { success, error in
            if success {
              continuation.resume()
            } else {
              continuation.resume(throwing: error ?? NativeHealthKitError.saveFailed)
            }
          }
        }
        start = end
      }
      try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
        builder.finishRoute(with: workout, metadata: metadata) { route, error in
          if route != nil {
            continuation.resume()
          } else {
            continuation.resume(throwing: error ?? NativeHealthKitError.saveFailed)
          }
        }
      }
    } catch {
      builder.discard()
      throw error
    }
  }

  /// Ob Gainers eigene Route dieser Kennung und Version in Apple Health liegt (#823). Ohne
  /// Teilen-Recht für Routen kann keine liegen.
  private func hasStoredRoute(syncIdentifier: String, version: Int64) async throws -> Bool {
    let routeType = HKSeriesType.workoutRoute()
    guard store.authorizationStatus(for: routeType) == .sharingAuthorized else { return false }
    let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
      HKQuery.predicateForObjects(
        withMetadataKey: Self.cardioSampleIdentifierKey,
        operatorType: .equalTo,
        value: syncIdentifier
      ),
      HKQuery.predicateForObjects(from: HKSource.default()),
    ])
    let routes = try await fetchSamples(type: routeType, predicate: predicate)
    return routes.contains { route in
      (route.metadata?[Self.cardioSampleVersionKey] as? NSNumber)?.int64Value == version
    }
  }

  /// Workout-Art je Sportart der Cardio-Einheit (Wire-Name aus dem Sync-Vertrag). `distance` ist der
  /// Probentyp für die Distanz; nil, wo iOS 17 keinen passenden Typ hat (dann trägt nur das Workout
  /// die Gesamtdistanz).
  struct CardioWorkoutKind: Equatable {
    let activityType: HKWorkoutActivityType
    let indoor: Bool
    let distance: HKQuantityTypeIdentifier?
  }

  static func cardioWorkoutKind(for activityType: String) -> CardioWorkoutKind? {
    switch activityType {
    case "IndoorCycling":
      return CardioWorkoutKind(activityType: .cycling, indoor: true, distance: .distanceCycling)
    case "Running":
      return CardioWorkoutKind(activityType: .running, indoor: false, distance: .distanceWalkingRunning)
    case "Walking":
      return CardioWorkoutKind(activityType: .walking, indoor: false, distance: .distanceWalkingRunning)
    case "Hiking":
      return CardioWorkoutKind(activityType: .hiking, indoor: false, distance: .distanceWalkingRunning)
    case "OutdoorCycling":
      return CardioWorkoutKind(activityType: .cycling, indoor: false, distance: .distanceCycling)
    case "Rowing":
      return CardioWorkoutKind(activityType: .rowing, indoor: true, distance: nil)
    case "Elliptical":
      return CardioWorkoutKind(activityType: .elliptical, indoor: true, distance: nil)
    case "SkiErgometer":
      return CardioWorkoutKind(activityType: .crossCountrySkiing, indoor: true, distance: nil)
    case "StairStepper":
      return CardioWorkoutKind(activityType: .stairClimbing, indoor: true, distance: nil)
    case "Treadmill":
      return CardioWorkoutKind(activityType: .running, indoor: true, distance: .distanceWalkingRunning)
    default:
      return nil
    }
  }

  /// Schreibt eine Cardio-Einheit als Workout ihrer Sportart mit Pulsproben; Geräte gelten als
  /// Indoor-Workout. Distanz und Energie trägt das Workout, wenn sie gespeichert sind; eigene
  /// Distanz- und Energieproben nur nach `writesOwnActivitySample` (#820). Fehlt die Erlaubnis für
  /// einen einzelnen Probentyp, entfallen nur dessen Proben; ohne Workout-Erlaubnis gibt es einen
  /// Fehler.
  ///
  /// Mit Strecke (#823, nur Outdoor-Arten) ist es ein Outdoor-Workout mit `HKWorkoutRoute`;
  /// `routeSaved` sagt, ob die Route in Apple Health liegt. Ohne Teilen-Recht für Routen sichert es
  /// ohne Route (`routeSaved` false), ohne Strecke bleibt `routeSaved` nil.
  ///
  /// HealthKit ersetzt beim Speichern nur das Workout gleicher Kennung; dessen Puls-, Distanz- und
  /// Energieproben blieben stehen und zählten doppelt. Jeder Aufruf räumt sie deshalb auf, auch
  /// `alreadyPresent`, und wirft, wenn das scheitert: Dart vermerkt den Fehlversuch und versucht es
  /// erneut, bis nichts Ersetztes mehr übrig ist.
  func exportCardioSession(_ export: NativeCardioExport) async throws -> NativeWorkoutExportResult {
    guard isAvailable(), export.syncVersion > 0, let kind = Self.cardioWorkoutKind(for: export.activityType),
      (1...60).contains(export.sampleIntervalSeconds),
      export.heartRateBpm.count <= 24 * 60 * 60 / export.sampleIntervalSeconds + 1,
      Self.validWorkoutInterval(startedAt: export.startedAt, completedAt: export.completedAt, now: now()),
      export.distanceKm.map({ $0.isFinite && $0 >= 0 && $0 <= 5_000 }) ?? true,
      export.energyKcal.map({ $0.isFinite && $0 >= 0 && $0 <= 50_000 }) ?? true,
      let syncIdentifier = Self.stableCardioSyncIdentifier(
        accountId: export.accountId, sessionId: export.sessionId),
      let pauseEvents = Self.cardioPauseEvents(
        startedAt: export.startedAt, completedAt: export.completedAt, pauses: export.pauses)
    else { throw NativeHealthKitError.invalidWorkout }

    let workoutType = HKObjectType.workoutType()
    guard store.authorizationStatus(for: workoutType) == .sharingAuthorized else {
      throw NativeHealthKitError.writePermissionNotGranted
    }
    // Strecke (#823): nur bei Outdoor-Arten; eine ungültige Strecke gilt als ungültiges Workout.
    // Ohne Teilen-Recht für Routen oder ohne Punkt bis zum Ende sichert der Export ohne Route.
    let track: NativeCardioTrack? = kind.indoor ? nil : export.track
    var route: [CLLocation]? = nil
    if let track {
      guard let locations = Self.routeLocations(
        track: track, startedAt: export.startedAt, completedAt: export.completedAt)
      else { throw NativeHealthKitError.invalidWorkout }
      if !locations.isEmpty, store.authorizationStatus(for: HKSeriesType.workoutRoute()) == .sharingAuthorized {
        route = locations
      }
    }

    let existing = try await queryWorkouts(syncIdentifier: syncIdentifier)
    let highestVersion = Self.highestSyncVersion(of: existing)
    do {
      if let highestVersion, highestVersion >= export.syncVersion {
        // Holt ein nach einem früheren Speichern gescheitertes Aufräumen nach.
        try await removeStaleSamples(syncIdentifier: syncIdentifier, keepVersion: highestVersion)
        var routeSaved: Bool? = nil
        if track != nil {
          routeSaved = try await hasStoredRoute(syncIdentifier: syncIdentifier, version: highestVersion)
        }
        return NativeWorkoutExportResult(
          status: "alreadyPresent",
          syncIdentifier: syncIdentifier,
          syncVersion: highestVersion,
          routeSaved: routeSaved
        )
      }
      try await removeReplacedSamples(of: existing, syncIdentifier: syncIdentifier, keepVersion: highestVersion)
    } catch {
      throw NativeHealthKitError.saveFailed
    }
    let sampleMetadata = Self.cardioSampleMetadata(identifier: syncIdentifier, version: export.syncVersion)

    var samples: [HKSample] = []
    func canShare(_ type: HKQuantityType) -> Bool {
      store.authorizationStatus(for: type) == .sharingAuthorized
    }
    if let heartRateType = HKObjectType.quantityType(forIdentifier: .heartRate), canShare(heartRateType) {
      samples = Self.heartRateSamples(
        type: heartRateType,
        windows: Self.heartRateWindows(
          startedAt: export.startedAt,
          completedAt: export.completedAt,
          intervalSeconds: export.sampleIntervalSeconds,
          heartRateBpm: export.heartRateBpm
        ),
        metadata: sampleMetadata
      )
    }
    if let distanceKm = export.distanceKm, distanceKm > 0, let distanceIdentifier = kind.distance,
      let distanceType = HKObjectType.quantityType(forIdentifier: distanceIdentifier), canShare(distanceType),
      await Self.writesOwnActivitySample(
        method: export.energyMethod, type: distanceType, start: export.startedAt, end: export.completedAt,
        checker: self)
    {
      samples.append(
        HKQuantitySample(
          type: distanceType,
          quantity: HKQuantity(unit: .meterUnit(with: .kilo), doubleValue: distanceKm),
          start: export.startedAt,
          end: export.completedAt,
          metadata: sampleMetadata
        ))
    }
    if let energyKcal = export.energyKcal, energyKcal > 0,
      let energyType = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned), canShare(energyType),
      await Self.writesOwnActivitySample(
        method: export.energyMethod, type: energyType, start: export.startedAt, end: export.completedAt,
        checker: self)
    {
      samples.append(
        HKQuantitySample(
          type: energyType,
          quantity: HKQuantity(unit: .kilocalorie(), doubleValue: energyKcal),
          start: export.startedAt,
          end: export.completedAt,
          metadata: sampleMetadata
        ))
    }

    var metadata = Self.syncMetadata(identifier: syncIdentifier, version: export.syncVersion)
    if kind.indoor {
      metadata[HKMetadataKeyIndoorWorkout] = NSNumber(value: true)
    } else if track != nil {
      metadata[HKMetadataKeyIndoorWorkout] = NSNumber(value: false)
    }
    let distance = export.distanceKm.flatMap { $0 > 0 ? HKQuantity(unit: .meterUnit(with: .kilo), doubleValue: $0) : nil }
    let energy = Self.totalEnergy(kcal: export.energyKcal)
    let workout: HKWorkout
    if pauseEvents.isEmpty {
      workout = HKWorkout(
        activityType: kind.activityType,
        start: export.startedAt,
        end: export.completedAt,
        duration: export.completedAt.timeIntervalSince(export.startedAt),
        totalEnergyBurned: energy,
        totalDistance: distance,
        metadata: metadata
      )
    } else {
      // Mit Ereignissen rechnet HealthKit die Dauer aus der aktiven Zeit: Eine Pause schaltet
      // auf inaktiv, ein Fortsetzen zurück. Die Pulsproben bleiben vollständig.
      workout = HKWorkout(
        activityType: kind.activityType,
        start: export.startedAt,
        end: export.completedAt,
        workoutEvents: pauseEvents.map {
          HKWorkoutEvent(
            type: $0.isPause ? .pause : .resume,
            dateInterval: DateInterval(start: $0.at, duration: 0),
            metadata: nil)
        },
        totalEnergyBurned: energy,
        totalDistance: distance,
        metadata: metadata
      )
    }
    do {
      try await save(
        workout, with: samples, route: route, syncIdentifier: syncIdentifier, version: export.syncVersion)
      return NativeWorkoutExportResult(
        status: "saved",
        syncIdentifier: syncIdentifier,
        syncVersion: export.syncVersion,
        routeSaved: track == nil ? nil : (route != nil)
      )
    } catch {
      // Keine Nutzdaten loggen. Ein neuer Versuch prüft zuerst den Bestand per Kennung und Version.
      throw NativeHealthKitError.saveFailed
    }
  }

  private func validateRange(from start: Date, to end: Date) throws {
    let duration = end.timeIntervalSince(start)
    guard duration > 0, duration <= 5 * 366 * 24 * 60 * 60,
      end <= now().addingTimeInterval(300)
    else { throw NativeHealthKitError.invalidDateRange }
  }

  private func fetchSamples(type: HKSampleType, predicate: NSPredicate?) async throws -> [HKSample] {
    try await withCheckedThrowingContinuation { continuation in
      let query = HKSampleQuery(
        sampleType: type,
        predicate: predicate,
        limit: HKObjectQueryNoLimit,
        sortDescriptors: nil
      ) { _, results, error in
        if error != nil {
          continuation.resume(throwing: NativeHealthKitError.queryFailed)
        } else {
          continuation.resume(returning: results ?? [])
        }
      }
      store.execute(query)
    }
  }

  private func hasSample(
    type: HKSampleType,
    syncIdentifier: String,
    atLeastVersion version: Int64
  ) async throws -> Bool {
    let predicate = HKQuery.predicateForObjects(
      withMetadataKey: HKMetadataKeySyncIdentifier,
      operatorType: .equalTo,
      value: syncIdentifier
    )
    let existing = try await fetchSamples(type: type, predicate: predicate)
    let highest = existing.compactMap { sample -> Int64? in
      (sample.metadata?[HKMetadataKeySyncVersion] as? NSNumber)?.int64Value
    }.max()
    guard let highest else { return false }
    return highest >= version
  }

  private func queryBodyMass(
    type: HKQuantityType,
    predicate: NSPredicate,
    sort: NSSortDescriptor
  ) async throws -> [HKQuantitySample] {
    try await withCheckedThrowingContinuation { continuation in
      let query = HKSampleQuery(
        sampleType: type,
        predicate: predicate,
        limit: 1000,
        sortDescriptors: [sort]
      ) { _, results, error in
        if error != nil {
          continuation.resume(throwing: NativeHealthKitError.queryFailed)
        } else {
          continuation.resume(returning: (results as? [HKQuantitySample]) ?? [])
        }
      }
      store.execute(query)
    }
  }

  /// Löscht Gainers eigene Proben dieser Kennung (Cardio-Einheit oder Krafttraining) außer denen
  /// von `keepVersion` und liefert ihre Anzahl. Das Prädikat verlangt Gainers Schlüssel mit dieser
  /// Kennung und Gainer als Quelle. Wirft bei Abfrage- oder Löschfehler. Nur Typen mit
  /// Teilen-Recht: andere lassen sich ohnehin nicht löschen.
  @discardableResult
  private func removeStaleSamples(syncIdentifier: String, keepVersion: Int64?) async throws -> Int {
    let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
      HKQuery.predicateForObjects(
        withMetadataKey: Self.cardioSampleIdentifierKey,
        operatorType: .equalTo,
        value: syncIdentifier
      ),
      HKQuery.predicateForObjects(from: HKSource.default()),
    ])
    var stale: [HKSample] = []
    for sampleType in Self.associatedSampleTypes()
    where store.authorizationStatus(for: sampleType) == .sharingAuthorized {
      let found = try await fetchSamples(type: sampleType, predicate: predicate)
      stale.append(contentsOf: found.filter {
        Self.isStaleCardioSample(metadata: $0.metadata, identifier: syncIdentifier, keepVersion: keepVersion)
      })
    }
    if !stale.isEmpty { try await store.delete(stale) }
    return stale.count
  }

  /// Proben, die den Workouts zugeordnet sind, nur für Typen mit Teilen-Recht (andere lassen sich
  /// ohnehin nicht löschen).
  private func associatedSamples(of workouts: [HKWorkout]) async throws -> [HKSample] {
    var samples: [HKSample] = []
    for workout in workouts {
      let predicate = HKQuery.predicateForObjects(from: workout)
      for sampleType in Self.associatedSampleTypes()
      where store.authorizationStatus(for: sampleType) == .sharingAuthorized {
        let found = try await fetchSamples(type: sampleType, predicate: predicate)
        samples.append(contentsOf: found)
      }
    }
    return samples
  }

  private func queryWorkouts(syncIdentifier: String) async throws -> [HKWorkout] {
    let workoutType = HKObjectType.workoutType()
    let predicate = HKQuery.predicateForObjects(
      withMetadataKey: HKMetadataKeySyncIdentifier,
      operatorType: .equalTo,
      value: syncIdentifier
    )
    return try await withCheckedThrowingContinuation { continuation in
      let query = HKSampleQuery(
        sampleType: workoutType,
        predicate: predicate,
        limit: HKObjectQueryNoLimit,
        sortDescriptors: nil
      ) { _, results, error in
        if error != nil {
          continuation.resume(throwing: NativeHealthKitError.queryFailed)
        } else {
          continuation.resume(returning: (results as? [HKWorkout]) ?? [])
        }
      }
      store.execute(query)
    }
  }
}

extension NativeHealthKit: NativeWatchSampleChecking {}
