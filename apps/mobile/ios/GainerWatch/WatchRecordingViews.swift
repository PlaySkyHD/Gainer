import SwiftUI

/// Leerlauf (#845): Start draußen, darunter der Hinweis auf das iPhone und wartende Einheiten.
struct WatchStartView: View {
  @ObservedObject var recorder: WatchOutdoorRecorder

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 6) {
        Text("Gainer").font(.headline)
        Text(GainerWatchRecordingText.startHeading)
          .font(.footnote)
          .foregroundStyle(.secondary)
        ForEach(GainerWatchRecordingText.activities) { activity in
          Button {
            recorder.requestStart(activity.activityType)
          } label: {
            Label(activity.title, systemImage: activity.systemImage)
              .frame(maxWidth: .infinity, alignment: .leading)
          }
          .buttonStyle(.bordered)
        }
        Text(GainerWatchRecordingText.startHint)
          .font(.footnote)
          .foregroundStyle(.secondary)
        if let waiting = GainerWatchRecordingText.waiting(recorder.pendingIds.count) {
          Label(waiting, systemImage: "clock")
            .font(.footnote)
            .foregroundStyle(.yellow)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}

/// Eigene Aufzeichnung der Uhr je Phase.
struct WatchRecordingRootView: View {
  @ObservedObject var recorder: WatchOutdoorRecorder

  var body: some View {
    switch recorder.phase {
    case .idle:
      WatchStartView(recorder: recorder)
    case .locationOff:
      WatchLocationOffView(recorder: recorder)
    case .recording:
      if let recording = recorder.recording {
        WatchRecordingSessionView(recorder: recorder, recording: recording)
      }
    case .shortQuestion:
      WatchShortRecordingView(recorder: recorder)
    case .ended(let id):
      if let recording = recorder.recording {
        WatchRecordingEndedView(
          recorder: recorder, recording: recording,
          handedOver: !recorder.pendingIds.contains(id))
      }
    }
  }
}

struct WatchLocationOffView: View {
  @ObservedObject var recorder: WatchOutdoorRecorder

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 8) {
          Text(GainerWatchRecordingText.locationOffText).font(.body)
          Text(GainerWatchRecordingText.locationOffHint)
            .font(.footnote)
            .foregroundStyle(.secondary)
          Button(GainerWatchRecordingText.startWithoutTrack) { recorder.startWithoutTrack() }
            .buttonStyle(.bordered)
        }
      }
      .navigationTitle(GainerWatchRecordingText.locationOffTitle)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Abbrechen") { recorder.cancelLocationOff() }
        }
      }
    }
  }
}

private enum WatchRecordingPage: Hashable {
  case controls
  case main
}

/// Hauptseite rechts, Steuerseite links wie bei Cardio vom iPhone. Jede Aktion der Steuerseite
/// führt zurück zur Hauptseite.
struct WatchRecordingSessionView: View {
  @ObservedObject var recorder: WatchOutdoorRecorder
  let recording: GainerWatchRecording
  @State private var page = WatchRecordingPage.main
  @Environment(\.isLuminanceReduced) private var isLuminanceReduced

  var body: some View {
    NavigationStack {
      TabView(selection: $page) {
        controls.tag(WatchRecordingPage.controls)
        TimelineView(.periodic(from: .now, by: 1)) { context in
          WatchRecordingMainPage(
            screen: GainerWatchRecordingScreen.make(
              recording: recording, heartRate: recorder.heartRate, now: context.date),
            resume: { recorder.resume() })
        }
        .tag(WatchRecordingPage.main)
      }
      .tabViewStyle(.page(indexDisplayMode: isLuminanceReduced ? .never : .automatic))
      .navigationTitle(GainerWatchRecordingText.title(recording.activityType))
    }
  }

  private var controls: some View {
    ScrollView {
      VStack(spacing: 8) {
        if !isLuminanceReduced {
          if recording.isPaused {
            Button {
              page = .main
              recorder.resume()
            } label: {
              Label("Fortsetzen", systemImage: "play.fill")
            }
            .buttonStyle(.bordered)
          } else if recording.canPause {
            Button {
              page = .main
              recorder.pause()
            } label: {
              Label("Pause", systemImage: "pause.fill")
            }
            .buttonStyle(.bordered)
          }
          Button(role: .destructive) {
            page = .main
            recorder.end()
          } label: {
            Label("Beenden", systemImage: "xmark")
          }
          .buttonStyle(.bordered)
        }
        Text(GainerWatchScreen.cardioEndNote)
          .font(.footnote)
          .foregroundStyle(.secondary)
          .multilineTextAlignment(.center)
      }
    }
  }
}

/// Groß die Dauer, darunter Distanz und Tempo, Ø, unten Puls und kcal; oben der GPS-Zustand.
struct WatchRecordingMainPage: View {
  let screen: GainerWatchRecordingScreen
  let resume: () -> Void
  @Environment(\.isLuminanceReduced) private var isLuminanceReduced
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @ScaledMetric(relativeTo: .largeTitle) private var valueSize: CGFloat = 40

  var body: some View {
    if dynamicTypeSize.isAccessibilitySize {
      ScrollView { content(fill: false) }
    } else {
      content(fill: true)
    }
  }

  private func content(fill: Bool) -> some View {
    VStack(spacing: 4) {
      values
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(screen.accessibilityLabel)
      if screen.isPaused, !isLuminanceReduced {
        Button(action: resume) { Label("Fortsetzen", systemImage: "play.fill") }
          .buttonStyle(.borderedProminent)
      }
      if fill { Spacer(minLength: 0) }
      WatchFooter(footer: screen.footer)
    }
    .frame(maxWidth: .infinity, maxHeight: fill ? .infinity : nil, alignment: .top)
  }

  private var values: some View {
    VStack(spacing: 4) {
      HStack(spacing: 4) {
        if screen.isPaused {
          Image(systemName: "pause.fill")
          Text("Pausiert")
        }
        Spacer(minLength: 0)
        if let gps = screen.gps { WatchGpsLabel(level: gps) }
      }
      .font(.footnote)
      .foregroundStyle(.secondary)
      duration
      fields
      Text(screen.averageText)
        .font(.footnote)
        .monospacedDigit()
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
  }

  @ViewBuilder
  private var duration: some View {
    let text =
      screen.isPaused
      ? Text(GainerWatchRecordingText.elapsed(screen.activeSeconds))
      : Text(timerInterval: screen.timerStart...Date.distantFuture, countsDown: false)
    text
      .font(.system(size: valueSize, weight: .semibold, design: .rounded))
      .monospacedDigit()
      .lineLimit(1)
      .minimumScaleFactor(0.7)
      .opacity(isLuminanceReduced ? 0.6 : 1)
      .frame(maxWidth: .infinity, alignment: .leading)
  }

  @ViewBuilder
  private var fields: some View {
    if dynamicTypeSize.isAccessibilitySize {
      VStack(spacing: 4) {
        field("Distanz", screen.distanceText, unit: screen.distanceText == "–" ? nil : "km")
        field(screen.tempoLabel, screen.tempoText, unit: nil)
      }
    } else {
      HStack(spacing: 6) {
        field("Distanz", screen.distanceText, unit: screen.distanceText == "–" ? nil : "km")
        field(screen.tempoLabel, screen.tempoText, unit: nil)
      }
    }
  }

  private func field(_ label: String, _ value: String, unit: String?) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(label).font(.caption2).foregroundStyle(.secondary)
      HStack(alignment: .firstTextBaseline, spacing: 2) {
        Text(value)
          .font(.system(.title3, design: .rounded, weight: .semibold))
          .monospacedDigit()
          .lineLimit(1)
          .minimumScaleFactor(0.7)
          .foregroundStyle(value == "–" ? Color.secondary : Color.primary)
        if let unit { Text(unit).font(.caption2).foregroundStyle(.secondary) }
      }
    }
    .padding(.horizontal, 6)
    .padding(.vertical, 3)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(
      RoundedRectangle(cornerRadius: 10).fill(isLuminanceReduced ? Color.clear : Color.gray.opacity(0.2)))
  }
}

/// GPS-Zustand mit Punkt; die Farbe ergänzt nur das Wort.
struct WatchGpsLabel: View {
  let level: GainerWatchGpsLevel
  @Environment(\.isLuminanceReduced) private var isLuminanceReduced

  var body: some View {
    HStack(spacing: 3) {
      Circle().fill(color).frame(width: 6, height: 6)
      Text(level.label).lineLimit(1)
    }
    .foregroundStyle(isLuminanceReduced ? Color.secondary : color)
  }

  private var color: Color {
    switch level {
    case .good: return .green
    case .weak: return .yellow
    case .searching: return .gray
    }
  }
}

struct WatchShortRecordingView: View {
  @ObservedObject var recorder: WatchOutdoorRecorder

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(spacing: 8) {
          Text(GainerWatchRecordingText.shortQuestion).frame(maxWidth: .infinity, alignment: .leading)
          Button("Speichern") { recorder.keep() }
            .buttonStyle(.bordered)
          Button("Verwerfen", role: .destructive) { recorder.discard() }
            .buttonStyle(.bordered)
        }
      }
      .navigationTitle(GainerWatchRecordingText.shortTitle)
    }
  }
}

/// Zusammenfassung nach dem Ende: „Gespeichert auf der Uhr“, bis das iPhone bestätigt.
struct WatchRecordingEndedView: View {
  @ObservedObject var recorder: WatchOutdoorRecorder
  let recording: GainerWatchRecording
  let handedOver: Bool
  @ScaledMetric(relativeTo: .largeTitle) private var valueSize: CGFloat = 40

  var body: some View {
    let screen = GainerWatchRecordingScreen.make(
      recording: recording, heartRate: nil, now: Date())
    let summary = screen.summaryValue
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 4) {
          Text(handedOver ? GainerWatchRecordingText.handedOver : GainerWatchRecordingText.savedOnWatch)
            .font(.footnote)
            .foregroundStyle(.secondary)
          HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(summary.value)
              .font(.system(size: valueSize, weight: .semibold, design: .rounded))
              .monospacedDigit()
              .lineLimit(1)
              .minimumScaleFactor(0.7)
            if let unit = summary.unit { Text(unit).foregroundStyle(.secondary) }
          }
          .accessibilityElement(children: .combine)
          if !screen.summaryLine.isEmpty {
            Text(screen.summaryLine).font(.footnote).monospacedDigit()
          }
          Text(handedOver ? GainerWatchRecordingText.handedOverHint : GainerWatchRecordingText.waitingHint)
            .font(.footnote)
            .foregroundStyle(handedOver ? Color.secondary : Color.yellow)
          Button("Fertig") { recorder.close() }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      .navigationTitle(screen.title)
    }
  }
}
