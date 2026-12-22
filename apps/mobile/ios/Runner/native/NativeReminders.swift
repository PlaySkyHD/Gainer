import Foundation
import UserNotifications

/// Plant die lokalen Erinnerungen des angemeldeten Kontos. Die Generation trennt
/// Sitzungen: Aufrufe einer beendeten Sitzung ändern nichts mehr. Sie lebt nur im
/// Prozess, denn verspätete Aufrufe gibt es nur innerhalb eines Prozesses.
@MainActor
final class NativeReminders {
  nonisolated static let identifierPrefix = "com.gainer.mobile.reminder."
  nonisolated static let destinationKey = "destination"

  private let notificationCenter: LocalNotificationCenter
  private let calendar: () -> Calendar
  private var generation: Int64 = 0
  private var lastOperation: Task<Void, Never>?

  init(
    notificationCenter: LocalNotificationCenter = UNUserNotificationCenter.current(),
    calendar: @escaping () -> Calendar = { Calendar.current }
  ) {
    self.notificationCenter = notificationCenter
    self.calendar = calendar
  }

  func permission() async -> PlatformNotificationPermission {
    Self.permission(for: await notificationCenter.notificationSettings().authorizationStatus)
  }

  nonisolated static func permission(for status: UNAuthorizationStatus) -> PlatformNotificationPermission {
    switch status {
    case .authorized, .provisional, .ephemeral: return .authorized
    case .notDetermined: return .notDetermined
    case .denied: return .denied
    @unknown default: return .denied
    }
  }

  func beginSession() -> Int64 {
    generation += 1
    return generation
  }

  /// Ersetzt alle eigenen Erinnerungen. Zugestellte bleiben nur stehen, wenn
  /// `keepDelivered` sie nennt.
  func replaceAll(generation: Int64, reminders: [PlatformReminder], keepDelivered: [String]) async throws {
    try await serialized {
      guard generation == self.generation else { return }
      let planned = Set(reminders.map { Self.identifierPrefix + $0.id })
      let kept = Set(keepDelivered.map { Self.identifierPrefix + $0 })
      await self.removePending(except: planned)
      guard generation == self.generation else { return }
      await self.removeDelivered(except: kept)
      for reminder in reminders {
        // Endet die Sitzung währenddessen, räumt das wartende `clearAll` auch
        // den letzten Eintrag weg.
        guard generation == self.generation else { return }
        try await self.notificationCenter.add(self.request(for: reminder))
      }
    }
  }

  /// Beendet die Sitzung und entfernt alle eigenen Erinnerungen. Gilt schon eine
  /// neuere Sitzung, bleibt deren Planung unberührt.
  func clearAll(generation: Int64) async throws {
    guard generation == self.generation else { return }
    self.generation += 1
    try await serialized {
      await self.removePending(except: [])
      await self.removeDelivered(except: [])
    }
  }

  /// Ein Schritt beginnt erst nach dem vorigen; sonst löschte ein alter Lauf
  /// gleichnamige Einträge des neuen Kontos.
  private func serialized(_ operation: @escaping @MainActor () async throws -> Void) async throws {
    let previous = lastOperation
    let current = Task { @MainActor in
      await previous?.value
      try await operation()
    }
    lastOperation = Task { _ = await current.result }
    try await current.value
  }

  private func removePending(except kept: Set<String>) async {
    let pending = await notificationCenter.pendingNotificationRequests()
    let stale = pending.map(\.identifier).filter { Self.isReminder($0) && !kept.contains($0) }
    if !stale.isEmpty { notificationCenter.removePendingNotificationRequests(withIdentifiers: stale) }
  }

  private func removeDelivered(except kept: Set<String>) async {
    let delivered = await notificationCenter.deliveredNotificationIdentifiers()
    let stale = delivered.filter { Self.isReminder($0) && !kept.contains($0) }
    if !stale.isEmpty { notificationCenter.removeDeliveredNotifications(withIdentifiers: stale) }
  }

  private func request(for reminder: PlatformReminder) -> UNNotificationRequest {
    let content = UNMutableNotificationContent()
    content.title = reminder.title
    content.body = reminder.body
    content.sound = .default
    content.userInfo = [Self.destinationKey: reminder.destination]
    let trigger = UNCalendarNotificationTrigger(
      dateMatching: Self.dateComponents(for: reminder, calendar: calendar()),
      repeats: false
    )
    return UNNotificationRequest(
      identifier: Self.identifierPrefix + reminder.id,
      content: content,
      trigger: trigger
    )
  }

  /// Ortszeit ohne Zeitzone, damit 17:00 nach einer Reise 17:00 bleibt. iOS liest
  /// die Werte im Kalender des Geräts; ein anderer als der gregorianische zählt
  /// die Jahre anders, deshalb wird der Tag umgerechnet.
  nonisolated static func dateComponents(for reminder: PlatformReminder, calendar: Calendar) -> DateComponents {
    var components = DateComponents(
      year: Int(reminder.year),
      month: Int(reminder.month),
      day: Int(reminder.day)
    )
    if calendar.identifier != .gregorian {
      var gregorian = Calendar(identifier: .gregorian)
      gregorian.timeZone = calendar.timeZone
      components.hour = 12
      if let noon = gregorian.date(from: components) {
        components = calendar.dateComponents([.era, .year, .month, .day], from: noon)
      }
    }
    components.hour = Int(reminder.hour)
    components.minute = Int(reminder.minute)
    return components
  }

  nonisolated static func isReminder(_ identifier: String) -> Bool {
    identifier.hasPrefix(identifierPrefix)
  }

  /// Ziel einer angetippten Erinnerung; nil für andere Benachrichtigungen und
  /// unbekannte Ziele.
  nonisolated static func route(
    forIdentifier identifier: String,
    userInfo: [AnyHashable: Any],
    now: Date = Date()
  ) -> GainerPendingRoute? {
    guard isReminder(identifier), let destination = userInfo[destinationKey] as? String else { return nil }
    return GainerPendingRoute(
      destination: destination,
      source: "notification",
      createdAtUtcEpochMilliseconds: Int64(now.timeIntervalSince1970 * 1000)
    )
  }
}
