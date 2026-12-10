# Proposal

## Why

Bei geöffneter App ist der gewählte Ablaufton des Pausentimers (z. B. Boxglocke) bei Pausenende nicht zu hören, wenn Siri die Mitteilung über AirPods vorliest oder das iPhone stumm geschaltet ist (Issue #915, Umfang vom Nutzer im Chat bestätigt). Heute ist der Ton der geplanten Mitteilung das einzige Tonsignal; iOS lässt ihn bei Siri-Ankündigungen und im Stummmodus weg. Die eigene Wiedergabe der App läuft nur ohne Mitteilungsberechtigung und nutzt die Audio-Kategorie `.ambient`, die im Stummmodus stumm ist; das betrifft auch die Probe beim Auswählen.

## What Changes

- Läuft die Pause bei geöffneter App ab, spielt die App den gewählten Ton immer selbst, unabhängig von der Mitteilungsberechtigung; die Haptik bleibt.
- Die iOS-Wiedergabe der Timertöne nutzt `.playback` mit `.mixWithOthers` und `.duckOthers`: hörbar im Stummmodus, laufende Musik spielt weiter und wird während des Tons leiser. Nach dem Ton gibt die App die Audio-Session mit `.notifyOthersOnDeactivation` frei. Das gilt auch für die Probe beim Auswählen.
- Die Timer-Mitteilung erscheint im Vordergrund als Banner und in der Liste, aber ohne eigenen Ton, damit kein doppelter Ton entsteht. Cardio-Mitteilungen behalten Banner mit Ton.
- Scheitert der gewählte Ton bei geöffneter App (z. B. Audio-Wiedergabe durch einen Anruf belegt), spielt die App ersatzweise den iOS-Standardton.
- Im Hintergrund und bei gesperrtem iPhone bleibt alles unverändert (Mitteilung mit gewähltem Ton).

Non-Goals: Hintergrundverhalten, Durchbruch durch Fokus (time-sensitive), Steuerung von Siri-Ankündigungen, der iOS-Standardton „System“ (läuft weiter über System Sound Services und folgt dem Stummschalter).

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `rest-timer`: „Ablauf signalisieren“ (Ton der geöffneten App statt Mitteilungston, Szenarien Vordergrund und verweigerte Mitteilungen neu gefasst), „Timerton wählen“ (Ton gilt für die geöffnete App); neu „Timerton im Stummmodus und neben Musik“.

## Impact

- **Dart:** `RestTimerController._expire`/`_playExpirySound`, `RestTimerSound.systemId` in `apps/mobile/lib/ui/features/training/rest_timer_controller.dart`; Tests in `test/ui/training/rest_timer_controller_test.dart`.
- **Swift:** `NativeTimerSounds.swift` (Audio-Session-Kategorie, Freigabe nach dem Ton über neue Klasse `TimerSoundSession` in derselben Datei), `NativeTimerNotifications.swift` (`TimerNotificationDelegate.presentationOptions`); XCTest in `RunnerTests.swift` und `CardioTests.swift`.
- **Backend, Sync, MCP, Pigeon:** keine Änderung. Kein neuer Wert, keine neue Ansicht; der Ton ist eine Geräteeinstellung, die schon heute synchronisiert wird.
- **Sicherheit und Datenschutz:** keine neuen Daten, Empfänger oder Berechtigungen. `.playback` braucht keinen Hintergrund-Audio-Modus, weil die App nur im Vordergrund spielt.
- **Phase:** private Kernjourney (Training).
