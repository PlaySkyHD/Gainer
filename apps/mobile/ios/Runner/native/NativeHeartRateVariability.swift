import Foundation
import HealthKit

/// Liest die HRV (SDNN) aus Apple Health, die die Apple Watch misst. Gainer
/// schreibt keine HRV-Werte nach Apple Health.
final class NativeHeartRateVariability {
  /// Plausibler SDNN-Bereich in ms; Werte außerhalb gelten als Messfehler.
  static let validRangeMs: ClosedRange<Double> = 1...300

  private let store: HKHealthStore

  init(store: HKHealthStore? = nil) {
    self.store = store ?? HKHealthStore()
  }

  private static var sdnnType: HKQuantityType? {
    HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN)
  }

  func requestAuthorization() async throws -> PlatformAuthorizationRequestResult {
    guard HKHealthStore.isHealthDataAvailable(), let type = Self.sdnnType else {
      throw Self.unavailable
    }
    try await store.requestAuthorization(toShare: [], read: [type])
    return .requestCompleted
  }

  /// Jüngster SDNN-Wert aller Quellen, der zwischen [since] und [now] endete.
  /// Nil ohne Wert, ohne Leseerlaubnis (HealthKit verrät das nicht) oder außerhalb
  /// des plausiblen Bereichs.
  func latest(since: Date, now: Date = Date()) async throws -> PlatformHeartRateVariability? {
    guard HKHealthStore.isHealthDataAvailable(), let type = Self.sdnnType else {
      throw Self.unavailable
    }
    // HealthKit lehnt Zeiträume ab, die in der Zukunft enden.
    guard since < now else { return nil }
    let predicate = HKQuery.predicateForSamples(withStart: since, end: now, options: [])
    let descriptor = HKSampleQueryDescriptor(
      predicates: [.quantitySample(type: type, predicate: predicate)],
      sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
      limit: 1
    )
    let samples: [HKQuantitySample]
    do {
      samples = try await descriptor.result(for: store)
    } catch {
      throw PigeonError(code: "health_query_failed", message: "Apple Health could not be read.", details: nil)
    }
    guard let sample = samples.first else { return nil }
    let milliseconds = sample.quantity.doubleValue(for: .secondUnit(with: .milli))
    guard Self.validRangeMs.contains(milliseconds) else { return nil }
    return PlatformHeartRateVariability(
      sdnnMs: milliseconds,
      endedAtUtcEpochMilliseconds: Int64((sample.endDate.timeIntervalSince1970 * 1000).rounded())
    )
  }

  private static var unavailable: PigeonError {
    PigeonError(code: "health_unavailable", message: "Apple Health is not available.", details: nil)
  }
}
