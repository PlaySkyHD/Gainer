# Tasks

## 1. Planung und Einstellungen

- [x] 1.1 `ReminderPreferences` und `planReminders`. Prüfung: `test/domain/reminders/reminder_plan_test.dart` (offene Tage, Verschieben und Überspringen, laufendes Training, Check-in erledigt, Uhrzeit vorbei, Sonntag auf Montag, Zeitumstellung, Mitternacht, 14-Tage-Grenze, höchstens 29, Texte).
- [x] 1.2 `ReminderScheduler` mit Auslösern, Sammeln, Wiederholung und Sitzungsende. Prüfung: `test/data/services/native/reminder_scheduler_test.dart` (alles aus, Sammeln, Hintergrund, Fehler, Datums- und Zonenwechsel, Erlaubnis, zwei Konten).

## 2. Nativ

- [x] 2.1 Pigeon-Methoden, `NativeReminders.swift` und Weitergabe des Tipps. Prüfung: `RunnerTests.swift` in der PR-CI (Ersetzen ohne Doppelte, fremde Präfixe, verspätete Aufrufe, Ziel aus der Mitteilung, Vordergrund), `python3 scripts/check_ios_sources.py`.

## 3. Öffnen und Konto

- [x] 3.1 Route `overview`, Quelle `notification`, Anbindung an das Konto. Prüfung: `test/data/services/mobile_auth_controller_test.dart` (Ziele, Abmelden, Start ohne Konto) und `test/data/services/platform/pigeon_native_route_dispatcher_test.dart`.

## 4. Oberfläche

- [x] 4.1 Seite „Erinnerungen“ und Zeile in „Mehr“. Prüfung: `test/ui/reminders/reminders_screen_test.dart` (Erlaubnis, gesperrtes Training, Fehler, große Schrift, VoiceOver) und die Goldens der Seite und von „Mehr“.

## 5. Regeln

- [x] 5.1 Ausnahme 4 in `backend.instructions.md`. Prüfung: `git grep -n -i -E 'reminder|notification' -- src/Gainer.Api/Mcp` zeigt keine widersprechende Aussage.
