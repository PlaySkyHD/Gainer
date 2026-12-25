import Foundation
import HealthKit

/// Liest Tagesaktivität (Schritte, aktive Energie), Erholungswerte (Schlaf, Ruhepuls, HRV) und
/// Workouts aus Apple Health für den automatischen Import. Nur Lesen: Diese Klasse schreibt
/// nichts nach Apple Health und fragt nichts an; das Leserecht kommt aus der gemeinsamen Anfrage (`GainerHealthTypes.phoneRead`).
final class NativeHealthActivity: HealthActivityApi {
  /// Höchstens so viele Pulswerte je Workout (eine Probe je Sekunde über 24 h).
  static let maxHeartRateSamples = 86_400

  /// Längster Zeitraum einer Tagesabfrage.
  static let maxDailyRangeSeconds: TimeInterval = 400 * 24 * 60 * 60

  /// Workouts darüber lehnt der Server ab; für sie wird kein Puls gelesen.
  static let maxWorkoutSeconds: TimeInterval = 24 * 60 * 60

  private let store: HKHealthStore
  private let now: () -> Date

  init(store: HKHealthStore = HKHealthStore(), now: @escaping () -> Date = Date.init) {
    self.store = store
    self.now = now
  }

  func readDailyActivity(
    fromUtcEpochMilliseconds: Int64,
    toUtcEpochMilliseconds: Int64,
    timeZoneId: String?
  ) async throws -> [HealthActivityDayData] {
    guard HKHealthStore.isHealthDataAvailable(),
      let stepType = HKObjectType.quantityType(forIdentifier: .stepCount),
      let energyType = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)
    else { throw NativeHealthActivity.unavailable() }

    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZoneId.flatMap { TimeZone(identifier: $0) } ?? TimeZone.current
    // HealthKit lehnt Zeiträume ab, die in der Zukunft enden: „bis heute“ endet jetzt.
    let requestedEnd = Date(timeIntervalSince1970: Double(toUtcEpochMilliseconds) / 1000)
    let end = min(requestedEnd, now())
    let start = calendar.startOfDay(
      for: Date(timeIntervalSince1970: Double(fromUtcEpochMilliseconds) / 1000))
    guard end > start, end.timeIntervalSince(start) <= Self.maxDailyRangeSeconds else {
      throw NativeHealthActivity.failure("health_invalid_range", "The requested HealthKit date range is invalid.")
    }

    let steps = try await dailySums(
      type: stepType, unit: .count(), start: start, end: end, calendar: calendar)
    let energy = try await dailySums(
      type: energyType, unit: .kilocalorie(), start: start, end: end, calendar: calendar)

    var days: [HealthActivityDayData] = []
    var day = start
    while day < end {
      let key = NativeHealthActivity.localDate(day, calendar: calendar)
      days.append(HealthActivityDayData(localDate: key, steps: steps[key], activeEnergyKcal: energy[key]))
      guard let next = calendar.date(byAdding: .day, value: 1, to: day), next > day else { break }
      day = next
    }
    return days
  }

  func readRecovery(
    fromUtcEpochMilliseconds: Int64,
    toUtcEpochMilliseconds: Int64
  ) async throws -> HealthActivityRecoveryData {
    guard HKHealthStore.isHealthDataAvailable() else { throw NativeHealthActivity.unavailable() }
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone.current
    // HealthKit lehnt Zeiträume ab, die in der Zukunft enden.
    let end = min(Date(timeIntervalSince1970: Double(toUtcEpochMilliseconds) / 1000), now())
    let start = calendar.startOfDay(
      for: Date(timeIntervalSince1970: Double(fromUtcEpochMilliseconds) / 1000))
    guard end > start, end.timeIntervalSince(start) <= Self.maxDailyRangeSeconds,
      let firstNight = Self.nightWindow(of: start, calendar: calendar)
    else {
      throw NativeHealthActivity.failure("health_invalid_range", "The requested HealthKit date range is invalid.")
    }

    let ownBundle = Bundle.main.bundleIdentifier
    let sleep = try await samples(type: HKCategoryType(.sleepAnalysis), start: firstNight.start, end: end)
    let segments = sleep.compactMap { sample -> NativeSleepSegment? in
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
    let restingHeartRates = try await samples(
      type: GainerHealthTypes.restingHeartRate, start: start, end: end)
    let heartRateVariabilities = try await samples(
      type: GainerHealthTypes.heartRateVariability, start: firstNight.start, end: end)
    return HealthActivityRecoveryData(
      nights: Self.nights(segments, from: start, to: end, calendar: calendar),
      restingHeartRates: Self.recoverySamples(
        restingHeartRates, unit: HKUnit.count().unitDivided(by: .minute())),
      heartRateVariabilities: Self.recoverySamples(
        heartRateVariabilities, unit: .secondUnit(with: .milli))
    )
  }

  func readWorkouts(
    anchor: FlutterStandardTypedData?,
    sinceUtcEpochMilliseconds: Int64
  ) async throws -> HealthActivityWorkoutBatch {
    guard HKHealthStore.isHealthDataAvailable() else { throw NativeHealthActivity.unavailable() }
    let since = Date(timeIntervalSince1970: Double(sinceUtcEpochMilliseconds) / 1000)
    guard since <= now() else {
      throw NativeHealthActivity.failure("health_invalid_range", "The requested HealthKit date range is invalid.")
    }
    let previous = anchor.flatMap { NativeHealthActivity.decodeAnchor($0.data) }
    let predicate = HKQuery.predicateForSamples(withStart: since, end: nil, options: .strictStartDate)
    let (workouts, nextAnchor) = try await anchoredWorkouts(predicate: predicate, anchor: previous)

    let ownBundle = Bundle.main.bundleIdentifier
    var described: [HealthActivityWorkout] = []
    for workout in workouts {
      described.append(await describe(workout, ownBundle: ownBundle))
    }
    let anchorData = nextAnchor
      .flatMap { NativeHealthActivity.encodeAnchor($0) }
      .map { FlutterStandardTypedData(bytes: $0) }
    return HealthActivityWorkoutBatch(workouts: described, anchor: anchorData)
  }

  // MARK: - Abfragen

  /// Alle Proben, die im Zeitraum beginnen, nach Beginn sortiert.
  private func samples(type: HKSampleType, start: Date, end: Date) async throws -> [HKSample] {
    let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
    let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)
    let store = store
    return try await withCheckedThrowingContinuation {
      (continuation: CheckedContinuation<[HKSample], Error>) in
      let query = HKSampleQuery(
        sampleType: type,
        predicate: predicate,
        limit: HKObjectQueryNoLimit,
        sortDescriptors: [sort]
      ) { _, results, error in
        if let error, !NativeHealthActivity.meansNoSamples(error) {
          continuation.resume(
            throwing: NativeHealthActivity.failure(
              "health_query_failed", "Apple Health could not complete the requested query."))
        } else {
          continuation.resume(returning: results ?? [])
        }
      }
      store.execute(query)
    }
  }

  /// Tagessummen; Schlüssel ist der lokale Tag. Tage ohne Probe fehlen (nie 0). Die
  /// Statistikabfrage dedupliziert Uhr und iPhone selbst.
  private func dailySums(
    type: HKQuantityType,
    unit: HKUnit,
    start: Date,
    end: Date,
    calendar: Calendar
  ) async throws -> [String: Double] {
    let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: [])
    let store = store
    return try await withCheckedThrowingContinuation {
      (continuation: CheckedContinuation<[String: Double], Error>) in
      let query = HKStatisticsCollectionQuery(
        quantityType: type,
        quantitySamplePredicate: predicate,
        options: .cumulativeSum,
        anchorDate: start,
        intervalComponents: DateComponents(day: 1)
      )
      // Nur der erste Ergebnisblock: Ohne `statisticsUpdateHandler` endet die Abfrage danach,
      // und die Continuation wird genau einmal fortgesetzt.
      query.initialResultsHandler = { _, collection, error in
        if let error {
          if (error as? HKError)?.code == .errorNoData {
            continuation.resume(returning: [:])
          } else {
            continuation.resume(
              throwing: NativeHealthActivity.failure(
                "health_query_failed", "Apple Health could not complete the requested query."))
          }
          return
        }
        var sums: [String: Double] = [:]
        for statistics in collection?.statistics() ?? [] {
          guard let sum = statistics.sumQuantity() else { continue }
          let value = sum.doubleValue(for: unit)
          guard value.isFinite, value >= 0 else { continue }
          sums[NativeHealthActivity.localDate(statistics.startDate, calendar: calendar)] = value
        }
        continuation.resume(returning: sums)
      }
      store.execute(query)
    }
  }

  /// Einmalige Ankerabfrage ohne `updateHandler`; gelöschte Objekte werden ignoriert.
  private func anchoredWorkouts(
    predicate: NSPredicate,
    anchor: HKQueryAnchor?
  ) async throws -> ([HKWorkout], HKQueryAnchor?) {
    let store = store
    return try await withCheckedThrowingContinuation {
      (continuation: CheckedContinuation<([HKWorkout], HKQueryAnchor?), Error>) in
      let query = HKAnchoredObjectQuery(
        type: HKObjectType.workoutType(),
        predicate: predicate,
        anchor: anchor,
        limit: HKObjectQueryNoLimit
      ) { _, samples, _, newAnchor, error in
        if error != nil {
          continuation.resume(
            throwing: NativeHealthActivity.failure(
              "health_query_failed", "Apple Health could not complete the requested query."))
          return
        }
        continuation.resume(returning: ((samples as? [HKWorkout]) ?? [], newAnchor))
      }
      store.execute(query)
    }
  }

  /// Eigene Workouts: die der App und die der Gainer-Watch-App (`<App-ID>.watchkitapp`),
  /// die ihr Workout zwar verwirft, aber nach einem Absturz eines hinterlassen kann.
  static func isOwnSource(_ bundleIdentifier: String, ownBundle: String?) -> Bool {
    guard let ownBundle, !ownBundle.isEmpty else { return false }
    return bundleIdentifier == ownBundle || bundleIdentifier == ownBundle + ".watchkitapp"
  }

  private func describe(_ workout: HKWorkout, ownBundle: String?) async -> HealthActivityWorkout {
    let source = workout.sourceRevision.source
    let fromThisApp = NativeHealthActivity.isOwnSource(source.bundleIdentifier, ownBundle: ownBundle)
    let kind = NativeHealthActivity.activityKind(workout.workoutActivityType)
    let span = workout.endDate.timeIntervalSince(workout.startDate)
    // Puls nur für Sportarten, die Gainer importieren kann; ein Lesefehler kostet nur die Kurve.
    var heartRate: [HealthActivityHeartRatePoint] = []
    if !fromThisApp, kind != "other", span > 0, span <= NativeHealthActivity.maxWorkoutSeconds {
      heartRate = (try? await heartRatePoints(start: workout.startDate, end: workout.endDate)) ?? []
    }
    return HealthActivityWorkout(
      uuid: workout.uuid.uuidString.lowercased(),
      activityTypeRawValue: Int64(workout.workoutActivityType.rawValue),
      activityKind: kind,
      isIndoor: NativeHealthActivity.isIndoor(workout),
      startUtcEpochMilliseconds: NativeHealthActivity.milliseconds(workout.startDate),
      endUtcEpochMilliseconds: NativeHealthActivity.milliseconds(workout.endDate),
      durationSeconds: workout.duration,
      distanceKm: NativeHealthActivity.distanceKm(workout, kind: kind),
      activeEnergyKcal: NativeHealthActivity.activeEnergyKcal(workout),
      sourceName: source.name,
      sourceBundleIdentifier: source.bundleIdentifier,
      fromThisApp: fromThisApp,
      syncIdentifier: workout.metadata?[HKMetadataKeySyncIdentifier] as? String,
      heartRate: heartRate
    )
  }

  /// Pulswerte im Workout, nach Beginn sortiert; Proben vor dem Start entfallen.
  private func heartRatePoints(start: Date, end: Date) async throws -> [HealthActivityHeartRatePoint] {
    guard let type = HKObjectType.quantityType(forIdentifier: .heartRate) else { return [] }
    let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: [])
    let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)
    let store = store
    let samples: [HKQuantitySample] = try await withCheckedThrowingContinuation {
      (continuation: CheckedContinuation<[HKQuantitySample], Error>) in
      let query = HKSampleQuery(
        sampleType: type,
        predicate: predicate,
        limit: NativeHealthActivity.maxHeartRateSamples,
        sortDescriptors: [sort]
      ) { _, results, error in
        if error != nil {
          continuation.resume(
            throwing: NativeHealthActivity.failure(
              "health_query_failed", "Apple Health could not complete the requested query."))
        } else {
          continuation.resume(returning: (results as? [HKQuantitySample]) ?? [])
        }
      }
      store.execute(query)
    }
    let unit = HKUnit.count().unitDivided(by: .minute())
    var points: [HealthActivityHeartRatePoint] = []
    points.reserveCapacity(samples.count)
    for sample in samples {
      let bpm = sample.quantity.doubleValue(for: unit)
      let offset = sample.startDate.timeIntervalSince(start)
      guard bpm.isFinite, bpm > 0, offset >= 0 else { continue }
      points.append(
        HealthActivityHeartRatePoint(offsetMilliseconds: Int64((offset * 1000).rounded()), bpm: bpm))
    }
    return points
  }

  // MARK: - Reine Hilfsfunktionen

  /// Ein Typ ohne Proben oder einer, nach dem Gainer noch nicht gefragt hat (neu nach einem
  /// Update). Die übrigen Erholungswerte bleiben lesbar.
  static func meansNoSamples(_ error: Error) -> Bool {
    switch (error as? HKError)?.code {
    case .errorNoData, .errorAuthorizationNotDetermined: return true
    default: return false
    }
  }

  /// Nacht zum Tag wie im Check-in: 18:00 des Vortags bis 14:00 des Tags (lokal).
  static func nightWindow(of day: Date, calendar: Calendar) -> DateInterval? {
    guard let previous = calendar.date(byAdding: .day, value: -1, to: day),
      let start = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: previous),
      let end = calendar.date(bySettingHour: 14, minute: 0, second: 0, of: day),
      end > start
    else { return nil }
    return DateInterval(start: start, end: end)
  }

  /// Eine Nacht je Tag mit Schlafphasen, ausgewertet mit `NativeSleepAnalysis` wie im Check-in.
  static func nights(
    _ segments: [NativeSleepSegment], from start: Date, to end: Date, calendar: Calendar
  ) -> [HealthActivityNight] {
    var nights: [HealthActivityNight] = []
    var day = start
    while day < end {
      if let window = nightWindow(of: day, calendar: calendar),
        let night = NativeSleepAnalysis.summarize(
          segments.filter { $0.start >= window.start && $0.start < window.end })
      {
        nights.append(
          HealthActivityNight(
            localDate: localDate(day, calendar: calendar),
            bedtimeUtcEpochMilliseconds: night.bedtimeUtcEpochMilliseconds,
            wakeUtcEpochMilliseconds: night.wakeUtcEpochMilliseconds,
            fromGainer: night.fromGainer
          ))
      }
      guard let next = calendar.date(byAdding: .day, value: 1, to: day), next > day else { break }
      day = next
    }
    return nights
  }

  private static func recoverySamples(_ samples: [HKSample], unit: HKUnit) -> [HealthActivityRecoverySample] {
    samples.compactMap { sample in
      guard let quantity = (sample as? HKQuantitySample)?.quantity else { return nil }
      let value = quantity.doubleValue(for: unit)
      guard value.isFinite, value > 0 else { return nil }
      return HealthActivityRecoverySample(
        startUtcEpochMilliseconds: milliseconds(sample.startDate),
        endUtcEpochMilliseconds: milliseconds(sample.endDate),
        value: value
      )
    }
  }

  /// Fester Name der Sportart für Dart; alles, was Gainer nicht importiert, ist `other`.
  static func activityKind(_ type: HKWorkoutActivityType) -> String {
    switch type {
    case .running: return "running"
    case .walking: return "walking"
    case .hiking: return "hiking"
    case .cycling: return "cycling"
    case .rowing: return "rowing"
    case .elliptical: return "elliptical"
    case .stairClimbing: return "stairClimbing"
    case .crossCountrySkiing: return "crossCountrySkiing"
    default: return "other"
    }
  }

  static func isIndoor(_ workout: HKWorkout) -> Bool {
    let value = workout.metadata?[HKMetadataKeyIndoorWorkout]
    if let number = value as? NSNumber { return number.boolValue }
    return (value as? Bool) ?? false
  }

  /// Distanz aus der Statistik des passenden Distanztyps, sonst die Gesamtdistanz des Workouts.
  static func distanceKm(_ workout: HKWorkout, kind: String) -> Double? {
    var identifier: HKQuantityTypeIdentifier?
    switch kind {
    case "running", "walking", "hiking": identifier = .distanceWalkingRunning
    case "cycling": identifier = .distanceCycling
    default: identifier = nil
    }
    var quantity: HKQuantity?
    if let identifier, let type = HKObjectType.quantityType(forIdentifier: identifier) {
      quantity = workout.statistics(for: type)?.sumQuantity()
    }
    if quantity == nil { quantity = workout.totalDistance }
    guard let quantity else { return nil }
    let kilometers = quantity.doubleValue(for: .meterUnit(with: .kilo))
    return kilometers.isFinite && kilometers >= 0 ? kilometers : nil
  }

  /// Aktive Energie aus der Statistik, sonst die Gesamtenergie des Workouts.
  static func activeEnergyKcal(_ workout: HKWorkout) -> Double? {
    var quantity: HKQuantity?
    if let type = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned) {
      quantity = workout.statistics(for: type)?.sumQuantity()
    }
    if quantity == nil { quantity = workout.totalEnergyBurned }
    guard let quantity else { return nil }
    let kilocalories = quantity.doubleValue(for: .kilocalorie())
    return kilocalories.isFinite && kilocalories >= 0 ? kilocalories : nil
  }

  /// „YYYY-MM-DD“ im gregorianischen Kalender und in dessen Zeitzone.
  static func localDate(_ date: Date, calendar: Calendar) -> String {
    let components = calendar.dateComponents([.year, .month, .day], from: date)
    return "\(padded(components.year ?? 0, 4))-\(padded(components.month ?? 0, 2))-\(padded(components.day ?? 0, 2))"
  }

  private static func padded(_ value: Int, _ width: Int) -> String {
    let text = String(value)
    return String(repeating: "0", count: max(0, width - text.count)) + text
  }

  static func milliseconds(_ date: Date) -> Int64 {
    Int64((date.timeIntervalSince1970 * 1000).rounded())
  }

  static func encodeAnchor(_ anchor: HKQueryAnchor) -> Data? {
    try? NSKeyedArchiver.archivedData(withRootObject: anchor, requiringSecureCoding: true)
  }

  /// Ein unlesbarer Anker gilt als keiner; der Import liest dann ab `since` neu (idempotent).
  static func decodeAnchor(_ data: Data) -> HKQueryAnchor? {
    guard !data.isEmpty else { return nil }
    return try? NSKeyedUnarchiver.unarchivedObject(ofClass: HKQueryAnchor.self, from: data)
  }

  private static func unavailable() -> HealthActivityPigeonError {
    failure("health_unavailable", "Apple Health data is unavailable on this device.")
  }

  /// Fehler ohne Nutzdaten; die Klasse gehört zu `HealthActivityApi.g.swift`, damit Pigeon den
  /// Code an Dart weitergibt.
  private static func failure(_ code: String, _ message: String) -> HealthActivityPigeonError {
    HealthActivityPigeonError(code: code, message: message, details: nil)
  }
}
