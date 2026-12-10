# Proposal

## Why

Auf der Apple Watch lässt sich ein Satz heute nur mit den Vorwerten abhaken. Fehlt ein Vorwert oder weicht der Satz davon ab, etwa eine Wiederholung weniger, muss der Nutzer zum iPhone greifen (Issue #832, Entwurf 832-1 vom Nutzer bestätigt am 2026-12-10). Mit der Watch-Oberfläche aus #821 ist „Satz bereit“ die Stelle, an der sich Gewicht und Wiederholungen mit der Digital Crown einstellen lassen.

## What Changes

- „Satz bereit“ auf der Uhr zeigt zwei Wertfelder („Kg“/„Lbs“, „+Kg“ bzw. „Unterst. Kg“ und „Wdh.“; bei Übungen ohne Gewicht nur „Wdh.“) und darüber „zuletzt 80 × 8“ statt „Ziel …“, sobald das iPhone die Werte-Eingabe anbietet. Ohne Vorwert steht „Mit Krone einstellen“ statt „Werte am iPhone eintragen“.
- Die Krone stellt das Feld mit Fokus ein: Gewicht in Schritten von 0,5 kg (Pfund-Konto 1 lb), Wiederholungen in Schritten von 1, Grenzen wie in der App (0–10000 kg bzw. 0–22046 lb, 1–10000 Wdh.), mit 2 s Hinweis an der Grenze. Fokus zuerst auf „Wdh.“, bei fehlendem Pflichtwert auf dem ersten fehlenden; Antippen wechselt ihn. Große Schrift, VoiceOver, abgedunkelte Uhr und nicht erreichbares iPhone wie im Entwurf.
- „Satz erledigt“ sendet die gezeigten Werte und die Zeit der letzten Drehung. Das iPhone prüft sie wie eine Eingabe am iPhone und speichert nach „Letzte Änderung gilt“: je Satz entscheidet die jüngere Änderung (Drehung auf der Uhr oder Eingabe am iPhone), ohne Dialog.
- Startwerte je Feld: Wert am iPhone, sonst Vorwert, sonst letzter erfasster Satz derselben Übung im Training, sonst leer.
- Vertrag (Schema bleibt 1, nur optionale Felder): `GainerWatchState.setInput` (Übungsart, Einheit, Startwerte, „zuletzt“-Text, Änderungszeit am iPhone) und `GainerWatchMessage.weightKg`/`repetitions`/`editedAtMs` bei `completeSet`. Pigeon `PlatformWatchSetInput`, `PlatformWatchState.setInput`, `PlatformWatchCommand` mit Werten und Drehzeit.
- Neue Speicherfunktion `WorkoutViewModel.applySetValues` (auch über `WorkoutScreenLink`), damit Eingabe, Satzzeit, Pausentimer und Live Activity wie beim Abhaken am iPhone reagieren.

Non-Goals: RIR und Notizen auf der Uhr, Eingabe in der Pause, bei „Nächste Übung“ oder auf der Steuerseite, eigene Haptik über die System-Rasten der Krone hinaus, Start eines Trainings auf der Uhr (#788), Eingabe ohne iPhone, Mobilitätsblöcke, Änderung der übrigen #821-Zustände.

Keine Breaking Changes: Schema bleibt 1, alle neuen Felder sind optional, es gibt keinen neuen Befehlswert. Eine alte Uhr ignoriert `setInput` und sendet `completeSet` ohne Werte; das iPhone verhält sich dann wie heute. Eine neue Uhr mit altem iPhone bekommt kein `setInput`, zeigt die #821-Ansichten und sendet keine Werte. Kein Sync-, API- oder Backend-Vertrag ändert sich; `nativeSyncProtocolVersion` bleibt.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `training-session`: „Apple Watch im Krafttraining“ (Satz bereit mit Wertfeldern und „zuletzt …“), „Satz von der Uhr abhaken“ (gezeigte Werte statt nur Vorwerte, Szenario „Kein Vorwert“ neu gefasst); neu „Werte mit der Krone einstellen“, „Letzte Änderung gilt zwischen Uhr und iPhone“ und „Kronen-Eingabe zwischen App-Versionen“.

## Impact

- **Swift (geteilt):** `GainerWatchContracts.swift` (Vertragsfelder), neue Datei `GainerWatchSetDraft.swift` (reine Logik: Startwerte, Fokus, Schritte, Einrasten, Grenzen, Hinweise, kg/lb, Formatierung, Übernahmeregel; Runner und GainerWatch in `project.pbxproj`), `GainerWatchScreen.swift` (Zustand „Satz bereit“ mit Entwurf).
- **Watch-App:** `WatchPhoneLink.swift` (Entwurf je Satz-ID, Werte im Befehl), `WatchViews.swift` (Wertfelder mit Fokus, Krone, VoiceOver, großer Schrift, abgedunkelt).
- **iPhone nativ:** `NativeWatchConnectivity.swift` (Felder durchreichen, nicht endliche Gewichte verwerfen); Pigeon `pigeons/mobile_platform_api.dart` mit generiertem Dart- und Swift-Code.
- **Dart:** `watch_platform.dart`, `pigeon_watch_platform.dart`, `watch_session_coordinator.dart` mit der neuen Datei `watch_set_values.dart` (Startwerte, Änderungszeiten je Satz, Prüfung und Regel „Letzte Änderung gilt“), `workout_view_model.dart` und `active_workout_controller.dart` (`applySetValues`), `workout_screen.dart` (Weg über den offenen Screen); `previousSetText` wandert von `set_row.dart` nach `previous_values.dart`, damit Coordinator und Satzzeile denselben Text nutzen.
- **Backend, Sync, MCP:** keine Änderung. Sätze werden mit denselben Feldern gespeichert; die MCP-Skills und `GainerMcpGuidance` erwähnen die Uhr-Eingabe nicht.
- **Sicherheit und Datenschutz:** Werte fließen nur zwischen eigener Uhr und eigenem iPhone. Befehle gelten nur für die Session-ID des aktiven Trainings, der Nutzer kommt weiter aus der Kontositzung. Das iPhone prüft Werte wie eine Eingabe in der App. Keine neue Datenkategorie, kein neuer Empfänger, keine neue Speicherung: Die Uhr hält Werte nur im Arbeitsspeicher, die Änderungszeiten liegen nur im Speicher des iPhones. `deploy/Caddyfile` („Sie speichert keine Gainer-Daten“) bleibt wahr, Privacy-Manifeste unverändert.
- **Phase:** private Kernjourney (Training).
