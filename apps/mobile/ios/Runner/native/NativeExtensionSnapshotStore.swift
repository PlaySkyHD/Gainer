import Foundation
import WidgetKit

final class NativeExtensionSnapshotStore {
  private let defaultsProvider: (String) -> UserDefaults?
  private let reloadTimelines: () -> Void

  init(
    defaultsProvider: @escaping (String) -> UserDefaults? = UserDefaults.init(suiteName:),
    reloadTimelines: @escaping () -> Void = { WidgetCenter.shared.reloadAllTimelines() }
  ) {
    self.defaultsProvider = defaultsProvider
    self.reloadTimelines = reloadTimelines
  }

  func publish(_ snapshot: GainerNeutralExtensionSnapshot) throws {
    guard let defaults = defaultsProvider(GainerNeutralExtensionSnapshot.appGroupIdentifier) else {
      throw NativeExtensionSnapshotError.appGroupUnavailable
    }

    guard snapshot.generation > minimumGeneration(in: defaults) else {
      throw NativeExtensionSnapshotError.staleGeneration
    }

    if let existingData = defaults.data(
      forKey: GainerNeutralExtensionSnapshot.snapshotDefaultsKey
    ),
      let existing = try? JSONDecoder().decode(
        GainerNeutralExtensionSnapshot.self,
        from: existingData
      ),
      snapshot.generation < existing.generation
    {
      throw NativeExtensionSnapshotError.staleGeneration
    }

    defaults.set(try JSONEncoder().encode(snapshot), forKey: GainerNeutralExtensionSnapshot.snapshotDefaultsKey)
    reloadTimelines()
  }

  /// Schreibt den Stand des Widgets „Heute“ unter denselben Regeln wie den neutralen: nur mit
  /// einer Generation über der Sperrgeneration und nicht älter als der vorhandene Stand.
  func publish(_ snapshot: GainerTodaySnapshot) throws {
    guard snapshot.isValid else { throw NativeExtensionSnapshotError.invalidSnapshot }
    guard let defaults = defaultsProvider(GainerNeutralExtensionSnapshot.appGroupIdentifier) else {
      throw NativeExtensionSnapshotError.appGroupUnavailable
    }
    guard snapshot.generation > minimumGeneration(in: defaults),
      snapshot.generation >= todayGeneration(in: defaults)
    else { throw NativeExtensionSnapshotError.staleGeneration }
    defaults.set(try JSONEncoder().encode(snapshot), forKey: GainerTodaySnapshot.defaultsKey)
    reloadTimelines()
  }

  private func minimumGeneration(in defaults: UserDefaults) -> Int {
    defaults.object(
      forKey: GainerNeutralExtensionSnapshot.snapshotMinimumGenerationDefaultsKey
    ) as? Int ?? 0
  }

  private func todayGeneration(in defaults: UserDefaults) -> Int {
    GainerTodaySnapshot.decode(defaults.data(forKey: GainerTodaySnapshot.defaultsKey))?
      .generation ?? 0
  }

  /// Mit `keepPendingRoute` bleibt ein vorgemerkter Einstieg für die nächste Anmeldung erhalten.
  func clear(minimumGeneration: Int, keepPendingRoute: Bool = false) throws {
    guard let defaults = defaultsProvider(GainerNeutralExtensionSnapshot.appGroupIdentifier) else {
      throw NativeExtensionSnapshotError.appGroupUnavailable
    }
    let currentMinimum = self.minimumGeneration(in: defaults)
    let currentSnapshotGeneration = defaults.data(
      forKey: GainerNeutralExtensionSnapshot.snapshotDefaultsKey
    ).flatMap { try? JSONDecoder().decode(GainerNeutralExtensionSnapshot.self, from: $0) }
      .map(\.generation) ?? 0
    guard minimumGeneration
      > max(currentMinimum, currentSnapshotGeneration, todayGeneration(in: defaults))
    else {
      throw NativeExtensionSnapshotError.staleGeneration
    }

    // Persist the tombstone before deleting the snapshots. Late Flutter calls
    // from the logged-out account can no longer republish their generation.
    defaults.set(
      minimumGeneration,
      forKey: GainerNeutralExtensionSnapshot.snapshotMinimumGenerationDefaultsKey
    )
    defaults.removeObject(forKey: GainerNeutralExtensionSnapshot.snapshotDefaultsKey)
    defaults.removeObject(forKey: GainerTodaySnapshot.defaultsKey)
    if !keepPendingRoute {
      defaults.removeObject(forKey: GainerNeutralExtensionSnapshot.pendingRouteDefaultsKey)
    }
    reloadTimelines()
  }

  func recordRoute(_ route: GainerPendingRoute) throws {
    guard let defaults = defaultsProvider(GainerNeutralExtensionSnapshot.appGroupIdentifier) else {
      throw NativeExtensionSnapshotError.appGroupUnavailable
    }
    defaults.set(try JSONEncoder().encode(route), forKey: GainerNeutralExtensionSnapshot.pendingRouteDefaultsKey)
  }

  func consumePendingRoute(now: Date = Date()) throws -> GainerPendingRoute? {
    defer { try? clearPendingRoute() }
    return try readPendingRoute(now: now)
  }

  func readPendingRoute(now: Date = Date()) throws -> GainerPendingRoute? {
    guard let defaults = defaultsProvider(GainerNeutralExtensionSnapshot.appGroupIdentifier) else {
      throw NativeExtensionSnapshotError.appGroupUnavailable
    }
    guard let data = defaults.data(forKey: GainerNeutralExtensionSnapshot.pendingRouteDefaultsKey),
      let route = try? JSONDecoder().decode(GainerPendingRoute.self, from: data)
    else { return nil }
    let ageMs = Int64(now.timeIntervalSince1970 * 1000) - route.createdAtUtcEpochMilliseconds
    guard ageMs >= 0, ageMs <= 10 * 60 * 1000 else { return nil }
    return route
  }

  func clearPendingRoute() throws {
    guard let defaults = defaultsProvider(GainerNeutralExtensionSnapshot.appGroupIdentifier) else {
      throw NativeExtensionSnapshotError.appGroupUnavailable
    }
    defaults.removeObject(forKey: GainerNeutralExtensionSnapshot.pendingRouteDefaultsKey)
  }

  @discardableResult
  func clearPendingRoute(ifMatching route: GainerPendingRoute) throws -> Bool {
    guard try readPendingRoute() == route else { return false }
    try clearPendingRoute()
    return true
  }
}

enum NativeExtensionSnapshotError: Error, Equatable {
  case appGroupUnavailable
  case staleGeneration
  case invalidSnapshot
  case invalidRoute
}
