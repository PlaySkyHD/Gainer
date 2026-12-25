import Accessibility
import SwiftUI

/// Eine eigene Aufzeichnung der Uhr (#845) hat Vorrang; sonst spiegelt die Uhr die laufende
/// iPhone-Einheit, und im Leerlauf bietet sie den Start draußen an. Was sie je iPhone-Zustand
/// zeigt, entscheidet `GainerWatchScreen`; die Views hier zeichnen nur.
struct WatchRootView: View {
  @ObservedObject var link: WatchPhoneLink
  @ObservedObject var workout: WatchWorkoutManager
  @ObservedObject var recorder: WatchOutdoorRecorder
  /// Neu gesetzt am Ende einer Pause, damit die Anzeige ohne neuen Zustand umschaltet.
  @State private var tick = Date()
  @Environment(\.scenePhase) private var scenePhase

  var body: some View {
    content
      .onChange(of: scenePhase) { _, phase in
        // Rückkehr in die App: noch nicht übertragene Einheiten erneut senden.
        if phase == .active { link.sendPendingRecordings() }
      }
  }

  @ViewBuilder
  private var content: some View {
    if recorder.phase != .idle {
      WatchRecordingRootView(recorder: recorder)
    } else if let screen = GainerWatchScreen.make(
      state: link.state, phoneReachable: link.isReachable, workoutRunning: workout.isRunning,
      heartRate: workout.heartRate, now: max(tick, Date()), setDraft: link.setDraft)
    {
      WatchSessionView(
        screen: screen, busy: link.pendingCommand != nil,
        input: WatchSetEntryInput(
          turn: { link.turn($0, crown: $1) }, step: { link.step($0, by: $1) })
      ) { link.perform($0) }
      .task(id: screen.refreshAt) { await refresh(at: screen.refreshAt) }
    } else if workout.isRunning {
      ScrollView {
        VStack(alignment: .leading, spacing: 8) {
          WatchIdleView(close: { workout.finish() })
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      }
    } else {
      WatchStartView(recorder: recorder)
    }
  }

  private func refresh(at date: Date?) async {
    guard let date else { return }
    let seconds = date.timeIntervalSinceNow + 0.05
    if seconds > 0 { try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000)) }
    if !Task.isCancelled { tick = Date() }
  }
}

private enum WatchPage: Hashable {
  case controls
  case main
}

/// Hauptseite rechts (Start) und, falls es seltene Aktionen gibt, Steuerseite links. Neue
/// Einheit, neuer Zustandstyp und jede Aktion der Steuerseite führen zurück zur Hauptseite.
struct WatchSessionView: View {
  let screen: GainerWatchScreen
  /// Ein Befehl ist unterwegs; Knöpfe für das iPhone bleiben bis zur Antwort gesperrt.
  let busy: Bool
  let input: WatchSetEntryInput
  let perform: (GainerWatchScreen.Action) -> Void
  @State private var page = WatchPage.main
  @Environment(\.isLuminanceReduced) private var isLuminanceReduced

  var body: some View {
    NavigationStack {
      pages.navigationTitle(screen.title)
    }
    .onChange(of: screen.id) { page = .main }
  }

  @ViewBuilder
  private var pages: some View {
    if screen.controls.isEmpty {
      WatchMainPage(screen: screen, busy: busy, input: input, perform: perform)
    } else {
      TabView(selection: $page) {
        WatchControlPage(screen: screen, busy: busy) { action in
          page = .main
          perform(action)
        }
        .tag(WatchPage.controls)
        WatchMainPage(screen: screen, busy: busy, input: input, perform: perform)
          .tag(WatchPage.main)
      }
      .tabViewStyle(.page(indexDisplayMode: isLuminanceReduced ? .never : .automatic))
    }
  }
}

/// Groß die Hauptinfo, höchstens eine Hauptaktion (in der Pause dazu ±15 s) und unten die
/// Fußzeile. In Bedienungshilfen-Größen scrollt die Seite, damit nichts abgeschnitten wird.
struct WatchMainPage: View {
  let screen: GainerWatchScreen
  let busy: Bool
  let input: WatchSetEntryInput
  let perform: (GainerWatchScreen.Action) -> Void
  @Environment(\.isLuminanceReduced) private var isLuminanceReduced
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    if dynamicTypeSize.isAccessibilitySize {
      ScrollView { content(fill: false) }
    } else {
      content(fill: true)
    }
  }

  private func content(fill: Bool) -> some View {
    VStack(spacing: 6) {
      if let subtitle = screen.subtitle {
        Text(subtitle).font(.headline).lineLimit(1).minimumScaleFactor(0.7)
      }
      WatchMainContent(main: screen.main, input: input)
      // Abgedunkelt keine Knöpfe.
      if !isLuminanceReduced { actions }
      if fill { Spacer(minLength: 0) }
      if let footer = screen.footer { WatchFooter(footer: footer) }
    }
    .frame(maxWidth: .infinity, maxHeight: fill ? .infinity : nil, alignment: .top)
  }

  @ViewBuilder
  private var actions: some View {
    if !screen.adjustments.isEmpty {
      HStack(spacing: 6) {
        ForEach(screen.adjustments, id: \.title) { control in
          WatchControlButton(control: control, busy: busy, perform: perform)
        }
      }
    }
    if let primary = screen.primary {
      WatchControlButton(control: primary, busy: busy, prominent: true, perform: perform)
    }
  }
}

/// Seltene Aktionen wie Beenden, Pause und „Pause beenden“, mit Hinweis darunter.
struct WatchControlPage: View {
  let screen: GainerWatchScreen
  let busy: Bool
  let perform: (GainerWatchScreen.Action) -> Void
  @Environment(\.isLuminanceReduced) private var isLuminanceReduced

  var body: some View {
    ScrollView {
      VStack(spacing: 8) {
        if !isLuminanceReduced {
          ForEach(screen.controls, id: \.title) { control in
            WatchControlButton(control: control, busy: busy, perform: perform)
          }
        }
        if let note = screen.controlsNote {
          Text(note)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
        }
      }
    }
  }
}

struct WatchControlButton: View {
  let control: GainerWatchScreen.Control
  let busy: Bool
  var prominent = false
  let perform: (GainerWatchScreen.Action) -> Void

  var body: some View {
    if prominent {
      button.buttonStyle(.borderedProminent)
    } else {
      button.buttonStyle(.bordered)
    }
  }

  private var button: some View {
    Button(role: control.isDestructive ? .destructive : nil) {
      perform(control.action)
    } label: {
      if let symbol = control.systemImage {
        Label(control.title, systemImage: symbol)
      } else {
        Text(control.title)
      }
    }
    .disabled(!control.isEnabled || (busy && control.action.needsPhone))
    .accessibilityLabel(control.accessibilityLabel ?? control.title)
  }
}

/// Hauptinfo je Zustand in SF Rounded mit festen Ziffernbreiten.
struct WatchMainContent: View {
  let main: GainerWatchScreen.Main
  let input: WatchSetEntryInput
  @Environment(\.isLuminanceReduced) private var isLuminanceReduced
  @ScaledMetric(relativeTo: .largeTitle) private var valueSize: CGFloat = 40

  var body: some View {
    switch main {
    case .set(let dots, let position, let caption, let value, let hint):
      VStack(spacing: 2) {
        if dots != nil || position != nil { WatchSetDotsRow(dots: dots, position: position) }
        if let caption { Text(caption).font(.footnote).foregroundStyle(.secondary) }
        bigValue(Text(value))
        if let hint { secondaryLine(hint) }
      }
    case .setEntry(let dots, let position, let entry):
      VStack(spacing: 2) {
        if dots != nil || position != nil { WatchSetDotsRow(dots: dots, position: position) }
        WatchSetEntryView(entry: entry, input: input)
      }
    case .rest(let endsAt, let remaining, let nextLabel, let nextDetail):
      VStack(spacing: 2) {
        if let endsAt {
          bigValue(Text(timerInterval: min(Date(), endsAt)...endsAt, countsDown: true))
        } else if let remaining {
          HStack(spacing: 4) {
            Image(systemName: "pause.fill").accessibilityHidden(true)
            Text("Angehalten")
          }
          .font(.footnote)
          .foregroundStyle(.secondary)
          bigValue(Text(WatchFormat.duration(remaining)))
            .foregroundStyle(.secondary)
            .accessibilityLabel("Pause angehalten, \(WatchFormat.duration(remaining))")
        }
        VStack(spacing: 0) {
          Text(nextLabel).font(.footnote).foregroundStyle(.secondary)
          if let nextDetail {
            Text(nextDetail).font(.headline).lineLimit(2).multilineTextAlignment(.center)
          }
        }
        .accessibilityElement(children: .combine)
      }
    case .allSetsDone(let since):
      VStack(spacing: 2) {
        Text("Alle Sätze erledigt")
          .font(.system(.title3, design: .rounded, weight: .semibold))
          .multilineTextAlignment(.center)
        if let since {
          Text(timerInterval: since...Date.distantFuture, countsDown: false)
            .font(.system(.body, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(.secondary)
        }
      }
    case .noExercise:
      VStack(spacing: 2) {
        Text("Noch keine Übung").font(.system(.title3, design: .rounded, weight: .semibold))
        secondaryLine("Übung am iPhone hinzufügen")
      }
    case .cardio(let since, let pausedSeconds, let band):
      VStack(spacing: 4) {
        if let pausedSeconds {
          // Pausiert: Die Dauer steht, das Wort macht den Zustand ohne Farbe erkennbar.
          HStack(spacing: 4) {
            Image(systemName: "pause.fill").accessibilityHidden(true)
            Text("Pausiert")
          }
          .font(.footnote)
          .foregroundStyle(.secondary)
          bigValue(Text(WatchFormat.elapsed(pausedSeconds)))
            .foregroundStyle(.secondary)
            .accessibilityLabel("Dauer \(WatchFormat.elapsed(pausedSeconds)), pausiert")
        } else if let since {
          bigValue(Text(timerInterval: since...Date.distantFuture, countsDown: false))
        }
        WatchZoneBandView(band: band)
      }
    case .heartRate(let bpm, let detail, let countdownTo):
      VStack(spacing: 2) {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
          Image(systemName: "heart.fill")
            .foregroundStyle(isLuminanceReduced ? Color.secondary : Color.red)
          bigValue(Text(bpm.map { "\($0)" } ?? "–"))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(bpm.map { "Puls \($0) Schläge pro Minute" } ?? "Kein Puls")
        if let detail {
          if let countdownTo {
            let remaining = Text(
              timerInterval: min(Date(), countdownTo)...countdownTo, countsDown: true)
            Text("\(detail) · noch \(remaining)")
              .font(.footnote)
              .monospacedDigit()
              .foregroundStyle(.secondary)
          } else {
            secondaryLine(detail)
          }
        }
      }
    }
  }

  /// Hauptwert: groß, nie abgeschnitten (bis 0,7 verkleinert), abgedunkelt gedimmt.
  private func bigValue(_ text: Text) -> some View {
    text
      .font(.system(size: valueSize, weight: .semibold, design: .rounded))
      .monospacedDigit()
      .lineLimit(1)
      .minimumScaleFactor(0.7)
      .opacity(isLuminanceReduced ? 0.6 : 1)
  }

  private func secondaryLine(_ text: String) -> some View {
    Text(text)
      .font(.footnote)
      .foregroundStyle(.secondary)
      .multilineTextAlignment(.center)
  }
}

/// Verbindet die Wertfelder mit dem Entwurf in `WatchPhoneLink` (#832).
struct WatchSetEntryInput {
  /// Rohwert der Krone auf einem Feld.
  let turn: @MainActor (GainerWatchSetDraft.Field, Double) -> GainerWatchSetDraft.Turn
  /// Eine Stufe nach oben (+1) oder unten (−1) für VoiceOver.
  let step: @MainActor (GainerWatchSetDraft.Field, Int) -> GainerWatchSetDraft.Turn
}

/// Wertfelder der Kronen-Eingabe (#832): darüber „zuletzt …“ bzw. 2 s der Grenzhinweis,
/// darunter „Kg“ und das Maß („Wdh.“, „Sek.“ oder „Meter“) nebeneinander, in Bedienungshilfen-Größen untereinander. Die Krone
/// liegt auf dem grün umrandeten Feld, Antippen wechselt es. In Bedienungshilfen-Größen hat
/// zu Beginn kein Feld die Krone (sie scrollt); erneutes Antippen gibt sie dem Scrollen zurück.
/// Abgedunkelt ändert die Krone nichts und die Umrandung fehlt.
struct WatchSetEntryView: View {
  let entry: GainerWatchScreen.SetEntry
  let input: WatchSetEntryInput
  @FocusState private var focus: GainerWatchSetDraft.Field?
  /// Wer die Krone hat; `focus` folgt diesem Wert.
  @State private var crownFocus = GainerWatchSetDraft.CrownFocus(initial: nil, stacked: false)
  /// Rohwert der Krone je Feld; ohne Eintrag der Startwert des Feldes.
  @State private var crown: [GainerWatchSetDraft.Field: Double] = [:]
  @Environment(\.isLuminanceReduced) private var isLuminanceReduced
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @ScaledMetric(relativeTo: .title2) private var valueSize: CGFloat = 28

  private static let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)

  var body: some View {
    let stacked = dynamicTypeSize.isAccessibilitySize
    let layout = stacked ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 6))
    VStack(spacing: 4) {
      Text(entry.line)
        .font(.footnote)
        .foregroundStyle(entry.lineIsHint ? Color.primary : Color.secondary)
        .multilineTextAlignment(.center)
      layout {
        ForEach(entry.fields, id: \.field) { field in valueField(field) }
      }
    }
    .task(id: entry.setId) {
      // Fokus erst nach dem Aufbau setzen, sonst übernimmt ihn watchOS nicht. Die Aufgabe
      // läuft bei jedem Erscheinen neu, also auch nach dem Wechsel zurück von der Steuerseite.
      crown = [:]
      startFocus(stacked: stacked)
    }
    .onChange(of: entry.inputId) { crown = [:] }
    .onChange(of: isLuminanceReduced) {
      crown = [:]
      // Nach dem Aufwecken bekommt das Feld die Krone zurück, falls watchOS sie genommen hat.
      if !isLuminanceReduced { focus = crownFocus.field }
    }
    .onChange(of: stacked) { startFocus(stacked: stacked) }
  }

  private func startFocus(stacked: Bool) {
    crownFocus = GainerWatchSetDraft.CrownFocus(initial: entry.initialFocus, stacked: stacked)
    focus = crownFocus.field
  }

  private func valueField(_ field: GainerWatchScreen.ValueField) -> some View {
    let showsFocus = focus == field.field && !isLuminanceReduced
    return VStack(spacing: 0) {
      Text(field.label)
        .font(.footnote)
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
      Text(field.value)
        .font(.system(size: valueSize, weight: .semibold, design: .rounded))
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .opacity(isLuminanceReduced ? 0.6 : 1)
    }
    .frame(maxWidth: .infinity)
    .padding(.vertical, 4)
    .padding(.horizontal, 2)
    .background(Self.shape.fill(Color.gray.opacity(isLuminanceReduced ? 0 : 0.2)))
    .overlay(Self.shape.strokeBorder(Color.green, lineWidth: 2).opacity(showsFocus ? 1 : 0))
    .contentShape(Self.shape)
    .focusable()
    .focused($focus, equals: field.field)
    .focusEffectDisabled()
    .digitalCrownRotation(
      crownBinding(field), from: field.scale.minimum - field.scale.step,
      through: field.scale.maximum + field.scale.step, by: field.scale.step,
      sensitivity: field.field == .weight ? .high : .medium, isContinuous: false,
      isHapticFeedbackEnabled: true
    )
    .onTapGesture { tap(field.field) }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(field.accessibilityLabel)
    .accessibilityValue(field.accessibilityValue)
    .accessibilityAdjustableAction { direction in adjust(field.field, direction) }
  }

  /// Die Krone dreht einen eigenen Rohwert, damit Teildrehungen sich aufsummieren; der
  /// Entwurf entscheidet, wann daraus eine Stufe wird.
  private func crownBinding(_ field: GainerWatchScreen.ValueField) -> Binding<Double> {
    Binding(
      get: { @MainActor in crown[field.field] ?? field.crownStart },
      set: { @MainActor raw in
        guard !isLuminanceReduced else { return }
        crown[field.field] = raw
        apply(input.turn(field.field, raw), to: field.field)
      })
  }

  private func tap(_ field: GainerWatchSetDraft.Field) {
    guard !isLuminanceReduced else { return }
    crownFocus.tap(field, current: focus)
    focus = crownFocus.field
  }

  private func adjust(
    _ field: GainerWatchSetDraft.Field, _ direction: AccessibilityAdjustmentDirection
  ) {
    guard !isLuminanceReduced else { return }
    switch direction {
    case .increment: apply(input.step(field, 1), to: field)
    case .decrement: apply(input.step(field, -1), to: field)
    @unknown default: return
    }
  }

  private func apply(_ turn: GainerWatchSetDraft.Turn, to field: GainerWatchSetDraft.Field) {
    if let reset = turn.resetCrown { crown[field] = reset }
    if let hint = turn.hint { AccessibilityNotification.Announcement(hint).post() }
  }
}

/// Satzpunkte: erledigte gefüllt, der offene umrandet; dazu „Satz 3/4“ bzw. „Aufwärmen“.
struct WatchSetDotsRow: View {
  let dots: GainerWatchScreen.SetDots?
  let position: String?
  @Environment(\.isLuminanceReduced) private var isLuminanceReduced

  /// Mehr Punkte passen nicht in eine Zeile; dann steht nur der Text.
  private static let maxDots = 8

  var body: some View {
    HStack(spacing: 6) {
      if let dots, dots.done.count <= Self.maxDots {
        HStack(spacing: 3) {
          ForEach(Array(dots.done.enumerated()), id: \.offset) { entry in
            dot(done: entry.element, current: entry.offset == dots.current)
          }
        }
      }
      if let position {
        Text(position).font(.footnote).foregroundStyle(.secondary)
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(dots?.accessibilityLabel ?? position ?? "")
  }

  @ViewBuilder
  private func dot(done: Bool, current: Bool) -> some View {
    if done {
      Circle()
        .fill(isLuminanceReduced ? Color.gray : Color.green)
        .frame(width: 7, height: 7)
    } else {
      Circle()
        .strokeBorder(current ? Color.primary : Color.gray, lineWidth: current ? 1.5 : 1)
        .frame(width: 7, height: 7)
    }
  }
}

/// Zonenband 1–5: die aktuelle Zone höher und umrandet, daneben ihr Wort und der Puls. Der
/// Hintergrund bleibt schwarz; abgedunkelt steht das Band nur als Kontur.
struct WatchZoneBandView: View {
  let band: GainerWatchScreen.ZoneBand
  @Environment(\.isLuminanceReduced) private var isLuminanceReduced

  var body: some View {
    VStack(spacing: 4) {
      if !band.zones.isEmpty {
        HStack(alignment: .bottom, spacing: 3) {
          ForEach(band.zones, id: \.self) { zone in segment(zone) }
        }
        .frame(height: 14)
      }
      HStack(spacing: 4) {
        if let label = band.label {
          Text(label).font(.headline)
        }
        Spacer(minLength: 4)
        if let bpm = band.heartRate {
          HStack(spacing: 2) {
            Image(systemName: "heart.fill")
              .foregroundStyle(isLuminanceReduced ? Color.secondary : Color.red)
            Text("\(bpm)").monospacedDigit()
          }
          .font(.headline)
        }
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(band.accessibilityLabel)
  }

  @ViewBuilder
  private func segment(_ zone: Int) -> some View {
    let isCurrent = zone == band.current
    let shape = RoundedRectangle(cornerRadius: 3)
    if isLuminanceReduced {
      shape
        .stroke(isCurrent ? Color.primary : Color.gray, lineWidth: isCurrent ? 2 : 1)
        .frame(height: isCurrent ? 14 : 8)
    } else {
      shape
        .fill(Self.color(zone).opacity(isCurrent ? 1 : 0.45))
        .overlay(shape.stroke(Color.primary, lineWidth: isCurrent ? 2 : 0))
        .frame(height: isCurrent ? 14 : 8)
    }
  }

  private static func color(_ zone: Int) -> Color {
    switch zone {
    case 1: return .blue
    case 2: return .green
    case 3: return .yellow
    case 4: return .orange
    default: return .red
    }
  }
}

/// Fußzeile: Puls bzw. Distanz und Energie, als ein VoiceOver-Element.
struct WatchFooter: View {
  let footer: GainerWatchScreen.Footer
  @Environment(\.isLuminanceReduced) private var isLuminanceReduced

  var body: some View {
    HStack(spacing: 4) {
      ForEach(Array(footer.items.enumerated()), id: \.offset) { entry in
        if entry.offset > 0 { Spacer(minLength: 4) }
        item(entry.element)
      }
    }
    .font(.system(.body, design: .rounded))
    .monospacedDigit()
    .opacity(isLuminanceReduced ? 0.6 : 1)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(footer.accessibilityLabel)
  }

  private func item(_ item: GainerWatchScreen.FooterItem) -> some View {
    HStack(spacing: 2) {
      if let symbol = item.systemImage {
        Image(systemName: symbol)
          .foregroundStyle(
            symbol == "heart.fill" && !isLuminanceReduced ? Color.red : Color.secondary)
      }
      Text(item.text)
    }
  }
}

/// Die Workout-Sitzung der Uhr läuft noch, auf dem iPhone aber keine Einheit mehr.
struct WatchIdleView: View {
  let close: @MainActor () -> Void

  var body: some View {
    Text("Keine Einheit auf dem iPhone").font(.headline)
    Button("Schließen") { close() }
  }
}

enum WatchFormat {
  static func duration(_ seconds: Int) -> String {
    let clamped = max(seconds, 0)
    return String(format: "%d:%02d", clamped / 60, clamped % 60)
  }

  /// Wie `Text(timerInterval:)`: „18:20“, ab einer Stunde „1:02:05“.
  static func elapsed(_ seconds: Int) -> String {
    let clamped = max(seconds, 0)
    guard clamped >= 3600 else { return duration(clamped) }
    return String(format: "%d:%02d:%02d", clamped / 3600, (clamped % 3600) / 60, clamped % 60)
  }
}
