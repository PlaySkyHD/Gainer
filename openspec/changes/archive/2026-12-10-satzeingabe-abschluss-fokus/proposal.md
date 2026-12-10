# Proposal

## Why

Im laufenden Training lässt sich eine mehrstellige Zahl nicht in einem Zug eintippen: Nach „1“ im Wdh.-Feld schließt sich die Tastatur, der Satz steht mit 1 Wiederholung da, und Haptik, Ansage „Satz erfasst“ sowie (mit „Timer automatisch starten“) die Pause kommen schon bei der ersten Ziffer (#816). Ursache sind ein Widget-Baum der Übungskarte, der beim Vervollständigen, beim Start einer Pause und beim Zurückkehren einer abgelaufenen Pause seine Wrapper wechselt, und eine Erfassung pro Tastendruck.

## What Changes

- Die Übungskarte behält während der Eingabe ihre Widget-Struktur: Jetzt-Karte und Glow werden über Eigenschaften geschaltet statt über ein- und ausgehängte Wrapper. Ein fokussiertes Zahlenfeld behält Fokus, Tastatur und Eingabeverbindung, wenn sein Satz vollständig wird, die Übung nicht mehr die aktive ist, eine Pause startet oder eine abgelaufene Pause in „bereit“ zurückkehrt.
- Jede gültige Eingabe wird weiter sofort lokal gespeichert. Ein per Tastatur vervollständigter Satz gilt aber erst als erfasst, wenn die Eingabe abgeschlossen ist: Das Feld verliert den Fokus (weiter, zurück, fertig, Tastatur ausblenden, Statusfeld, Schließen des Trainingsscreens) oder die App geht in den Hintergrund.
- Erst dann kommen genau einmal und mit dem endgültigen Wert: Haptik, Ansage, Haken und Tönung, Pausenvorwahl, Autostart und Signaltaste „Pause starten“. Bis dahin bleiben Kicker „SATZ N VON M“, Jetzt-Karte, Live Activity und Uhr beim aktuellen Satz.
- Statusfeld, „Satz erledigt“ der Uhr und Vorwerte erfassen weiter sofort. Ein Satz, der vor dem Verlassen wieder unvollständig wird, erhält keine Rückmeldung.
- Kein Breaking Change: Speichern, Sync, Server und MCP bleiben unverändert.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `training-session`: Zeitpunkt der Erfassung getippter Sätze (neue Anforderung), stabile Tastatur beim Vervollständigen (neue Anforderung), angepasste Anforderungen „Inline-Satzerfassung ohne Abschluss-Klick“, „Vollständiger Satz wird bestätigt“, „Aktive Übung als Jetzt-Karte“ und „Erfasster Satz wählt die Pausenart vor“.
- `rest-timer`: „Timer automatisch starten“ und „Pause starten als Hauptaktion“ beziehen den Satz per Tastatur auf den Abschluss der Eingabe.

## Impact

- App (Flutter): `set_row.dart` (Tippen und Abschluss trennen), `workout_block_card.dart` (stabiles Panel, ausstehender Satz in Haken und Tönung), `gainer_glow.dart` (Schalter `enabled`), `workout_view_model.dart` (`typing`-Kennzeichen, `settleSet`, ausstehender Satz), `workout_screen.dart` (Abschluss bei Hintergrund und Schließen, aktueller Satz), `active_workout_controller.dart` (gehaltener Satz), `workout_rules.dart` (`nextOpenSet` mit gehaltenem Satz), `training_live_activity_coordinator.dart`, `watch_session_coordinator.dart`.
- Kein Backend, keine API, kein Datenmodell, keine Migration, kein Sync-Protokoll.
- Security und Datenschutz: nicht betroffen; keine neuen Daten, Empfänger oder Speicherfristen. Nur lokaler Zustand im Speicher.
- MCP-Skills: nicht betroffen; erfasste Werte und Tool-Ergebnisse bleiben gleich.
- Non-Goals: automatischer Abschluss nach einer Wartezeit, Neugestaltung von Satzzeile, Jetzt-Karte oder Uhr (#821), Änderungen an Statusfeld-, Uhr- oder Vorwert-Erfassung.
- Einordnung: private Kernjourney (Set Logging im laufenden Training).
