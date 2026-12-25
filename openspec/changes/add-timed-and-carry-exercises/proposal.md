## Why

Halteübungen und Carries passen nicht zu Gewicht × Wiederholungen (#1189). Sekunden und Meter landen im falschen Feld, und Vorwerte, Verlauf und Rekorde sind nicht aussagekräftig.

## What Changes

- Drei neue Übungstypen: auf Zeit, auf Zeit mit Gewicht, Tragen (Gewicht mit Strecke oder Dauer). Sätze bekommen Dauer (s) und Strecke (m).
- 19 Katalogübungen wechseln den Typ. Eingetragene Sätze und ihre Blöcke bleiben unverändert.
- Stoppuhr mit Zielzeit für den aktuellen Satz.
- Vorwerte, Rekorde, Vergleich und Verlauf je Messart, ohne 1RM und Volumen für Zeit und Strecke.
- Uhr, Live-Aktivität, Teilen-Seite, Strava-Text, MCP-Tools und Kontoexport führen Dauer und Strecke mit.
- Neue Protokollversion für Trainings und eigene Übungen; ältere Apps bekommen den Katalog mit den alten Typen.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `exercise-catalog`: neue Typen, Halte- und Trageübungen, Katalog für ältere Apps.
- `training-session`: Erfassungsregel, Eingabe, Stoppuhr, Vorwerte je Messart, Wiederholen, Uhr.
- `training-statistics`: Kennzahlen, Rekorde, Vergleich und Analyse für Zeit und Strecke.
- `offline-sync`: Dauer und Strecke im Protokoll.
- `ai-connector`: Dauer und Strecke lesen und schreiben.
- `sharing`: Dauer und Strecke auf der Teilen-Seite.
- `strava-export`: Dauer und Strecke im Beschreibungstext.
- `agent-workflows`: Mobile-Regel zur Satzvollständigkeit nennt die neuen Typen.

## Non-Goals

Übungen je Seite (#1201), Zielzeit im Plan, Progressionsempfehlung für Zeit und Strecke, Stoppuhr auf Uhr und Sperrbildschirm (#1188), Umrechnung alter Sätze.
