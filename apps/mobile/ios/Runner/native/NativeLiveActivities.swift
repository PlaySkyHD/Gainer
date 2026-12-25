import ActivityKit
import Foundation

@available(iOS 17.0, *)
@MainActor
final class NativeLiveActivities {
  private typealias Activity = ActivityKit.Activity<GainerWorkoutActivityAttributes>
  private typealias State = GainerWorkoutActivityAttributes.ContentState

  /// Zuletzt geschriebener Stand je Training. `Activity.content` kann einem gerade gesendeten
  /// Update nachlaufen; zwei schnelle Tipps auf „+“ zählten sonst einmal.
  private static var shown: [String: State] = [:]

  private static let maximumRestSeconds = 30 * 60
  private static let maximumValidity: TimeInterval = 24 * 60 * 60
  /// Gültigkeit nach einer Anpassung auf der Karte, wenn die bisherige abgelaufen ist; wie
  /// `_trainingValidity` in Dart.
  private static let trainingValidity: TimeInterval = 8 * 60 * 60

  private let now: () -> Date

  /// Ob der Nutzer Live Activities für Gainer in den Einstellungen erlaubt.
  var isEnabled: Bool {
    ActivityAuthorizationInfo().areActivitiesEnabled
  }

  init(now: @escaping () -> Date = Date.init) {
    self.now = now
  }

  /// Startet die Activity des Trainings oder aktualisiert sie. Activities anderer
  /// Trainings oder Konten werden vorher beendet, damit höchstens eine übrig bleibt.
  func start(_ request: PlatformLiveActivityState) async throws -> Bool {
    guard ActivityAuthorizationInfo().areActivitiesEnabled,
      let attributes = Self.makeAttributes(sessionId: request.sessionId),
      let content = Self.makeContent(request, now: now())
    else { return false }

    await endActivities { $0.attributes.sessionId != attributes.sessionId }

    if let activity = Self.activity(sessionId: attributes.sessionId) {
      await Self.publish(content, to: activity)
      return true
    }

    _ = try Activity.request(attributes: attributes, content: content, pushType: nil)
    Self.shown[attributes.sessionId] = content.state
    return true
  }

  func update(_ request: PlatformLiveActivityState) async throws -> Bool {
    guard let attributes = Self.makeAttributes(sessionId: request.sessionId),
      let content = Self.makeContent(request, now: now()),
      let activity = Self.activity(sessionId: attributes.sessionId)
    else { return false }

    await Self.publish(content, to: activity)
    return true
  }

  // MARK: - Bedienzeile (#1188)

  /// Werte für „Satz erledigt“; nil, wenn die Karte diesen Satz nicht (mehr) anbietet.
  func shownValues(sessionId: String, setId: String) -> GainerWatchSetValues? {
    guard let activity = Self.activity(sessionId: sessionId) else { return nil }
    return Self.openEntry(in: Self.state(of: activity), setId: setId)?.values
  }

  /// „−“ und „+“: ändert nur den gezeigten Stand, auch wenn Dart nicht läuft.
  func adjust(sessionId: String, setId: String, field: GainerLiveSetEntry.Field, up: Bool) async {
    let instant = now()
    guard let activity = Self.activity(sessionId: sessionId) else { return }
    var state = Self.state(of: activity)
    guard var entry = Self.openEntry(in: state, setId: setId),
      entry.step(field, up: up, at: instant)
    else { return }
    state.detail?.entry = entry
    await rewrite(state, of: activity, at: instant)
  }

  /// Zeigt statt der Bedienzeile, dass die App den Satz nicht bestätigt hat. Zeigt die Karte
  /// inzwischen einen anderen Satz, hat Dart ihn doch gespeichert.
  func markUnconfirmed(sessionId: String, setId: String) async {
    guard let activity = Self.activity(sessionId: sessionId) else { return }
    var state = Self.state(of: activity)
    guard Self.openEntry(in: state, setId: setId) != nil else { return }
    state.detail?.unconfirmed = true
    await rewrite(state, of: activity, at: now())
  }

  private static func openEntry(in state: State, setId: String) -> GainerLiveSetEntry? {
    guard let detail = state.detail, detail.unconfirmed != true, let entry = detail.entry,
      entry.setId == setId
    else { return nil }
    return entry
  }

  private static func state(of activity: Activity) -> State {
    shown[activity.attributes.sessionId] ?? activity.content.state
  }

  /// Schreibt den gezeigten Stand ohne Dart neu.
  private func rewrite(_ state: State, of activity: Activity, at instant: Date) async {
    let next = state.expiringRest(at: instant)
    let staleDate = activity.content.staleDate.flatMap { $0 > instant ? $0 : nil }
    Self.shown[activity.attributes.sessionId] = next
    await activity.update(
      ActivityContent(
        state: next, staleDate: staleDate ?? instant.addingTimeInterval(Self.trainingValidity)))
  }

  /// Neuer Stand aus Dart; eine jüngere Anpassung auf der Karte bleibt erhalten.
  private static func publish(_ content: ActivityContent<State>, to activity: Activity) async {
    let next = content.state.adoptingEntry(of: state(of: activity))
    shown[activity.attributes.sessionId] = next
    await activity.update(ActivityContent(state: next, staleDate: content.staleDate))
  }

  func end(sessionId: String) async {
    guard let attributes = Self.makeAttributes(sessionId: sessionId) else { return }
    await endActivities { $0.attributes.sessionId == attributes.sessionId }
  }

  func endAll() async {
    await endActivities { _ in true }
  }

  /// Beendet Activities, deren Gültigkeit abgelaufen ist, etwa nach einem Prozessende.
  func reconcileStaleActivities() async {
    let instant = now()
    await endActivities { activity in
      guard let staleDate = activity.content.staleDate else { return false }
      return staleDate <= instant
    }
  }

  private func endActivities(where shouldEnd: (Activity) -> Bool) async {
    for activity in Activity.activities where shouldEnd(activity) {
      Self.shown[activity.attributes.sessionId] = nil
      await activity.end(nil, dismissalPolicy: .immediate)
    }
  }

  private static func activity(sessionId: String) -> Activity? {
    Activity.activities.first { $0.attributes.sessionId == sessionId }
  }

  private static func makeAttributes(sessionId: String) -> GainerWorkoutActivityAttributes? {
    guard UUID(uuidString: sessionId) != nil else { return nil }
    return GainerWorkoutActivityAttributes(sessionId: sessionId.lowercased())
  }

  private static func makeEntry(_ detail: PlatformLiveActivityDetail) -> GainerLiveSetEntry? {
    guard let setId = detail.setId, NativeWatchConnectivity.isPlausibleId(setId),
      let input = detail.setInput.flatMap(NativeWatchConnectivity.setInput(from:))
    else { return nil }
    return GainerLiveSetEntry(setId: setId, input: input)
  }

  /// Prüft den Zustand aus dem Dart-Aufruf. Ungültige Werte liefern nil, damit
  /// die Anzeige nie aus unplausiblen Zeiten entsteht.
  private static func makeContent(
    _ request: PlatformLiveActivityState,
    now: Date
  ) -> ActivityContent<GainerWorkoutActivityAttributes.ContentState>? {
    let horizon = now.addingTimeInterval(maximumValidity)
    let startedAt = Date(timeIntervalSince1970: Double(request.startedAtUtcEpochMilliseconds) / 1000)
    let staleAt = Date(timeIntervalSince1970: Double(request.staleAtUtcEpochMilliseconds) / 1000)
    guard request.startedAtUtcEpochMilliseconds > 0,
      startedAt <= now.addingTimeInterval(300),
      staleAt > now,
      staleAt > startedAt,
      staleAt <= horizon
    else { return nil }

    let timerTargetAt = request.timerTargetAtUtcEpochMilliseconds.map {
      Date(timeIntervalSince1970: Double($0) / 1000)
    }
    let pausedRemaining = request.pausedRemainingSeconds.map { Int($0) }
    let targetIsValid = timerTargetAt.map { $0 > now && $0 <= horizon } ?? false
    let remainingIsValid = pausedRemaining.map { (0...maximumRestSeconds).contains($0) } ?? false
    let restDuration = request.restDurationSeconds.map { Int($0) }
    let restDurationIsValid = restDuration.map { (1...maximumRestSeconds).contains($0) } ?? true

    let phaseIsValid: Bool
    switch request.timerPhase {
    case "running":
      phaseIsValid = targetIsValid && pausedRemaining == nil
    case "paused":
      phaseIsValid = timerTargetAt == nil && remainingIsValid
    case "ready", "expired":
      phaseIsValid = timerTargetAt == nil && pausedRemaining == nil
    default:
      phaseIsValid = false
    }
    guard phaseIsValid, restDurationIsValid, request.expired == (request.timerPhase == "expired")
    else { return nil }

    let detail = request.detail.map {
      GainerWorkoutActivityAttributes.ContentState.Detail(
        title: $0.title,
        exerciseName: $0.exerciseName,
        setIndex: Int($0.setIndex),
        setCount: Int($0.setCount),
        exerciseIndex: $0.exerciseIndex.map { Int($0) },
        exerciseCount: $0.exerciseCount.map { Int($0) },
        targetText: $0.targetText,
        entry: makeEntry($0),
        allSetsDone: $0.allSetsDone
      )
    }
    let state = GainerWorkoutActivityAttributes.ContentState(
      startedAt: startedAt,
      timerPhase: request.timerPhase,
      timerTargetAt: timerTargetAt,
      pausedRemainingSeconds: pausedRemaining,
      restDurationSeconds: restDuration,
      expired: request.expired,
      detail: detail
    )
    return ActivityContent(state: state, staleDate: staleAt)
  }
}
