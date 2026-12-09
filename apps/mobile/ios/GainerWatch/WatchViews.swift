import SwiftUI

/// Spiegelt die laufende iPhone-Einheit. Die Uhr bietet keinen eigenen Start an.
struct WatchRootView: View {
  @ObservedObject var link: WatchPhoneLink
  @ObservedObject var workout: WatchWorkoutManager

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 8) {
        content
        if !link.isReachable, link.state.kind != .idle {
          Text("iPhone nicht erreichbar")
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
        if link.state.offersLocalClose(
          phoneReachable: link.isReachable, workoutRunning: workout.isRunning)
        {
          Button("Auf der Uhr beenden") { workout.finish() }
          Text("Beendet nur die Pulsmessung der Uhr. Die Einheit auf dem iPhone läuft weiter.")
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }

  @ViewBuilder
  private var content: some View {
    switch link.state.kind {
    case .idle:
      WatchIdleView(isRunning: workout.isRunning, close: { workout.finish() })
    case .cardio:
      WatchCardioView(state: link.state, heartRate: workout.heartRate, link: link)
    case .recovery:
      WatchStatusView(title: "Erholung", detail: "Ruhig bleiben, der Puls wird gemessen.",
        heartRate: workout.heartRate)
    case .measurement:
      WatchStatusView(title: link.state.title ?? "Ruhemessung", detail: "Ruhig sitzen bleiben.",
        heartRate: workout.heartRate)
    case .strength:
      WatchStrengthView(state: link.state, heartRate: workout.heartRate, link: link)
    }
  }
}

struct WatchHeartRateText: View {
  let heartRate: Int?

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 4) {
      Image(systemName: "heart.fill").foregroundStyle(.red)
      Text(heartRate.map { "\($0)" } ?? "–")
        .font(.system(size: 40, weight: .semibold, design: .rounded))
        .monospacedDigit()
      Text("bpm").font(.footnote).foregroundStyle(.secondary)
    }
    .accessibilityElement(children: .combine)
    .accessibilityLabel(heartRate.map { "Puls \($0) Schläge pro Minute" } ?? "Kein Puls")
  }
}

struct WatchIdleView: View {
  let isRunning: Bool
  let close: @MainActor () -> Void

  var body: some View {
    if isRunning {
      Text("Keine Einheit auf dem iPhone").font(.headline)
      Button("Schließen") { close() }
    } else {
      Text("Gainer").font(.headline)
      Text("Starte Cardio, Training oder eine Ruhemessung auf dem iPhone.")
        .font(.footnote)
        .foregroundStyle(.secondary)
    }
  }
}

struct WatchStatusView: View {
  let title: String
  let detail: String
  let heartRate: Int?

  var body: some View {
    Text(title).font(.headline)
    WatchHeartRateText(heartRate: heartRate)
    Text(detail).font(.footnote).foregroundStyle(.secondary)
  }
}

struct WatchCardioView: View {
  let state: GainerWatchState
  let heartRate: Int?
  @ObservedObject var link: WatchPhoneLink

  var body: some View {
    Text(state.title ?? "Cardio").font(.headline)
    WatchHeartRateText(heartRate: heartRate)
    if let heartRate, let zone = state.zone(for: heartRate) {
      Text("Zone \(zone)").font(.title3)
    }
    if let start = state.startedAtMs.map(WatchFormat.date) {
      Text(timerInterval: start...Date.distantFuture, countsDown: false)
        .font(.title3)
        .monospacedDigit()
    }
    Button("Beenden", role: .destructive) { link.end() }
      .disabled(link.pendingCommand != nil || !link.isReachable)
  }
}

struct WatchStrengthView: View {
  let state: GainerWatchState
  let heartRate: Int?
  @ObservedObject var link: WatchPhoneLink

  var body: some View {
    WatchHeartRateText(heartRate: heartRate)
    if let exercise = state.exerciseName {
      Text(exercise).font(.headline).lineLimit(2)
    }
    if let setLabel = state.setLabel {
      Text(setLabel).font(.body)
    }
    if let target = state.targetText {
      Text(target).font(.footnote).foregroundStyle(.secondary)
    }
    rest
    if let setId = state.setId, state.canCompleteSet {
      Button("Satz erledigt") { link.complete(setId: setId) }
        .disabled(link.pendingCommand != nil || !link.isReachable)
    } else if state.setId != nil {
      Text("Werte am iPhone eintragen").font(.footnote).foregroundStyle(.secondary)
    }
    Button("Beenden", role: .destructive) { link.end() }
      .disabled(link.pendingCommand != nil || !link.isReachable)
  }

  @ViewBuilder
  private var rest: some View {
    if let end = state.restEndsAtMs.map(WatchFormat.date), end > Date() {
      HStack {
        Text("Pause")
        Text(timerInterval: Date()...end, countsDown: true).monospacedDigit()
      }
      .font(.title3)
    } else if let remaining = state.restRemainingSeconds {
      Text("Pause angehalten \(WatchFormat.duration(remaining))").font(.footnote)
    }
  }
}

enum WatchFormat {
  static func date(_ milliseconds: Int64) -> Date {
    Date(timeIntervalSince1970: TimeInterval(milliseconds) / 1000)
  }

  static func duration(_ seconds: Int) -> String {
    let clamped = max(seconds, 0)
    return String(format: "%d:%02d", clamped / 60, clamped % 60)
  }
}
